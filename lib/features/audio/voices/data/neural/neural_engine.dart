// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

/// One loaded own voice as the neural voice uses it: text → phonemes → float samples. The ONNX
/// adapter is `OnnxVoice`; tests pass a fake.
abstract interface class NeuralEngine {
  /// Samples per second of [synthesize]'s output.
  int get sampleRate;

  /// The voice's normal length scale (its config); higher is slower.
  double get lengthScale;

  /// The voice's phonemes for a line of text (normalized, every word kept).
  Future<String> phonemize(String line);

  /// Renders [phonemes] at [lengthScale]; float samples (−1.0…1.0) at [sampleRate].
  Future<Float32List> synthesize(String phonemes,
      {required double lengthScale});

  /// Frees the models.
  Future<void> close();
}
