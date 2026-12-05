import 'dart:math' as math;
import 'dart:typed_data';

/// Detects the blue halo of a bright white or blue LED from the U plane.
/// Luminance detectors remain available when the LED has little blue halo.
class LedHalo {
  bool isOn = false;
  double signal = 0;
  double threshold = 9;

  double _floor = 0;
  double _peak = 0;
  int? _lastMs;
  int? _lastOffMs;
  (int, int, int, int)? _layout;
  List<int> _offsets = [];

  void reset() {
    isOn = false;
    signal = 0;
    threshold = 9;
    _lastMs = null;
    _lastOffMs = null;
  }

  void measure(
    Uint8List plane,
    int width,
    int height,
    int rowStride,
    int pixelStride,
    int timeMs,
  ) {
    final layout = (width, height, rowStride, pixelStride);
    if (width < 8 ||
        height < 8 ||
        pixelStride < 1 ||
        rowStride < (width - 1) * pixelStride + 1 ||
        plane.length <= (height - 1) * rowStride + (width - 1) * pixelStride) {
      reset();
      return;
    }
    if (_layout != layout) {
      _layout = layout;
      final shortSide = math.min(width, height);
      final step = math.max(1, shortSide ~/ 32);
      final radius = shortSide * 0.47 / step;
      final extent = radius.floor();
      final center = (height ~/ 2) * rowStride + (width ~/ 2) * pixelStride;
      _offsets = [
        for (var y = -extent; y <= extent; y++)
          for (var x = -extent; x <= extent; x++)
            if (x * x + y * y <= radius * radius)
              center + step * (y * rowStride + x * pixelStride),
      ];
      reset();
    }

    var count = 0;
    for (final offset in _offsets) {
      if (plane[offset] >= 178) count++;
    }
    final coverage = count * 100 / _offsets.length;
    final previous = _lastMs;
    _lastMs = timeMs;
    if (previous == null || timeMs < previous || timeMs - previous > 165) {
      _floor = coverage;
      _peak = 0;
      _lastOffMs = timeMs;
      isOn = false;
      signal = 0;
      threshold = 9;
      return;
    }

    final elapsed = timeMs - previous;
    _floor = math.min(_floor, coverage);
    signal = coverage - _floor;
    _peak = math.max(signal, _peak * math.exp(-elapsed / 5500));
    threshold = math.max(9.0, _peak * 0.50);
    isOn = signal >= (isOn ? threshold * 0.90 : threshold);
    if (!isOn) _lastOffMs = timeMs;
    // A stationary patch may enter the guide without a corresponding blink.
    if (timeMs - (_lastOffMs ?? timeMs) > 2300) {
      _floor += (coverage - _floor) * (1 - math.exp(-elapsed / 230));
    }
  }
}
