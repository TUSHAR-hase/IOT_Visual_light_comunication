import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vlc_receiver/models/detection_result.dart';
import 'package:vlc_receiver/services/led_contrast.dart';
import 'package:vlc_receiver/services/led_halo.dart';
import 'package:vlc_receiver/services/vlc_decoder_service.dart';

// Independent wire vector: CRC-16/CCITT-FALSE over 05 48 45 4C 4C 4F is 15CB.
const hello = [5, 0x48, 0x45, 0x4c, 0x4c, 0x4f, 0x15, 0xcb];
// CRC-16/CCITT-FALSE over 03 49 4F 54 is 9BA3.
const iot = [3, 0x49, 0x4f, 0x54, 0x9b, 0xa3];
typedef Pulse = (bool, int);

List<Pulse> packet(List<int> bytes) => [
  (false, 1000),
  (true, 1200),
  (false, 200),
  for (final byte in bytes)
    for (int bit = 7; bit >= 0; bit--) ...[
      (true, byte & (1 << bit) == 0 ? 200 : 550),
      (false, 200),
    ],
  (false, 1000),
];

List<Pulse> fastPacket(List<int> bytes) => [
  (false, 1200),
  (true, 1700),
  (false, 210),
  for (final byte in bytes)
    for (var shift = 6; shift >= 0; shift -= 2) ...[
      (true, 180 + 240 * ((byte >> shift) & 3)),
      (false, 210),
    ],
  (false, 1600),
];

List<Pulse> packetWithMarkers(List<int> bytes) {
  final data = fastPacket(bytes);
  return [
    // Start listening after the inter-packet pause has already begun.
    (false, 250),
    (true, 1200),
    (false, 500),
    (true, 1200),
    (false, 210),
    ...data.sublist(3, data.length - 1),
    (true, 1200),
    (false, 1600),
  ];
}

List<Pulse> intervalPacket(List<int> bytes) {
  const interval = [445, 320, 570, 695];
  return [
    (false, 1000),
    (true, 850),
    (false, 220),
    for (final byte in bytes)
      for (var shift = 6; shift >= 0; shift -= 2) ...[
        (true, 160),
        (false, interval[(byte >> shift) & 3] - 160),
      ],
    (true, 500),
    (false, 950),
  ];
}

typedef Sample = bool Function(bool, int);

List<(String, String)> replay(
  List<Pulse> pulses, {
  int fps = 30,
  int phase = 0,
  int? gapStart,
  int gapMs = 0,
  Sample? sample,
  void Function(VlcDecoderService)? observe,
}) {
  final output = <(String, String)>[];
  final decoder = VlcDecoderService(
    onMessageDecoded: (text, bits) => output.add((text, bits)),
  );
  final random = Random(71 + phase);
  var t = phase;
  var end = 0;
  for (final (on, length) in pulses) {
    end += length;
    while (t < end) {
      if (gapStart == null || t < gapStart || t >= gapStart + gapMs) {
        decoder.feed(
          DetectionResult(
            isLedOn: sample?.call(on, t) ?? on,
            brightness: 0,
            confidence: 1,
            timestamp: Duration(milliseconds: t),
          ),
        );
        observe?.call(decoder);
      }
      t += (1000 / fps).round() + random.nextInt(11) - 5;
    }
  }
  return output;
}

void main() {
  const expected = [('HELLO', '0100100001000101010011000100110001001111')];
  const expectedIot = [('IOT', '010010010100111101010100')];

  test('halo signal recovers IOT in the presence of a static blue surface', () {
    const width = 48, height = 40, stride = 104;
    final chroma = Uint8List(stride * height);
    final halo = LedHalo();
    expect(
      replay(
        intervalPacket(iot),
        fps: 30,
        sample: (on, t) {
          chroma.fillRange(0, chroma.length, 125 + t ~/ 250 % 10);
          for (var y = 16; y < 24; y++) {
            for (var x = 9; x < 18; x++) {
              chroma[y * stride + 2 * x] = 190;
            }
          }
          if (on) {
            for (var y = 10; y < 30; y++) {
              for (var x = 16; x < 38; x++) {
                chroma[y * stride + 2 * x] = 204;
              }
            }
          }
          halo.measure(chroma, width, height, stride, 2, t);
          return halo.isOn;
        },
      ),
      expectedIot,
    );
  });

  test('sends IOT in under 14 seconds using 26 pulses', () {
    final pulses = intervalPacket(iot);
    expect(pulses.where((pulse) => pulse.$1).length, 26);
    expect(
      pulses
          .sublist(1, pulses.length - 1)
          .fold(0, (time, pulse) => time + pulse.$2),
      13250,
    );
    for (final fps in [15, 24, 30, 60]) {
      for (final phase in [0, 9, 24, 41, 56]) {
        expect(
          replay(pulses, fps: fps, phase: phase),
          expectedIot,
          reason: 'FPS $fps, phase $phase',
        );
      }
    }
  });

  test('interval framing checks the END marker and CRC before publishing', () {
    final pulses = intervalPacket(iot);
    final wrongEnd = [...pulses];
    wrongEnd[wrongEnd.length - 2] = (true, 160);
    final missingEnd = [...pulses]..removeAt(pulses.length - 2);
    final crcError = intervalPacket([...iot]..[4] ^= 8);
    for (final bad in [wrongEnd, missingEnd, crcError]) {
      expect(replay(bad), isEmpty);
      expect(replay([...bad, ...pulses]), expectedIot);
    }
    expect(replay(pulses, gapStart: 6200, gapMs: 45), expectedIot);
  });

  test('legacy START pair tolerates measured gaps outside the old window', () {
    for (final gap in [250, 345, 700, 910]) {
      final pulses = packetWithMarkers(iot)
        ..[0] = (false, 1000)
        ..[2] = (false, gap);
      expect(replay(pulses), expectedIot, reason: 'START gap $gap');
    }
  });

  test('decodes the ESP32 wire vector with jitter and varying frame phase', () {
    for (final fps in [15, 24, 30, 60]) {
      for (final phase in [0, 9, 31, 49]) {
        expect(replay(packet(hello), fps: fps, phase: phase), expected);
      }
    }
  });

  test(
    'keeps UTF-8 and spaces, checks maximum length and rejects malformed text',
    () {
      final spaced = packet([5, 0x20, 0xe0, 0xa4, 0xb9, 0x20, 0x20, 0xe4]);
      expect(replay(spaced).single.$1, ' ह ');
      final maximum = packet([64, ...List.filled(64, 65), 0x8b, 0x2a]);
      expect(replay(maximum).single.$1, 'A' * 64);
      expect(replay(packet([1, 0xff, 0x30, 0xce])), isEmpty);
      expect(replay([...packet(hello), ...packet(hello)]), [
        ...expected,
        ...expected,
      ]);
    },
  );

  test('new transmit timing reads all four symbols and checks CRC', () {
    for (final fps in [12, 15, 30, 60]) {
      for (final phase in [0, 24, 45, 72]) {
        expect(replay(fastPacket(hello), fps: fps, phase: phase), expected);
      }
    }
    final damaged = [...hello]..[2] ^= 8;
    expect(replay(fastPacket(damaged)), isEmpty);
    expect(replay([...fastPacket(damaged), ...packet(hello)]), expected);
  });

  test('locks on the double START and publishes only after END', () {
    for (final fps in [12, 15, 30, 60]) {
      final states = <String>{};
      expect(
        replay(
          packetWithMarkers(hello),
          fps: fps,
          observe: (decoder) => states.add(decoder.stateLabel),
        ),
        expected,
      );
      expect(
        states,
        containsAllInOrder([
          'First START blink seen',
          'Checking second START blink…',
          'START accepted • reading length',
          'Waiting for END marker',
          'Checking END blink…',
          'Packet verified • waiting for next',
        ]),
      );
    }
  });

  test('explains bad markers and recovers on the next framed packet', () {
    final noEnd = packetWithMarkers(hello);
    noEnd.removeAt(noEnd.length - 2);
    final wrongEnd = packetWithMarkers(hello);
    wrongEnd[wrongEnd.length - 2] = (true, 660);
    final earlyEnd = packetWithMarkers(hello)..removeRange(17, 21);
    final badStart = packetWithMarkers(hello)..[3] = (true, 660);
    final badCrc = [...hello]..[2] ^= 8;
    for (final (damaged, diagnostic) in [
      (noEnd, 'END marker missing'),
      (wrongEnd, 'END blink did not match'),
      (earlyEnd, 'END received before all bytes'),
      (badStart, 'Second START blink did not match'),
      (packetWithMarkers(badCrc), 'CRC failed'),
    ]) {
      final states = <String>{};
      expect(
        replay(damaged, observe: (decoder) => states.add(decoder.stateLabel)),
        isEmpty,
      );
      expect(states, contains(startsWith(diagnostic)));
      expect(replay([...damaged, ...packetWithMarkers(hello)]), expected);
    }
  });

  test('bright area ignores the wall when exposure changes during a packet', () {
    const width = 144, height = 108;
    final image = Uint8List(width * height);
    final contrast = LedContrast();
    expect(
      replay(
        fastPacket(hello),
        fps: 24,
        sample: (on, time) {
          final wall = 65 + (time ~/ 160 % 4) * 43;
          final shift = (time ~/ 350 % 9) - 4;
          image.fillRange(0, image.length, wall);
          for (var y = 0; y < height; y++) {
            for (var x = 75 + shift; x < width; x++) {
              image[y * width + x] = (wall + 20).clamp(0, 216);
            }
          }
          if (on) {
            // Simulates the large clipped core drifting off the small reticle.
            for (var y = 49; y < 62; y++) {
              for (var x = 85 + shift; x < 99 + shift; x++) {
                image[y * width + x] = 235;
              }
            }
          }
          contrast.measure(image, width, height, width, 1, time);
          return contrast.hasHighlight;
        },
      ),
      expected,
    );
  });

  test('accepts one lost sample and a one-frame flash', () {
    expect(
      replay(
        packet(hello),
        gapStart: 3021,
        gapMs: 40,
        sample: (on, t) => (t >= 4310 && t < 4340) ? !on : on,
      ),
      expected,
    );
  });

  test('rejects damaged packets and acquires the next valid start', () {
    final badCrc = [...hello]..[3] ^= 1;
    final wrongLength = [...hello]..[0] = 4;
    final shortPacket = packet(hello)..removeRange(23, 29);
    final ambiguous = packet(hello)..[7] = (true, 375);
    final badGap = packet(hello)..[10] = (false, 420);
    final extraBit = packet(hello)
      ..insertAll(packet(hello).length - 1, [(true, 200), (false, 200)]);
    for (final bad in [
      packet(badCrc),
      packet(wrongLength),
      packet([0]),
      packet([65]),
      packet(hello.sublist(0, 5)),
      shortPacket,
      ambiguous,
      badGap,
      extraBit,
      packet(hello).sublist(29),
      [(false, 1000), (true, 4500), (false, 1000)],
    ]) {
      expect(replay(bad), isEmpty);
      expect(replay([...bad, ...packet(hello)]), expected);
    }
  });

  test(
    'drops a packet after a camera stall even if no bit changed during it',
    () {
      expect(replay(packet(hello), gapStart: 11000, gapMs: 320), isEmpty);
      expect(
        replay(
          [...packet(hello), ...packet(hello)],
          gapStart: 11000,
          gapMs: 320,
        ),
        expected,
      );
    },
  );

  test('LED contrast and decoder read a small moving spot amid ambient changes', () {
    // Padded rows, interleaved pixel stride and an unrelated steady reflection.
    const w = 120, h = 96, stride = 253;
    final pixels = Uint8List(stride * h);
    final contrast = LedContrast();
    expect(
      replay(
        packet(hello),
        sample: (on, t) {
          final ambient = 45 + (t ~/ 1600 % 4) * 18;
          pixels.fillRange(0, pixels.length, ambient);
          for (int y = 43; y <= 46; y++) {
            for (int x = 54; x <= 57; x++) {
              pixels[y * stride + 2 * x] = ambient + 100;
            }
          }
          if (on) {
            final cx = 63 + t ~/ 900 % 3;
            for (int y = 48; y < 51; y++) {
              for (int x = cx; x < cx + 3; x++) {
                pixels[y * stride + 2 * x] = ambient + 63;
              }
            }
          }
          contrast.measure(pixels, w, h, stride, 2, t);
          return contrast.isOn;
        },
      ),
      expected,
    );
  });

  test('uniform lighting changes and stationary highlights stay OFF', () {
    final contrast = LedContrast();
    final pixels = Uint8List(80 * 80);
    for (var i = 0; i < 90; i++) {
      final level = i % 2 == 0 ? 50 : 130;
      pixels.fillRange(0, pixels.length, level);
      pixels[40 * 80 + 40] = level + 70;
      contrast.measure(pixels, 80, 80, 80, 1, 33 * i);
      expect(contrast.isOn, isFalse);
    }
  });
}
