/// Core LED detection service supporting built-in brightness thresholding
/// and optional TFLite model inference.
library;

import 'dart:typed_data';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../models/detection_result.dart';
import 'led_contrast.dart';
import 'led_halo.dart';

/// Detection mode: built-in brightness analysis or AI model inference.
enum DetectionMode { builtIn, tfliteModel }

/// Service that analyses camera frames to detect LED ON/OFF states.
class LedDetectorService {
  Interpreter? _interpreter;
  List<int>? _inputShape;
  List<int>? _outputShape;
  bool _modelLoaded = false;

  /// Current detection mode.
  DetectionMode mode = DetectionMode.builtIn;

  final contrast = LedContrast();
  final halo = LedHalo();

  /// Whether a TFLite model is currently loaded.
  bool get isModelLoaded => _modelLoaded;

  // ------------------------------------------------------------------
  // TFLite helpers
  // ------------------------------------------------------------------

  /// Load a TFLite model from a file path on disk.
  Future<bool> loadModel(String modelPath) async {
    try {
      _interpreter = Interpreter.fromFile(File(modelPath));
      _inputShape = _interpreter!.getInputTensor(0).shape;
      _outputShape = _interpreter!.getOutputTensor(0).shape;
      _modelLoaded = true;
      return true;
    } catch (e) {
      _modelLoaded = false;
      return false;
    }
  }

  /// Load a TFLite model from Flutter assets.
  Future<bool> loadModelFromAsset(String assetPath) async {
    try {
      _interpreter = await Interpreter.fromAsset(assetPath);
      _inputShape = _interpreter!.getInputTensor(0).shape;
      _outputShape = _interpreter!.getOutputTensor(0).shape;
      _modelLoaded = true;
      return true;
    } catch (e) {
      _modelLoaded = false;
      return false;
    }
  }

  /// Release model resources.
  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _modelLoaded = false;
  }

  // ------------------------------------------------------------------
  // Frame processing – public entry point
  // ------------------------------------------------------------------

  /// Analyse a single camera frame and return a [DetectionResult].
  DetectionResult processFrame(CameraImage image, Duration timestamp) {
    final plane = image.planes.first;
    if (image.format.group == ImageFormatGroup.yuv420 &&
        image.planes.length >= 3) {
      final u = image.planes[1];
      halo.measure(
        u.bytes,
        (image.width + 1) ~/ 2,
        (image.height + 1) ~/ 2,
        u.bytesPerRow,
        u.bytesPerPixel ?? 1,
        timestamp.inMilliseconds,
      );
    } else {
      halo.reset();
    }
    final signal = contrast.measure(
      plane.bytes,
      image.width,
      image.height,
      plane.bytesPerRow,
      plane.bytesPerPixel ?? 1,
      timestamp.inMilliseconds,
    );
    if (mode == DetectionMode.tfliteModel && _modelLoaded) {
      return _processWithModel(image, signal, timestamp);
    }
    return _builtIn(signal, timestamp);
  }

  DetectionResult _builtIn(double signal, Duration timestamp) {
    final isOn = contrast.isOn;
    final confidence = isOn
        ? (signal / contrast.threshold).clamp(0.0, 1.0)
        : (1 - signal / contrast.threshold).clamp(0.0, 1.0);
    return DetectionResult(
      isLedOn: isOn,
      confidence: confidence,
      brightness: signal,
      timestamp: timestamp,
    );
  }

  // TFLite model inference
  // ------------------------------------------------------------------

  DetectionResult _processWithModel(
    CameraImage image,
    double brightness,
    Duration timestamp,
  ) {
    if (_interpreter == null || _inputShape == null) {
      return _builtIn(brightness, timestamp);
    }

    try {
      // Expected input shape: [1, height, width, 3]
      final int inputH = _inputShape![1];
      final int inputW = _inputShape![2];

      // Build a Float32 RGB buffer from the Y plane (grayscale → 3-channel).
      final input = Float32List(1 * inputH * inputW * 3);
      final Uint8List yPlane = image.planes[0].bytes;
      final int srcW = image.width;
      final int srcH = image.height;
      final int rowStride = image.planes[0].bytesPerRow;
      final int pixelStride = image.planes[0].bytesPerPixel ?? 1;

      for (int y = 0; y < inputH; y++) {
        for (int x = 0; x < inputW; x++) {
          final int srcX = (x * srcW / inputW).toInt().clamp(0, srcW - 1);
          final int srcY = (y * srcH / inputH).toInt().clamp(0, srcH - 1);
          final double pixel =
              yPlane[srcY * rowStride + srcX * pixelStride] / 255.0;
          final int idx = (y * inputW + x) * 3;
          input[idx] = pixel;
          input[idx + 1] = pixel;
          input[idx + 2] = pixel;
        }
      }

      final inputTensor = input.reshape([1, inputH, inputW, 3]);

      final outputShape = _outputShape ?? [1, 3];
      final int totalOutputElements = outputShape.reduce((a, b) => a * b);
      final output = List.filled(totalOutputElements, 0.0).reshape(outputShape);

      _interpreter!.run(inputTensor, output);

      bool isOn = false;
      double confidence = 0.5;

      if (totalOutputElements >= 3) {
        // [noLed, off, on] or multi-class
        final probs = output[0] as List;
        final double pOn = (probs[2] as num).toDouble();
        final double pOff = (probs[1] as num).toDouble();
        isOn = pOn > pOff && pOn > 0.5;
        confidence = isOn ? pOn : pOff;
      } else if (totalOutputElements == 2) {
        // [off, on]
        final probs = output[0] as List;
        final double pOff = (probs[0] as num).toDouble();
        final double pOn = (probs[1] as num).toDouble();
        isOn = pOn > pOff;
        confidence = isOn ? pOn : pOff;
      } else if (totalOutputElements == 1) {
        // Single output (sigmoid probability 0.0 – 1.0)
        final first = output.first;
        final pOn = ((first is List ? first.first : first) as num).toDouble();
        isOn = pOn > 0.5;
        confidence = isOn ? pOn : (1.0 - pOn);
      }

      return DetectionResult(
        isLedOn: isOn,
        confidence: confidence.clamp(0.0, 1.0),
        brightness: brightness,
        timestamp: timestamp,
      );
    } catch (_) {
      // Fall back to built-in on any model error.
      return _builtIn(brightness, timestamp);
    }
  }
}
