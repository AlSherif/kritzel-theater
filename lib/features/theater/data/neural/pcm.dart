// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

/// Resamples [samples] by [factor] with linear interpolation: factor 1.25 makes the sound 1.25×
/// higher and its duration 1/1.25. The own voice renders a line [factor]× longer first
/// ([compensatedLengthScale]), so after this the line keeps its length and only its pitch
/// changes (plan own-neural-voice decision 7).
///
/// Raising the pitch drops samples; a short moving average first keeps the dropped part's
/// high frequencies from folding back as noise.
Float32List resample(Float32List samples, double factor) {
  if (factor <= 0 || !factor.isFinite) {
    throw ArgumentError.value(factor, 'factor', 'must be positive');
  }
  if (factor == 1.0 || samples.isEmpty) return samples;
  final source = factor > 1.0 ? _smooth(samples, factor) : samples;
  final length = math.max(1, (samples.length / factor).round());
  final out = Float32List(length);
  for (var i = 0; i < length; i++) {
    final position = i * factor;
    final index = position.floor();
    final fraction = position - index;
    final a = source[math.min(index, source.length - 1)];
    final b = source[math.min(index + 1, source.length - 1)];
    out[i] = a + (b - a) * fraction;
  }
  return out;
}

/// A moving average over about [factor] samples (a simple low-pass before decimation).
Float32List _smooth(Float32List samples, double factor) {
  final width = factor.ceil();
  if (width < 2) return samples;
  final out = Float32List(samples.length);
  var sum = 0.0;
  for (var i = 0; i < samples.length; i++) {
    sum += samples[i];
    if (i >= width) sum -= samples[i - width];
    out[i] = sum / math.min(i + 1, width);
  }
  return out;
}

/// The Piper length scale that renders a line at [speed] (1.0 = the voice's normal; higher is
/// faster) and leaves room for the pitch change: the line is rendered [pitch]× longer, and
/// [resample] by [pitch] brings it back to its length at the new pitch.
double compensatedLengthScale(
        {required double base, required double speed, required double pitch}) =>
    base / speed * pitch;

/// The pitch the own voice can make by resampling: [pitch] kept within 0.75–1.35 (beyond it the
/// voice sounds broken; tuned by ear).
double neuralPitch(double pitch) => pitch.clamp(0.75, 1.35);

/// A mono 16-bit PCM WAV file of [samples] (−1.0…1.0, clipped) at [sampleRate].
Uint8List wavBytes(Float32List samples, int sampleRate) {
  final data = samples.length * 2;
  final bytes = ByteData(44 + data);
  void ascii(int offset, String text) {
    for (var i = 0; i < text.length; i++) {
      bytes.setUint8(offset + i, text.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  bytes.setUint32(4, 36 + data, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little); // fmt chunk size
  bytes.setUint16(20, 1, Endian.little); // PCM
  bytes.setUint16(22, 1, Endian.little); // mono
  bytes.setUint32(24, sampleRate, Endian.little);
  bytes.setUint32(28, sampleRate * 2, Endian.little); // byte rate
  bytes.setUint16(32, 2, Endian.little); // block align
  bytes.setUint16(34, 16, Endian.little); // bits per sample
  ascii(36, 'data');
  bytes.setUint32(40, data, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    final value = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    bytes.setInt16(44 + i * 2, value, Endian.little);
  }
  return bytes.buffer.asUint8List();
}

/// The duration of [sampleCount] samples at [sampleRate].
Duration pcmDuration(int sampleCount, int sampleRate) =>
    Duration(microseconds: (sampleCount * 1000000 / sampleRate).round());
