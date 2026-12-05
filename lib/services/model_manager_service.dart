/// Manages loading / downloading TFLite model files.
library;

import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'led_detector_service.dart';

/// Handles model file loading from assets and URL downloads.
class ModelManagerService {
  final LedDetectorService _detector;

  ModelManagerService(this._detector);

  /// Try to load the bundled asset model.
  Future<bool> loadAssetModel(
      [String assetPath = 'assets/models/led_detector.tflite']) async {
    return _detector.loadModelFromAsset(assetPath);
  }

  /// Download a model from [url] and load it.
  Future<bool> downloadAndLoadModel(String url) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final filePath = '${dir.path}/led_detector_downloaded.tflite';

      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final file = File(filePath);
        await file.writeAsBytes(response.bodyBytes);
        return await _detector.loadModel(filePath);
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Load a model from an absolute file path on the device.
  Future<bool> loadModelFromPath(String path) async {
    final file = File(path);
    if (await file.exists()) {
      return _detector.loadModel(path);
    }
    return false;
  }
}
