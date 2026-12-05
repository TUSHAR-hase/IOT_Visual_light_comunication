import 'dart:math' as math;
import 'dart:typed_data';

/// Tracks the rise of small bright patches inside the viewfinder circle.
class LedContrast {
  static const targetFraction = 0.24;
  static const searchFraction = 0.66;
  static const highlightThreshold = 0.65;
  static const defaultThreshold = 20.0;
  double threshold = defaultThreshold;
  bool isOn = false;
  bool hasHighlight = false;
  double highlightPercent = 0;
  int _quietHighlightMs = -1;
  double _highlightFloor = 0;
  var _highlightOffsets = <int>[];

  var _offsets = <int>[];
  var _ring = <int>[];
  final _backgroundSamples = List<int>.filled(32, 0);
  var _baseline = Float64List(0);
  int _width = 0, _height = 0, _row = 0, _pixel = 0;
  int? _lastMs;

  void reset() {
    _lastMs = null;
    isOn = false;
    hasHighlight = false;
    highlightPercent = 0;
    _quietHighlightMs = -1;
  }

  double measure(
    Uint8List y,
    int width,
    int height,
    int rowStride,
    int pixelStride,
    int timeMs,
  ) {
    if (width < 12 ||
        height < 12 ||
        pixelStride < 1 ||
        rowStride < (width - 1) * pixelStride + 1 ||
        y.length <= (height - 1) * rowStride + (width - 1) * pixelStride) {
      reset();
      return 0;
    }
    if (width != _width ||
        height != _height ||
        rowStride != _row ||
        pixelStride != _pixel) {
      _configure(width, height, rowStride, pixelStride);
    }
    for (var i = 0; i < _ring.length; i++) {
      _backgroundSamples[i] = y[_ring[i]];
    }
    _backgroundSamples.sort();
    final ambient = _backgroundSamples[_backgroundSamples.length ~/ 2];
    final previous = _lastMs;
    final fresh =
        previous == null || timeMs < previous || timeMs - previous > 165;
    final dt = fresh ? 0 : timeMs - previous;
    _lastMs = timeMs;
    _measureHighlight(y, timeMs, fresh, dt);

    // Learn the OFF level at each location. Follow a falling signal quickly
    // and a lit patch slowly enough to retain even the 1.2 s start pulse.
    final fallRate = 1 - math.exp(-dt / 65);
    final ambientRate = 1 - math.exp(-dt / 900);
    final litRate = 1 - math.exp(-dt / 14000);
    var signal = 0.0;
    for (var i = 0; i < _offsets.length; i++) {
      final p = _offsets[i];
      final patch =
          (y[p] + y[p - _pixel] + y[p + _pixel] + y[p - _row] + y[p + _row]) /
              5 -
          ambient;
      if (fresh) {
        _baseline[i] = patch;
        continue;
      }
      final delta = patch - _baseline[i];
      if (delta > signal) signal = delta;
      final rate = delta < 0
          ? fallRate
          : (delta >= threshold * 0.55 ? litRate : ambientRate);
      _baseline[i] += delta * rate;
    }
    signal = signal.clamp(0.0, 255.0);
    isOn = signal >= (isOn ? threshold * 0.55 : threshold);
    return signal;
  }

  // A clipped LED has a bright core covering many pixels. Match near-white
  // area directly so exposure shifts on the wall do not keep it latched ON.
  void _measureHighlight(Uint8List y, int now, bool fresh, int dt) {
    var count = 0;
    for (final offset in _highlightOffsets) {
      if (y[offset] >= 220) count++;
    }
    final percent = count * 100 / _highlightOffsets.length;
    if (fresh || percent < _highlightFloor) _highlightFloor = percent;
    highlightPercent = percent - _highlightFloor;
    hasHighlight =
        highlightPercent >=
        (hasHighlight ? highlightThreshold * 0.55 : highlightThreshold);
    if (!hasHighlight || _quietHighlightMs < 0) {
      _quietHighlightMs = now;
    }
    // Absorb a newly visible stationary bright object after any legal pulse.
    if (now - _quietHighlightMs > 2300) {
      _highlightFloor +=
          (percent - _highlightFloor) * (1 - math.exp(-dt / 230));
    }
  }

  void _configure(int width, int height, int rowStride, int pixelStride) {
    _width = width;
    _height = height;
    _row = rowStride;
    _pixel = pixelStride;
    final shortSide = math.min(width, height);
    final radius = math.max(1, (shortSide * targetFraction / 2).floor());
    final step = math.max(1, math.min(3, shortSide ~/ 160));
    final center = (height ~/ 2) * _row + (width ~/ 2) * _pixel;
    _offsets = [
      for (var y = -radius; y <= radius; y += step)
        for (var x = -radius; x <= radius; x += step)
          if (x * x + y * y <= radius * radius) center + y * _row + x * _pixel,
    ];
    final searchRadius = (shortSide * searchFraction / 2).floor();
    final searchStep = math.max(1, shortSide ~/ 120);
    _highlightOffsets = [
      for (var y = -searchRadius; y <= searchRadius; y += searchStep)
        for (var x = -searchRadius; x <= searchRadius; x += searchStep)
          if (x * x + y * y <= searchRadius * searchRadius)
            center + y * _row + x * _pixel,
    ];
    final ringRadius = shortSide * 0.17;
    _ring = List.generate(_backgroundSamples.length, (i) {
      final angle = i * 2 * math.pi / _backgroundSamples.length;
      return center +
          (ringRadius * math.sin(angle)).round() * _row +
          (ringRadius * math.cos(angle)).round() * _pixel;
    });
    _baseline = Float64List(_offsets.length);
    reset();
  }
}
