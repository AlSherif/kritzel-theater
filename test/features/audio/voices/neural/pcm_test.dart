// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/pcm.dart';

/// [seconds] of a sine at [hz], sampled at [rate].
Float32List sine(double hz, double seconds, int rate) => Float32List.fromList([
      for (var i = 0; i < (seconds * rate).round(); i++)
        0.5 * math.sin(2 * math.pi * hz * i / rate)
    ]);

/// The frequency of [samples] from its upward zero crossings.
double frequency(Float32List samples, int rate) {
  var crossings = 0;
  for (var i = 1; i < samples.length; i++) {
    if (samples[i - 1] < 0 && samples[i] >= 0) crossings++;
  }
  return crossings / (samples.length / rate);
}

void main() {
  const rate = 22050;

  for (final pitch in [0.78, 1.0, 1.3]) {
    test('pitch $pitch by resampling keeps the length of a line', () {
      // The voice renders the line pitch× longer (compensated length scale) ...
      final scale = compensatedLengthScale(base: 1.0, speed: 1.0, pitch: pitch);
      expect(scale, closeTo(pitch, 1e-9));
      const seconds = 2.0;
      final rendered = sine(200, seconds * scale, rate);
      // ... and resampling brings it back, at the new pitch.
      final out = resample(rendered, pitch);
      expect((out.length - seconds * rate).abs(), lessThanOrEqualTo(1),
          reason: 'duration within one frame');
      expect(frequency(out, rate), closeTo(200 * pitch, 3));
    });
  }

  test('speed shortens the length scale, pitch is clamped', () {
    expect(compensatedLengthScale(base: 1.0, speed: 1.25, pitch: 1.0), 0.8);
    expect(neuralPitch(2.0), 1.35);
    expect(neuralPitch(0.5), 0.75);
    expect(neuralPitch(1.1), 1.1);
  });

  test('a WAV file: 16-bit mono PCM with a correct header', () {
    final bytes = wavBytes(Float32List.fromList([0, 1, -1, 2]), rate);
    final data = ByteData.sublistView(bytes);
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
    expect(data.getUint32(24, Endian.little), rate);
    expect(data.getUint16(34, Endian.little), 16);
    expect(data.getUint32(40, Endian.little), 8);
    expect(bytes.length, 44 + 8);
    expect(data.getInt16(46, Endian.little), 32767);
    expect(data.getInt16(48, Endian.little), -32767);
    expect(data.getInt16(50, Endian.little), 32767, reason: 'clipped');
    expect(pcmDuration(rate, rate), const Duration(seconds: 1));
  });
}
