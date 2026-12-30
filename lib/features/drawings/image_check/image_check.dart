// SPDX-License-Identifier: AGPL-3.0-or-later

/// `image_check`, a part of `drawings`: the on-device check of the pictures a family is about to
/// share (plan image-check): the use case `CheckPictures`, the one rule `decideShare` (an export
/// warns, an upload blocks) and the flow `sharePicturesAfterCheck`. Only the export and the upload
/// use it, never a scan or an AI send; its result is never stored, logged or sent.
///
/// The entry the other parts of `drawings` use (the module's own public entry is `drawings.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/drawings.md, "Structure (level 2)".
library;

export 'domain/check_pictures_use_case.dart'
    show
        CheckPictures,
        CheckPicturesCancelled,
        PictureCheckOutcome,
        PicturesClear,
        PicturesFlagged,
        PicturesNotChecked;
export 'domain/picture_check.dart'
    show
        ImageCheckRules,
        PictureChecker,
        PictureFinding,
        PictureScorer,
        PictureToCheck,
        ScoreChecker,
        noPictureChecker;
export 'domain/share_decision.dart' show ShareDecision, ShareWay, decideShare;
export 'presentation/image_check_providers.dart'
    show checkPicturesProvider, pictureCheckersProvider;
export 'presentation/share_pictures_flow.dart'
    show ShareAfterCheck, ShareCheckResult, sharePicturesAfterCheck;
