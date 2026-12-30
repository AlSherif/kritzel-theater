// SPDX-License-Identifier: AGPL-3.0-or-later

import 'picture_check.dart';

/// What the check found in the pictures about to be shared (plan image-check).
sealed class PictureCheckOutcome {
  const PictureCheckOutcome();
}

/// Every picture was checked and none was noticed (also: no pictures at all).
final class PicturesClear extends PictureCheckOutcome {
  const PicturesClear();
}

/// At least one picture was flagged: [ids] are the flagged pictures' ids, in the given order.
/// A flag wins over "not checked".
final class PicturesFlagged extends PictureCheckOutcome {
  const PicturesFlagged(this.ids);

  final List<String> ids;
}

/// None was flagged, but [ids] could not be checked (no way of checking in this build, a model
/// failure or an unreadable picture).
final class PicturesNotChecked extends PictureCheckOutcome {
  const PicturesNotChecked(this.ids);

  final List<String> ids;
}

/// The use case "check the pictures about to be shared" (plan image-check; ADR "Pictures are
/// checked on the device before sharing"): runs every available [PictureChecker] over every
/// picture and sums their findings up. Only the export and the upload call it, never a scan or
/// an AI send. It returns only the outcome: nothing is stored, logged or sent, and it holds no
/// state between runs.
///
/// Rules:
/// - a picture is flagged when any available checker flags it; a flag wins over "not checked";
/// - a picture is not checked when no checker is available, or every available checker returns
///   [PictureFinding.notChecked] for it;
/// - an empty list is [PicturesClear]; no picture is skipped, sampled or cut;
/// - a cancelled run throws (the caller treats it as "sharing stopped").
final class CheckPictures {
  CheckPictures(List<PictureChecker> checkers)
      : _checkers = List.unmodifiable(checkers);

  final List<PictureChecker> _checkers;

  /// Checks [pictures]. [onProgress] gets the pictures done so far (summed over the available
  /// checkers) and the total. Throws [CheckPicturesCancelled] when [cancelled] says so.
  Future<PictureCheckOutcome> call(List<PictureToCheck> pictures,
      {bool Function()? cancelled,
      void Function(int done, int of)? onProgress}) async {
    final stop = cancelled ?? () => false;
    void check() {
      if (stop()) throw const CheckPicturesCancelled();
    }

    if (pictures.isEmpty) return const PicturesClear();
    check();
    final available = <PictureChecker>[];
    for (final checker in _checkers) {
      if (await _available(checker)) available.add(checker);
      check();
    }
    final n = pictures.length;
    final flagged = List.filled(n, false);
    final checked = List.filled(n, false);
    final bytes = [for (final p in pictures) p.bytes];
    final total = n * available.length;
    for (final (k, checker) in available.indexed) {
      List<PictureFinding> findings;
      try {
        findings = await checker.check(bytes,
            cancelled: stop,
            onProgress: onProgress == null
                ? null
                : (done) => onProgress(k * n + done.clamp(0, n), total));
      } on Object {
        // A cancel stops the whole run; any other failure of one checker leaves its
        // pictures not checked by it.
        check();
        continue;
      }
      check();
      if (findings.length != n) continue;
      for (var i = 0; i < n; i++) {
        switch (findings[i]) {
          case PictureFinding.flagged:
            flagged[i] = true;
            checked[i] = true;
          case PictureFinding.clear:
            checked[i] = true;
          case PictureFinding.notChecked:
            break;
        }
      }
      onProgress?.call((k + 1) * n, total);
    }
    final flaggedIds = [
      for (var i = 0; i < n; i++)
        if (flagged[i]) pictures[i].id,
    ];
    if (flaggedIds.isNotEmpty) return PicturesFlagged(flaggedIds);
    final unchecked = [
      for (var i = 0; i < n; i++)
        if (!checked[i]) pictures[i].id,
    ];
    if (unchecked.isNotEmpty) return PicturesNotChecked(unchecked);
    return const PicturesClear();
  }

  Future<bool> _available(PictureChecker checker) async {
    try {
      return await checker.available();
    } on Object {
      return false;
    }
  }
}

/// Thrown by [CheckPictures] when its run was cancelled: sharing stopped.
final class CheckPicturesCancelled implements Exception {
  const CheckPicturesCancelled();

  @override
  String toString() => 'CheckPicturesCancelled';
}
