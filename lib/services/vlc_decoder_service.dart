import 'dart:convert';

import '../models/detection_result.dart';

typedef MessageCallback = void Function(String text, String bitPattern);

/// Pulse-width receiver for the matching GPIO 4 transmitter.
class VlcDecoderService {
  VlcDecoderService({this.onMessageDecoded});

  final MessageCallback? onMessageDecoded;
  static const maxPayloadBytes = 64;
  static const _quietMs = 650;
  static const startMs = 850;
  static const endMs = 500;
  static const _dataPulseMs = 160;
  static const _timedIdleMs = 380;
  static const _timedTimeoutMs = 770;
  // Fastest interval first. Each index represents two bits.
  static const _symbolsByInterval = [1, 0, 2, 3];
  static const _shortestIntervalMs = 320;
  static const _intervalStepMs = 125;
  static const _waiting = 'Waiting for START marker';

  int? _lastSampleMs;
  bool _level = false;
  int? _candidateSinceMs;
  int? _candidateEdgeMs;
  int? _riseMs;
  int? _fallMs;
  int? _gapBeforeRiseMs;
  bool _firstStartSeen = false;
  bool _firstStartAfterQuiet = false;
  bool _checkingSecondStart = false;
  bool _legacyStartCandidate = false;
  bool _receiving = false;
  bool _needsEndMarker = false;
  bool _timedPacket = false;
  int? _timedPulseCenterMs;
  final _bits = <int>[];
  final _bytes = <int>[];
  int _byte = 0;
  String _status = _waiting;
  int _bitsPerPulse = 1;
  int pulseCount = 0;
  int startCount = 0;
  int rejectedCount = 0;
  int? _lastPulseMs;
  int? _lastGapMs;
  int? _lastIntervalMs;

  bool get isReceiving => _receiving;
  bool get startInProgress => _firstStartSeen || _checkingSecondStart;
  int? get expectedBits => _bytes.isEmpty ? null : (_bytes.first + 3) * 8;
  int get receivedBits => _bits.length;

  String get framingDetail {
    final interval = _lastIntervalMs;
    if (_timedPacket && interval != null) {
      return 'Last data interval was $interval ms';
    }
    final pulse = _lastPulseMs;
    if (pulse == null) {
      return 'Aim at the LED and press EN on the ESP32 to send START.';
    }
    final gap = _lastGapMs;
    return gap == null
        ? 'Last blink: $pulse ms ON'
        : 'Last blink: $pulse ms ON after $gap ms OFF';
  }

  List<int> get currentBits => List.unmodifiable(_bits);
  String get stateLabel {
    if (!_receiving) {
      if (_checkingSecondStart) return 'Checking second START blink…';
      if (_firstStartSeen) return 'First START blink seen';
      return _status;
    }
    if (_hasAllBytes || _expectingTimedEnd) {
      if (!_needsEndMarker) return 'Checking final OFF gap…';
      return _riseMs == null ? 'Waiting for END marker' : 'Checking END blink…';
    }
    if (_bytes.isEmpty) return 'START accepted • reading length';
    return 'Receiving ${_bits.length} / ${(_bytes.first + 3) * 8} bits';
  }

  bool get _hasAllBytes => _bits.length == expectedBits;
  bool get _expectingTimedEnd =>
      _timedPacket && expectedBits == _bits.length + 2;

  void feed(DetectionResult result) {
    final now = result.timestamp.inMilliseconds;
    final previous = _lastSampleMs;
    if (previous == null || now < previous || now - previous > 165) {
      if (_receiving) _discard('Camera frame gap');
      _candidateSinceMs = null;
      _candidateEdgeMs = null;
      _riseMs = null;
      _clearStart();
      _gapBeforeRiseMs = null;
      _lastSampleMs = now;
      _level = result.isLedOn;
      _fallMs = _level ? null : now;
      return;
    }
    if (now == previous) return;
    _lastSampleMs = now;

    // Confirm the transition with multiple frames and timestamp it halfway
    // between the last old-level sample and the first new-level sample.
    if (result.isLedOn != _level) {
      if (_candidateSinceMs == null) {
        _candidateSinceMs = now;
        _candidateEdgeMs = (previous + now) ~/ 2;
      } else if (now - _candidateSinceMs! >= 18) {
        _level = result.isLedOn;
        _edge(_level, _candidateEdgeMs!);
        _candidateSinceMs = null;
      }
      return;
    }
    _candidateSinceMs = null;

    if (!_receiving) {
      if (_firstStartSeen && !_level && now - _fallMs! > 1150) {
        _clearStart();
        _status = 'Waiting for the next START';
      }
      return;
    }
    final maxOnMs = _timedPacket
        ? 700
        : (_needsEndMarker ? 1460 : (_bitsPerPulse == 1 ? 730 : 1030));
    final timeoutMs = _timedPacket ? _timedTimeoutMs : _quietMs;
    if (_level && now - _riseMs! > maxOnMs) {
      _discard('Pulse too long');
    } else if (!_level && now - _fallMs! >= timeoutMs) {
      if (_hasAllBytes && !_needsEndMarker) {
        _finish();
      } else {
        _discard(
          _hasAllBytes || _expectingTimedEnd
              ? 'END marker missing'
              : 'Incomplete packet',
        );
      }
    }
  }

  void _edge(bool on, int at) {
    if (on) {
      final gap = _fallMs == null ? null : at - _fallMs!;
      _gapBeforeRiseMs = gap;
      _riseMs = at;
      if (gap == null) return;
      final dataGap = gap >= 60 && gap <= 360;
      if (_receiving &&
          !_timedPacket &&
          (!dataGap || (_hasAllBytes && !_needsEndMarker))) {
        _discard(
          _hasAllBytes
              ? 'Unexpected pulse before packet end'
              : 'Unexpected data gap',
        );
      }
      if (_firstStartSeen) {
        // Older START pairs are identified by both long blinks. A wide gap
        // window is safe because ordinary data pulses are shorter than either.
        _legacyStartCandidate = _firstStartAfterQuiet && dataGap;
        _checkingSecondStart = gap >= 75 && gap <= 1150;
        _firstStartSeen = false;
      }
      return;
    }

    _fallMs = at;
    final rise = _riseMs;
    _riseMs = null;
    if (rise == null) return;
    final width = at - rise;
    _lastPulseMs = width;
    _lastGapMs = _gapBeforeRiseMs;
    if (width >= 85 && width <= 1880) pulseCount++;
    final isMarker = width >= 1020 && width <= 1410;
    if (_receiving && _timedPacket) {
      _readTimedPulse(rise, width);
      return;
    }
    if (!_receiving) {
      if (_checkingSecondStart) {
        final legacyStart = _legacyStartCandidate;
        _clearStart();
        if (isMarker) {
          _startPacket(2, needsEndMarker: true);
          return;
        }
        if (legacyStart && _legacyBit(width) != null) {
          _startPacket(1);
        } else {
          _status = 'Second START blink did not match';
        }
      } else if (pulseCount > 0 && _status == _waiting && !isMarker) {
        _status = 'Blinks seen • waiting for START marker';
      }
      if (!_receiving) {
        final quiet = _gapBeforeRiseMs ?? 0;
        if (quiet >= _timedIdleMs && width >= 720 && width <= 995) {
          _startPacket(2, timed: true);
        } else if (quiet >= _quietMs && width >= 1480 && width <= 1880) {
          _startPacket(2);
        } else if (isMarker) {
          _firstStartSeen = true;
          _firstStartAfterQuiet = quiet >= _quietMs;
        }
        return;
      }
    }

    if (_needsEndMarker && isMarker) {
      if (_hasAllBytes) {
        _finish();
      } else {
        _discard('END received before all bytes');
      }
      return;
    }
    if (_hasAllBytes) {
      _discard('END blink did not match');
      return;
    }
    final int symbol;
    if (_bitsPerPulse == 1) {
      final bit = _legacyBit(width);
      if (bit == null) {
        _discard('Unclear pulse');
        return;
      }
      symbol = bit;
    } else {
      // Four widths (180/420/660/900). Keep gaps around decision boundaries.
      final nearest = ((width - 180) / 240).round();
      if (nearest < 0 ||
          nearest > 3 ||
          (width - (180 + 240 * nearest)).abs() > 105) {
        _discard('Unclear symbol');
        return;
      }
      symbol = nearest;
    }

    _appendSymbol(symbol);
  }

  int? _legacyBit(int width) {
    if (width >= 95 && width <= 315) return 0;
    if (width >= 415 && width <= 715) return 1;
    return null;
  }

  void _readTimedPulse(int rise, int width) {
    final end = width >= 340 && width <= 660;
    if ((!end && (width < 65 || width > 270)) || end != _expectingTimedEnd) {
      _discard(
        end
            ? 'END received before all bytes'
            : (_expectingTimedEnd
                  ? 'END blink did not match'
                  : 'Unclear data blink'),
      );
      return;
    }

    // For equal-width blinks, center-to-center is the same encoded interval
    // as rising-edge to rising-edge. Averaging both edges reduces frame jitter.
    final center = rise + (end ? _dataPulseMs : width) ~/ 2;
    final previous = _timedPulseCenterMs;
    _timedPulseCenterMs = center;
    if (previous == null) return;
    final interval = center - previous;
    _lastIntervalMs = interval;
    final rank = ((interval - _shortestIntervalMs) / _intervalStepMs).round();
    if (rank < 0 ||
        rank >= _symbolsByInterval.length ||
        (interval - (_shortestIntervalMs + rank * _intervalStepMs)).abs() >
            62) {
      _discard('Unclear data interval');
      return;
    }
    _appendSymbol(_symbolsByInterval[rank]);
    if (end && _hasAllBytes) _finish();
  }

  void _appendSymbol(int symbol) {
    for (var shift = _bitsPerPulse - 1; shift >= 0; shift--) {
      final bit = (symbol >> shift) & 1;
      _bits.add(bit);
      _byte = (_byte << 1) | bit;
    }
    if (_bits.length % 8 != 0) return;
    _bytes.add(_byte);
    _byte = 0;
    if (_bytes.length == 1 &&
        (_bytes.first < 1 || _bytes.first > maxPayloadBytes)) {
      _discard('Invalid length');
    }
  }

  void _startPacket(
    int bitsPerPulse, {
    bool needsEndMarker = false,
    bool timed = false,
  }) {
    _clearPacket();
    _clearStart();
    _receiving = true;
    _bitsPerPulse = bitsPerPulse;
    _needsEndMarker = needsEndMarker || timed;
    _timedPacket = timed;
    startCount++;
  }

  void _finish() {
    final end = 1 + _bytes.first;
    var crc = 0xffff;
    for (final value in _bytes.take(end)) {
      crc ^= value << 8;
      for (var bit = 0; bit < 8; bit++) {
        crc = ((crc & 0x8000) == 0 ? crc << 1 : (crc << 1) ^ 0x1021) & 0xffff;
      }
    }
    if (crc != ((_bytes[end] << 8) | _bytes[end + 1])) {
      _discard('CRC failed');
      return;
    }
    final String text;
    try {
      text = utf8.decode(_bytes.sublist(1, end));
    } on FormatException {
      _discard('Invalid text');
      return;
    }
    final payloadBits = _bits.sublist(8, end * 8).join();
    _clearPacket();
    _status = 'Packet verified • waiting for next';
    onMessageDecoded?.call(text, payloadBits);
  }

  void _discard(String reason) {
    rejectedCount++;
    _clearPacket();
    _status = '$reason • waiting for repeat';
  }

  void _clearStart() {
    _firstStartSeen = false;
    _firstStartAfterQuiet = false;
    _checkingSecondStart = false;
    _legacyStartCandidate = false;
  }

  void _clearPacket() {
    _bits.clear();
    _bytes.clear();
    _byte = 0;
    _receiving = false;
    _timedPacket = false;
    _timedPulseCenterMs = null;
    _lastIntervalMs = null;
  }

  void reset() {
    _clearPacket();
    _lastSampleMs = null;
    _candidateSinceMs = null;
    _candidateEdgeMs = null;
    _riseMs = null;
    _fallMs = null;
    _gapBeforeRiseMs = null;
    _clearStart();
    _level = false;
    _status = _waiting;
    pulseCount = 0;
    startCount = 0;
    rejectedCount = 0;
    _lastPulseMs = null;
    _lastGapMs = null;
  }
}
