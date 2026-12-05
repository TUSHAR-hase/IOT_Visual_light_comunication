/// Data classes for VLC detection results and decoded messages.
library;

/// Represents a single frame detection result.
class DetectionResult {
  /// Whether the LED is currently detected as ON.
  final bool isLedOn;

  /// Confidence level of the detection (0.0 - 1.0).
  final double confidence;

  /// Local LED contrast above its ambient baseline (0–255).
  final double brightness;

  /// Monotonic time at camera frame arrival.
  final Duration timestamp;

  const DetectionResult({
    required this.isLedOn,
    required this.confidence,
    required this.brightness,
    required this.timestamp,
  });

  DetectionResult withLedState(bool on) => DetectionResult(
    isLedOn: on,
    confidence: confidence,
    brightness: brightness,
    timestamp: timestamp,
  );

  @override
  String toString() =>
      'DetectionResult(led=${isLedOn ? "ON" : "OFF"}, '
      'confidence=${confidence.toStringAsFixed(2)}, '
      'brightness=${brightness.toStringAsFixed(1)})';
}

/// Represents a fully decoded VLC message.
class DecodedMessage {
  /// The CRC-verified UTF-8 text.
  final String text;

  /// Timestamp when decoding completed.
  final DateTime timestamp;

  /// The raw bit pattern that produced this message.
  final String bitPattern;

  const DecodedMessage({
    required this.text,
    required this.timestamp,
    required this.bitPattern,
  });

  @override
  String toString() => 'DecodedMessage("$text" at $timestamp)';
}
