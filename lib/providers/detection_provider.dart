/// State management for the VLC detection pipeline.
library;

import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/detection_result.dart';
import '../models/packet_delivery_run.dart';
import '../services/led_detector_service.dart';
import '../services/led_contrast.dart';
import '../services/model_manager_service.dart';
import '../services/vlc_decoder_service.dart';

enum _OpticalPath { halo, highlight, contrast }

/// Central provider managing camera, detection loop, and decoded messages.
class DetectionProvider extends ChangeNotifier {
  // Services
  final LedDetectorService _detector = LedDetectorService();
  late final VlcDecoderService _compactDecoder;
  late final VlcDecoderService _highlightDecoder;
  late final VlcDecoderService _haloDecoder;
  late final ModelManagerService _modelManager;

  // Camera
  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  bool _isDetecting = false;

  // Results
  DetectionResult? _lastResult;
  final List<DecodedMessage> _messages = [];
  PacketDeliveryRun _deliveryRun = const PacketDeliveryRun.idle();

  // Settings
  double _sensitivity = LedContrast.defaultThreshold;
  DetectionMode _detectionMode = DetectionMode.builtIn;
  String _modelPath = '';
  String _modelUrl = '';
  String _statusText = 'Ready';

  final _clock = Stopwatch()..start();
  int _lastUiMs = -100;
  int _lastFrameMs = -1;
  int _fpsWindowMs = 0;
  int _windowFrames = 0;
  int _frames = 0;
  int _fps = 0;
  int _lastHighlightMs = -9000;
  int _lastHaloMs = -9000;
  int _lastDecodeMs = -2000;
  _OpticalPath? _lastDecodePath;
  Timer? _watchdog;
  bool _disposed = false;
  Future<void> _streamChange = Future.value();
  late final Future<void> _settingsReady;
  Future<void>? _initialization;

  // ---------------------------------------------------------------
  // Getters
  // ---------------------------------------------------------------

  CameraController? get cameraController => _cameraController;
  bool get isCameraInitialized => _isCameraInitialized;
  bool get isDetecting => _isDetecting;
  DetectionResult? get lastResult => _lastResult;
  List<DecodedMessage> get messages => List.unmodifiable(_messages);
  PacketDeliveryRun get deliveryRun => _deliveryRun;
  double get sensitivity => _sensitivity;
  DetectionMode get detectionMode => _detectionMode;
  bool get isModelLoaded => _detector.isModelLoaded;
  String get modelPath => _modelPath;
  String get modelUrl => _modelUrl;
  String get statusText => _statusText;
  _OpticalPath get _path {
    if (_haloDecoder.isReceiving) return _OpticalPath.halo;
    if (_highlightDecoder.isReceiving) return _OpticalPath.highlight;
    if (_compactDecoder.isReceiving) return _OpticalPath.contrast;
    if (_lastFrameMs - _lastHaloMs < 2500) return _OpticalPath.halo;
    if (_highlightDecoder.startInProgress) return _OpticalPath.highlight;
    if (_compactDecoder.startInProgress) return _OpticalPath.contrast;
    return _lastFrameMs - _lastHighlightMs < 8500
        ? _OpticalPath.highlight
        : _OpticalPath.contrast;
  }

  VlcDecoderService get _decoder => switch (_path) {
    _OpticalPath.halo => _haloDecoder,
    _OpticalPath.highlight => _highlightDecoder,
    _OpticalPath.contrast => _compactDecoder,
  };
  String get signalSource => switch (_path) {
    _OpticalPath.halo => 'LED halo',
    _OpticalPath.highlight => 'Bright area',
    _OpticalPath.contrast => 'Local contrast',
  };
  String get decoderState => _decoder.stateLabel;
  String get framingDetail => _decoder.framingDetail;
  int get receivedBits => _decoder.receivedBits;
  int? get expectedBits => _decoder.expectedBits;
  int get pulseCount => _decoder.pulseCount;
  int get startCount => _decoder.startCount;
  int get rejectedCount => _decoder.rejectedCount;
  int get frames => _frames;
  int get fps => _fps;
  double get signal => switch (_path) {
    _OpticalPath.halo => _detector.halo.signal,
    _OpticalPath.highlight => _detector.contrast.highlightPercent,
    _OpticalPath.contrast => _lastResult?.brightness ?? 0,
  };
  double get signalThreshold => switch (_path) {
    _OpticalPath.halo => _detector.halo.threshold,
    _OpticalPath.highlight => LedContrast.highlightThreshold,
    _OpticalPath.contrast => _sensitivity,
  };
  bool get signalOn => switch (_path) {
    _OpticalPath.halo => _detector.halo.isOn,
    _OpticalPath.highlight => _detector.contrast.hasHighlight,
    _OpticalPath.contrast => _lastResult?.isLedOn ?? false,
  };

  // ---------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------

  DetectionProvider() {
    _compactDecoder = VlcDecoderService(
      onMessageDecoded: (text, bits) =>
          _onMessage(text, bits, _OpticalPath.contrast),
    );
    _highlightDecoder = VlcDecoderService(
      onMessageDecoded: (text, bits) =>
          _onMessage(text, bits, _OpticalPath.highlight),
    );
    _haloDecoder = VlcDecoderService(
      onMessageDecoded: (text, bits) =>
          _onMessage(text, bits, _OpticalPath.halo),
    );
    _modelManager = ModelManagerService(_detector);
    _settingsReady = _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _sensitivity =
        (prefs.getDouble('ledContrast') ?? LedContrast.defaultThreshold).clamp(
          8.0,
          80.0,
        );
    _modelPath = prefs.getString('modelPath') ?? '';
    _modelUrl = prefs.getString('modelUrl') ?? '';
    final modeIndex = prefs.getInt('detectionMode') ?? 0;
    _detectionMode = DetectionMode
        .values[modeIndex.clamp(0, DetectionMode.values.length - 1)];

    _detector.contrast.threshold = _sensitivity;
    _detector.mode = _detectionMode;

    notifyListeners();
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('ledContrast', _sensitivity);
    await prefs.setString('modelPath', _modelPath);
    await prefs.setString('modelUrl', _modelUrl);
    await prefs.setInt('detectionMode', _detectionMode.index);
  }

  // ---------------------------------------------------------------
  // Camera management
  // ---------------------------------------------------------------

  Future<void> initializeCamera() {
    if (_isCameraInitialized) return Future.value();
    return _initialization ??= _initializeCamera().whenComplete(
      () => _initialization = null,
    );
  }

  Future<void> _initializeCamera() async {
    await _settingsReady;
    if (_disposed) return;
    final status = await Permission.camera.request();
    if (!status.isGranted) {
      _statusText = 'Camera permission denied';
      _isCameraInitialized = false;
      notifyListeners();
      return;
    }

    final cameras = await availableCameras();
    if (_disposed) return;
    if (cameras.isEmpty) {
      _statusText = 'No cameras found';
      notifyListeners();
      return;
    }

    // Prefer the back camera.
    final camera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );

    final controller = CameraController(
      camera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    try {
      await controller.initialize();
      if (_disposed) {
        await controller.dispose();
        return;
      }
      _cameraController = controller;
      _isCameraInitialized = true;
      _statusText = 'Camera ready';
    } catch (e) {
      await controller.dispose();
      _statusText = 'Camera error: $e';
      _isCameraInitialized = false;
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------
  // Detection loop
  // ---------------------------------------------------------------

  Future<void> startDetection() =>
      _streamChange = _streamChange.then((_) async {
        if (_disposed || !_isCameraInitialized || _isDetecting) return;
        _isDetecting = true;
        _statusText = 'Starting camera stream…';
        _resetReceiver();
        notifyListeners();
        try {
          await _cameraController!.startImageStream(_onCameraFrame);
          if (_disposed) return;
          final started = _clock.elapsedMilliseconds;
          _watchdog = Timer.periodic(const Duration(milliseconds: 500), (_) {
            final last = _lastFrameMs < 0 ? started : _lastFrameMs;
            if (_clock.elapsedMilliseconds - last < 1800) return;
            if (_statusText == 'Camera frames stopped • tap restart') return;
            _statusText = 'Camera frames stopped • tap restart';
            _fps = 0;
            notifyListeners();
          });
        } on CameraException catch (e) {
          _isDetecting = false;
          _statusText = 'Camera stream failed (${e.code})';
          notifyListeners();
        }
      });

  Future<void> stopDetection() => _streamChange = _streamChange.then((_) async {
    if (!_isDetecting) return;
    _isDetecting = false;
    _watchdog?.cancel();
    _statusText = 'Paused';
    try {
      await _cameraController!.stopImageStream();
    } on CameraException catch (e) {
      _statusText = 'Camera error (${e.code})';
    }
    _resetReceiver();
    notifyListeners();
  });

  Future<void> openCamera() async {
    try {
      await _streamChange;
      await initializeCamera();
      await startDetection();
    } on CameraException catch (e) {
      _statusText = 'Camera error (${e.code})';
      notifyListeners();
    }
  }

  Future<void> closeCamera() {
    stopDetection();
    return _streamChange = _streamChange.then((_) async {
      await _initialization?.onError((_, _) {});
      final controller = _cameraController;
      _cameraController = null;
      _isCameraInitialized = false;
      notifyListeners();
      await controller?.dispose();
    });
  }

  void rescan() {
    _resetReceiver();
    notifyListeners();
  }

  void startDeliveryRun() {
    _deliveryRun = const PacketDeliveryRun.started();
    _resetReceiver();
    notifyListeners();
  }

  void stopDeliveryRun() {
    _deliveryRun = _deliveryRun.stop();
    notifyListeners();
  }

  void setDeliveryTotal(int sent) {
    _deliveryRun = _deliveryRun.withTotalSent(sent);
    notifyListeners();
  }

  void _resetReceiver() {
    _compactDecoder.reset();
    _highlightDecoder.reset();
    _haloDecoder.reset();
    _detector.contrast.reset();
    _detector.halo.reset();
    _lastResult = null;
    _lastUiMs = -100;
    _lastFrameMs = -1;
    _lastHighlightMs = _lastHaloMs = -9000;
    _frames = _windowFrames = _fps = 0;
    _fpsWindowMs = _clock.elapsedMilliseconds;
  }

  void _onCameraFrame(CameraImage image) {
    if (_disposed || !_isDetecting || image.planes.isEmpty) return;
    final arrival = _clock.elapsed;
    final now = arrival.inMilliseconds;
    _lastFrameMs = now;
    _frames++;
    _windowFrames++;
    if (now - _fpsWindowMs >= 850) {
      _fps = (_windowFrames * 1000 / (now - _fpsWindowMs)).round();
      _windowFrames = 0;
      _fpsWindowMs = now;
    }
    _statusText = 'Camera live';
    final result = _detector.processFrame(image, arrival);
    _lastResult = result;
    final bright = _detector.contrast.hasHighlight;
    if (bright) _lastHighlightMs = now;
    final haloOn = _detector.halo.isOn;
    if (haloOn) _lastHaloMs = now;
    _haloDecoder.feed(result.withLedState(haloOn));
    _highlightDecoder.feed(result.withLedState(bright));
    _compactDecoder.feed(result);
    if (now - _lastUiMs >= 100) {
      _lastUiMs = now;
      notifyListeners();
    }
  }

  void _onMessage(String text, String bitPattern, _OpticalPath path) {
    final now = _clock.elapsedMilliseconds;
    if (_lastDecodePath != path &&
        now - _lastDecodeMs < 1500 &&
        _messages.isNotEmpty &&
        _messages.first.text == text) {
      return;
    }
    _lastDecodeMs = now;
    _lastDecodePath = path;
    _deliveryRun = _deliveryRun.recordVerified();
    _messages.insert(
      0,
      DecodedMessage(
        text: text,
        timestamp: DateTime.now(),
        bitPattern: bitPattern,
      ),
    );
    notifyListeners();
  }

  // ---------------------------------------------------------------
  // Settings mutators
  // ---------------------------------------------------------------

  void setSensitivity(double value) {
    _sensitivity = value;
    _detector.contrast.threshold = value;
    _saveSettings();
    notifyListeners();
  }

  void setDetectionMode(DetectionMode mode) {
    _detectionMode = mode;
    _detector.mode = mode;
    _saveSettings();
    notifyListeners();
  }

  void setModelPath(String path) {
    _modelPath = path;
    _saveSettings();
    notifyListeners();
  }

  void setModelUrl(String url) {
    _modelUrl = url;
    _saveSettings();
    notifyListeners();
  }

  Future<bool> loadModelFromAsset() async {
    _statusText = 'Loading model from assets…';
    notifyListeners();
    final ok = await _modelManager.loadAssetModel();
    _statusText = ok ? 'Model loaded ✓' : 'No model found in assets';
    notifyListeners();
    return ok;
  }

  Future<bool> loadModelFromPath() async {
    if (_modelPath.isEmpty) return false;
    _statusText = 'Loading model…';
    notifyListeners();
    final ok = await _modelManager.loadModelFromPath(_modelPath);
    _statusText = ok ? 'Model loaded ✓' : 'Failed to load model';
    notifyListeners();
    return ok;
  }

  Future<bool> downloadModel() async {
    if (_modelUrl.isEmpty) return false;
    _statusText = 'Downloading model…';
    notifyListeners();
    final ok = await _modelManager.downloadAndLoadModel(_modelUrl);
    _statusText = ok ? 'Model downloaded & loaded ✓' : 'Download failed';
    notifyListeners();
    return ok;
  }

  void resetSettings() {
    _sensitivity = LedContrast.defaultThreshold;
    _detectionMode = DetectionMode.builtIn;
    _modelPath = '';
    _modelUrl = '';
    _detector.contrast.threshold = _sensitivity;
    _detector.mode = _detectionMode;
    _saveSettings();
    notifyListeners();
  }

  void clearMessages() {
    _messages.clear();
    notifyListeners();
  }

  // ---------------------------------------------------------------
  // Cleanup
  // ---------------------------------------------------------------

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _watchdog?.cancel();
    _cameraController?.dispose();
    _detector.dispose();
    super.dispose();
  }
}
