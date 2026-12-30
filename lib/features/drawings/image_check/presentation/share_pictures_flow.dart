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

/// The body of the flow's dialogs: a drawn [icon] beside the [text], so a child who does not
/// read yet sees what it is about (a grown-up, "not online").
class _IconAndText extends StatelessWidget {
  const _IconAndText({required this.icon, required this.text});

  final IconId icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final k = componentScaleOf(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 2 * k),
          child: DrawnIcon(icon, size: 44 * k),
        ),
        SizedBox(width: 12 * k),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    );
  }
}

/// The wait while the pictures are looked at, with "Stop". With reduced motion the drawn
/// waiting mark stands still in the spinner's place (as in the design system's `StepRow`).
class ImageCheckWait extends StatelessWidget {
  const ImageCheckWait({super.key, required this.onStop});

  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final k = componentScaleOf(context);
    return PopScope(
      canPop: false,
      child: PaperDialog(
        key: const ValueKey('imageCheckWait'),
        title: l10n.imageCheckWait,
        body: Padding(
          padding: EdgeInsets.symmetric(vertical: 8 * k),
          child: Center(
            child: SizedBox.square(
              dimension: 44 * k,
              child: MediaQuery.disableAnimationsOf(context)
                  ? DrawnIcon(KIcons.waiting, size: 44 * k)
                  : Padding(
                      padding: EdgeInsets.all(4 * k),
                      child: const CircularProgressIndicator(strokeWidth: 3)),
            ),
          ),
        ),
        actions: [
          ActionSpec(
              key: const ValueKey('imageCheckStop'),
              label: l10n.imageCheckStop,
              icon: KIcons.stop,
              rank: ActionRank.secondary,
              onPressed: onStop),
        ],
      ),
    );
  }
}

/// The warning for a child: no picture, no reason, the drawn grown-up beside a calm line that
/// asks for one. "A grown-up is here" pops true, "Don't share" false. The safe choice is the
/// primary action and comes last (design system section 9, `PaperDialog`).
class ImageCheckWarning extends StatelessWidget {
  const ImageCheckWarning({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PaperDialog(
      key: const ValueKey('imageCheckWarning'),
      title: l10n.imageCheckWarningTitle,
      body:
          _IconAndText(icon: KIcons.forGrown, text: l10n.imageCheckWarningText),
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
      body: _IconAndText(
          icon: KIcons.cloudOff,
          text: '${l10n.imageCheckNotChecked} ${l10n.imageCheckUploadBlocked}'),
      actions: [
        ActionSpec(
            key: const ValueKey('imageCheckClose'),
            label: l10n.imageCheckClose,
            onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// The grown-ups' page (behind the parent gate, in the parent area's look): what the check
/// thinks, that it can be wrong and that nothing leaves the device, as a note; then the flagged
/// [pictures], each on a white card so a transparent cut-out shows. The choice sits in the
/// bottom bar, in reach however many pictures there are, the safe one last. For an export
/// "Share anyway" pops true and "Don't share" false; for an upload only "Close".
class FlaggedPicturesPage extends StatelessWidget {
  const FlaggedPicturesPage(
      {super.key, required this.pictures, required this.way});

  final List<PictureToCheck> pictures;
  final ShareWay way;

  /// The widest the page's content gets (as the settings pages).
  static const _maxWidth = 960.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final k = componentScaleOf(context);
    final shapes = KritzelThemeScope.of(context).shapes;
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
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
            border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant))),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 10 * k, 16, 12 * k),
            child: Align(
              alignment: Alignment.center,
              heightFactor: 1,
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxWidth),
                  child: ActionsRowOrColumn(actions: actions)),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(16, 12 * k, 16, 0),
                  sliver: SliverList.list(children: [
                    shapes.surface(
                      SurfaceKind.note,
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DrawnIcon(KIcons.info, size: 28 * k),
                          SizedBox(width: 10 * k),
                          Expanded(
                            child: Text(l10n.imageCheckPageText,
                                style: text.bodyLarge),
                          ),
                        ],
                      ),
                    ),
                    if (way == ShareWay.upload) ...[
                      SizedBox(height: 12 * k),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DrawnIcon(KIcons.cloudOff, size: 28 * k),
                          SizedBox(width: 10 * k),
                          Expanded(
                            child: Text(l10n.imageCheckUploadBlocked,
                                key: const ValueKey('imageCheckUploadBlocked'),
                                style: text.titleMedium),
                          ),
                        ],
                      ),
                    ],
                  ]),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(16, 16 * k, 16, 16 * k),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 220 * k,
                        mainAxisSpacing: 12 * k,
                        crossAxisSpacing: 12 * k),
                    itemCount: pictures.length,
                    itemBuilder: (context, i) => DecoratedBox(
                      key: ValueKey('imageCheckPicture-${pictures[i].id}'),
                      // white, whatever the look: a transparent cut-out must show
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6 * k),
                          border: Border.all(color: theme.colorScheme.outline)),
                      child: Padding(
                        padding: EdgeInsets.all(8 * k),
                        child: Image.memory(pictures[i].bytes,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                            semanticLabel: l10n.imageCheckPictureLabel(
                                i + 1, pictures.length),
                            errorBuilder: (_, __, ___) => Center(
                                child: DrawnIcon(KIcons.error, size: 36 * k))),
                      ),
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
