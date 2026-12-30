// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../themes/themes.dart';
import '../domain/check_pictures_use_case.dart';
import '../domain/picture_check.dart';
import '../domain/share_decision.dart';
import 'image_check_providers.dart';

/// How the check before sharing ended (plan image-check). The caller shares only on [clear]
/// or [allowedByParent].
enum ShareAfterCheck {
  /// Nothing was noticed (or, for an export, the pictures could not be checked: see
  /// [ShareCheckResult.gateNote]). The caller still asks its own parent gate: sharing is always
  /// gated.
  clear,

  /// A grown-up passed the parent gate here and chose "Share anyway". The caller does not ask
  /// the gate again.
  allowedByParent,

  /// Sharing stopped: nothing is written or shared.
  stopped,
}

/// The result of [sharePicturesAfterCheck]: [after], and on [ShareAfterCheck.clear] for pictures
/// that could not be checked the line [gateNote] for the caller's parent gate (its `detail`).
final class ShareCheckResult {
  const ShareCheckResult(this.after, {this.gateNote});

  final ShareAfterCheck after;

  /// "The pictures could not be checked on this device.", or null.
  final String? gateNote;

  /// Whether the caller may share (after its own gate when [after] is [ShareAfterCheck.clear]).
  bool get mayShare => after != ShareAfterCheck.stopped;
}

/// How long the check may take before the wait is shown.
const imageCheckWaitAfter = Duration(milliseconds: 300);

/// Checks [pictures] on the device and leads the family through what follows (plan
/// image-check; the rule is [decideShare]):
/// 1. a wait with "Stop", only when the check takes longer than [imageCheckWaitAfter];
/// 2. nothing noticed: [ShareAfterCheck.clear], nothing else shown;
/// 3. an export whose pictures could not be checked: [ShareAfterCheck.clear] with
///    [ShareCheckResult.gateNote];
/// 4. a flag: the warning, written for a child, with no picture and no reason; then the parent
///    gate; then the grown-ups' page with the flagged pictures: for an export "Share anyway"
///    ([ShareAfterCheck.allowedByParent]) or "Don't share", for an upload only "Close";
/// 5. an upload whose pictures could not be checked: a note that it can't go online.
///
/// Only the export and the upload call it, never a scan or an AI send. Nothing of it is
/// remembered, stored, logged or sent: the next export checks again. [check] replaces
/// [checkPicturesProvider] (the developer screen's stand-in).
Future<ShareCheckResult> sharePicturesAfterCheck(
  BuildContext context,
  WidgetRef ref, {
  required List<PictureToCheck> pictures,
  required ShareWay way,
  CheckPictures? check,
}) async {
  final CheckPictures run = check ?? ref.read(checkPicturesProvider);
  final outcome = await _checkWithWait(context, run, pictures);
  if (outcome == null || !context.mounted) {
    return const ShareCheckResult(ShareAfterCheck.stopped);
  }
  final l10n = AppLocalizations.of(context);
  switch (decideShare(outcome, way)) {
    case ShareDecision.proceed:
      return const ShareCheckResult(ShareAfterCheck.clear);
    case ShareDecision.proceedUnchecked:
      return ShareCheckResult(ShareAfterCheck.clear,
          gateNote: l10n.imageCheckNotChecked);
    case ShareDecision.warn:
    case ShareDecision.block:
      if (outcome is! PicturesFlagged) {
        // an upload with pictures that could not be checked
        await showPaperDialog<void>(context,
            builder: (_) => const ImageCheckNotCheckedNote());
        return const ShareCheckResult(ShareAfterCheck.stopped);
      }
      final look = await showPaperDialog<bool>(context,
          builder: (_) => const ImageCheckWarning());
      if (look != true || !context.mounted) {
        return const ShareCheckResult(ShareAfterCheck.stopped);
      }
      if (!await confirmByParent(context, action: l10n.imageCheckGateAction) ||
          !context.mounted) {
        return const ShareCheckResult(ShareAfterCheck.stopped);
      }
      final flagged = outcome.ids.toSet();
      final shown = [
        for (final p in pictures)
          if (flagged.contains(p.id)) p,
      ];
      final share = await Navigator.of(context).push<bool>(themedRoute((_) =>
          ParentAreaScope(
              child: FlaggedPicturesPage(pictures: shown, way: way))));
      return share == true && way == ShareWay.export
          ? const ShareCheckResult(ShareAfterCheck.allowedByParent)
          : const ShareCheckResult(ShareAfterCheck.stopped);
  }
}

/// Runs [run] over [pictures]; shows the wait with "Stop" once it takes longer than
/// [imageCheckWaitAfter]. Null when the family stopped it.
Future<PictureCheckOutcome?> _checkWithWait(BuildContext context,
    CheckPictures run, List<PictureToCheck> pictures) async {
  var stopped = false;
  final result = Completer<PictureCheckOutcome?>();
  NavigatorState? wait;
  unawaited(() async {
    try {
      final outcome = await run(pictures, cancelled: () => stopped);
      if (!result.isCompleted) result.complete(outcome);
    } on CheckPicturesCancelled {
      if (!result.isCompleted) result.complete(null);
    } on Object {
      // A check that broke counts as "not checked": the rule decides what follows.
      if (!result.isCompleted) {
        result.complete(PicturesNotChecked([for (final p in pictures) p.id]));
      }
    }
  }());
  final timer = Timer(imageCheckWaitAfter, () {
    if (result.isCompleted || !context.mounted) return;
    // a dialog goes on the root navigator (showDialog's default)
    wait = Navigator.of(context, rootNavigator: true);
    unawaited(showPaperDialog<void>(context,
        barrierDismissible: false,
        builder: (_) => ImageCheckWait(onStop: () {
              stopped = true;
              if (!result.isCompleted) result.complete(null);
            })));
  });
  try {
    return await result.future;
  } finally {
    timer.cancel();
    // the wait closes once the check is over or stopped (its own button only completes it)
    wait?.pop();
  }
}

/// The wait while the pictures are looked at, with "Stop".
class ImageCheckWait extends StatelessWidget {
  const ImageCheckWait({super.key, required this.onStop});

  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      child: PaperDialog(
        key: const ValueKey('imageCheckWait'),
        title: l10n.imageCheckWait,
        body: const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Center(child: CircularProgressIndicator()),
        ),
        actions: [
          ActionSpec(
              key: const ValueKey('imageCheckStop'),
              label: l10n.imageCheckStop,
              rank: ActionRank.secondary,
              onPressed: onStop),
        ],
      ),
    );
  }
}

/// The warning for a child: no picture, no reason; "A grown-up takes a look" pops true,
/// "Don't share" false.
class ImageCheckWarning extends StatelessWidget {
  const ImageCheckWarning({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PaperDialog(
      key: const ValueKey('imageCheckWarning'),
      title: l10n.imageCheckWarningTitle,
      body: Text(l10n.imageCheckWarningText,
          style: Theme.of(context).textTheme.bodyLarge),
      actions: [
        ActionSpec(
            key: const ValueKey('imageCheckGrownUpLooks'),
            label: l10n.imageCheckGrownUpLooks,
            rank: ActionRank.secondary,
            onPressed: () => Navigator.of(context).pop(true)),
        ActionSpec(
            key: const ValueKey('imageCheckDontShare'),
            label: l10n.imageCheckDontShare,
            onPressed: () => Navigator.of(context).pop(false)),
      ],
    );
  }
}

/// An upload whose pictures could not be checked: it can't go online.
class ImageCheckNotCheckedNote extends StatelessWidget {
  const ImageCheckNotCheckedNote({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PaperDialog(
      key: const ValueKey('imageCheckNotCheckedNote'),
      title: l10n.imageCheckNotCheckedTitle,
      body: Text('${l10n.imageCheckNotChecked} ${l10n.imageCheckUploadBlocked}',
          style: Theme.of(context).textTheme.bodyLarge),
      actions: [
        ActionSpec(
            key: const ValueKey('imageCheckClose'),
            label: l10n.imageCheckClose,
            onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// The grown-ups' page (behind the parent gate, in the parent area's look): the flagged
/// [pictures], what the check thinks, that it can be wrong and that nothing leaves the device.
/// For an export "Share anyway" pops true and "Don't share" false; for an upload only "Close".
class FlaggedPicturesPage extends StatelessWidget {
  const FlaggedPicturesPage(
      {super.key, required this.pictures, required this.way});

  final List<PictureToCheck> pictures;
  final ShareWay way;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final actions = switch (way) {
      ShareWay.export => [
          ActionSpec(
              key: const ValueKey('imageCheckShareAnyway'),
              label: l10n.imageCheckShareAnyway,
              rank: ActionRank.secondary,
              onPressed: () => Navigator.of(context).pop(true)),
          ActionSpec(
              key: const ValueKey('imageCheckPageDontShare'),
              label: l10n.imageCheckDontShare,
              onPressed: () => Navigator.of(context).pop(false)),
        ],
      ShareWay.upload => [
          ActionSpec(
              key: const ValueKey('imageCheckClose'),
              label: l10n.imageCheckClose,
              onPressed: () => Navigator.of(context).pop(false)),
        ],
    };
    return Scaffold(
      key: const ValueKey('imageCheckPage'),
      appBar: AppBar(title: Text(l10n.imageCheckPageTitle)),
      // the choice stays in reach, however many pictures there are
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Align(
            alignment: Alignment.centerRight,
            heightFactor: 1,
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: ActionsRowOrColumn(actions: actions)),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  sliver: SliverList.list(children: [
                    Text(l10n.imageCheckPageText, style: text.bodyLarge),
                    if (way == ShareWay.upload) ...[
                      const SizedBox(height: 12),
                      Text(l10n.imageCheckUploadBlocked,
                          key: const ValueKey('imageCheckUploadBlocked'),
                          style: text.titleMedium),
                    ],
                  ]),
                ),
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 240,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12),
                    itemCount: pictures.length,
                    itemBuilder: (context, i) => DecoratedBox(
                      key: ValueKey('imageCheckPicture-${pictures[i].id}'),
                      decoration: BoxDecoration(
                          border: Border.all(
                              color: Theme.of(context).colorScheme.outline),
                          color: Colors.white),
                      child: Image.memory(pictures[i].bytes,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.broken_image_outlined)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
