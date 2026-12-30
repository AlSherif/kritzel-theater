// SPDX-License-Identifier: AGPL-3.0-or-later

import 'check_pictures_use_case.dart';

/// How the family is about to share pictures (plan image-check).
enum ShareWay {
  /// A file the family sends on (the `.story` export): a parent's decision.
  export,

  /// An online upload: public, so it must be checked.
  upload,
}

/// What follows a check, by [decideShare].
enum ShareDecision {
  /// Share (after the caller's own parent gate).
  proceed,

  /// Share, but the caller's parent gate says that the pictures could not be checked.
  proceedUnchecked,

  /// Warn: a grown-up may share anyway behind the parent gate.
  warn,

  /// Do not share.
  block,
}

/// The one rule of what a check's [outcome] means for a [way] of sharing (owner, 2026-12-30;
/// plan image-check, Decisions 4 and 5). Both callers, the export and the upload, read it, so it
/// cannot drift between them:
///
/// | Outcome              | export             | upload |
/// | -------------------- | ------------------ | ------ |
/// | `PicturesClear`      | `proceed`          | `proceed` |
/// | `PicturesFlagged`    | `warn`             | `block` |
/// | `PicturesNotChecked` | `proceedUnchecked` | `block` |
ShareDecision decideShare(PictureCheckOutcome outcome, ShareWay way) =>
    switch ((outcome, way)) {
      (PicturesClear(), _) => ShareDecision.proceed,
      (PicturesFlagged(), ShareWay.export) => ShareDecision.warn,
      (PicturesFlagged(), ShareWay.upload) => ShareDecision.block,
      (PicturesNotChecked(), ShareWay.export) => ShareDecision.proceedUnchecked,
      (PicturesNotChecked(), ShareWay.upload) => ShareDecision.block,
    };
