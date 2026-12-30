// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

/// One picture about to be shared (plan image-check): [id] is the caller's own name for it (an
/// export uses the path in its archive), [bytes] an encoded PNG or JPEG. The check reads exactly
/// the bytes that will leave the device, plates and stage set snapshots included.
final class PictureToCheck {
  const PictureToCheck(this.id, this.bytes);

  final String id;
  final Uint8List bytes;
}

/// What one way of checking says about one picture.
enum PictureFinding {
  /// Checked, nothing noticed.
  clear,

  /// Checked, it may show nudity.
  flagged,

  /// Not checked: no model in the build, a model failure or an unreadable picture.
  notChecked,
}

/// One way of checking pictures on the device. Step 1 has one (the model, [ScoreChecker]);
/// step 2 adds Apple's SensitiveContentAnalysis, which answers yes or no, so the port speaks in
/// findings and the threshold sits in [ScoreChecker].
abstract interface class PictureChecker {
  /// Whether this way of checking can run on this device and build.
  Future<bool> available();

  /// One finding per picture of [pictures], in order. Never throws for a single bad picture: that
  /// one is [PictureFinding.notChecked]. Throws when [cancelled] says so between pictures.
  /// [onProgress], when given, gets the number of pictures done so far.
  Future<List<PictureFinding>> check(List<Uint8List> pictures,
      {bool Function()? cancelled, void Function(int done)? onProgress});
}

/// A model that scores a picture from 0 (nothing noticed) to 1.
abstract interface class PictureScorer {
  /// Whether the model is in this build and opens.
  Future<bool> available();

  /// One score per picture of [pictures], in order; null where a picture could not be scored.
  /// [onProgress] gets the number of pictures done so far. Throws when [cancelled] says so
  /// between pictures.
  Future<List<double?>> scores(List<Uint8List> pictures,
      {bool Function()? cancelled, void Function(int done)? onProgress});
}

/// The image check's one rule for the model's score: a picture is flagged when its score is at
/// least [flagAt]. The same for every story audience (owner, 2026-12-30): the check does not
/// read who the story is for.
final class ImageCheckRules {
  const ImageCheckRules({this.flagAt = 0.8});

  /// The lowest score that flags a picture.
  final double flagAt;
}

/// A [PictureScorer] with the threshold of [rules]: flagged when the score is at least
/// [ImageCheckRules.flagAt], not checked where the scorer gave no score.
final class ScoreChecker implements PictureChecker {
  ScoreChecker(this._scorer, {this.rules = const ImageCheckRules()});

  final PictureScorer _scorer;
  final ImageCheckRules rules;

  @override
  Future<bool> available() => _scorer.available();

  @override
  Future<List<PictureFinding>> check(List<Uint8List> pictures,
      {bool Function()? cancelled, void Function(int done)? onProgress}) async {
    final scores = await _scorer.scores(pictures,
        cancelled: cancelled, onProgress: onProgress);
    if (scores.length != pictures.length) {
      throw StateError('the scorer gave ${scores.length} scores for '
          '${pictures.length} pictures');
    }
    return [for (final score in scores) findingOf(score)];
  }

  /// The finding for one [score].
  PictureFinding findingOf(double? score) => switch (score) {
        null => PictureFinding.notChecked,
        final s when s.isNaN => PictureFinding.notChecked,
        final s when s >= rules.flagAt => PictureFinding.flagged,
        _ => PictureFinding.clear,
      };
}

/// A [PictureChecker] that is never available (tests, a build without any way of checking).
const PictureChecker noPictureChecker = _NoPictureChecker();

final class _NoPictureChecker implements PictureChecker {
  const _NoPictureChecker();

  @override
  Future<bool> available() async => false;

  @override
  Future<List<PictureFinding>> check(List<Uint8List> pictures,
          {bool Function()? cancelled,
          void Function(int done)? onProgress}) async =>
      [for (final _ in pictures) PictureFinding.notChecked];
}
