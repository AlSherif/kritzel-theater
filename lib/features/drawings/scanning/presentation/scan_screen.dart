// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import 'corner_editor.dart';
import 'find_figures_step.dart';
import 'paper_crop_screen.dart';
import '../../library/library.dart';
import 'scanning_providers.dart';
import '../../review/review.dart';
import 'scan_session.dart';
import 'what_next_screen.dart';

/// The scan flow: take a photo or pick several, then one crop step per photo (drag the corners,
/// turn, skip or save), and at the end the drawings saved in this session. The session's rules
/// (photo queue, discarding every photo once its step is done or the screen closes early) live
/// in [ScanSession]; this screen renders its state and forwards taps. In a crop step after the
/// first, the heading's back and the system back go to the previous photo's crop step (plan
/// ai-review-fixes), also while the next photo is read (once it is read); otherwise they leave,
/// after asking when drawings saved in this session have no figures cut yet (plan
/// exploration-fixes, U20). While the first photo is read or a drawing is stored, back waits.
///
/// At the end, "Find figures" (plan one-tap-story, [FindFiguresStep]): with a connected AI
/// account and "with the AI" on, the AI scan first (the send notice for the pictures and their
/// estimated cost, the parent's consent and the cost gate, one request per picture in the
/// foreground with its progress, result or failure and "try again"; "Stop" ends after the running
/// request), then the review with the AI's names, roles and boxes; otherwise the review at once.
///
/// With [onMakeStageSet], the AI's results after the review end with "Make a stage set from
/// these" (plan stage-set-drafts).
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key, this.onMakeStageSet});

  /// Makes stage set drafts from the analysed pictures (wired by the app).
  final MakeStageSetDrafts? onMakeStageSet;

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  late final ScanSession _session = ScanSession(
    source: ref.read(photoSourceProvider),
    scanner: ref.read(paperScannerProvider),
    library: ref.read(drawingLibraryProvider),
  )..addListener(_changed);

  /// The AI scan runs ("More photos" waits for it).
  var _analysing = false;

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    // Discards every photo not yet done.
    _session
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  bool _asking = false;

  /// Back that doesn't simply leave: to the previous photo (also once the photo being read is
  /// there), nothing while busy, or leave after "Stop here?" with drawings saved.
  Future<void> _back() async {
    if (_session.busy || _session.canGoBack) {
      await _session.back();
      return;
    }
    if (_asking) return;
    _asking = true;
    final stop = await askToLeaveUnreviewed(context,
        saved: _session.saved.length, unsavedPhotos: _session.unsavedPhotos);
    _asking = false;
    if (stop && mounted) Navigator.of(context).pop();
  }

  /// What the screen shows for [phase]: one entry per step of the scan, each with its own
  /// title (usability U7: never the flow's name while a step is worked on), its instruction
  /// as the paper note under the heading, its spoken hint and its body. The list of steps is
  /// open: a step that comes later ("Cover the name" before an AI scan, the suggestion to
  /// turn a sideways photo) is one more [ScanPhase] of the session and one more entry here.
  _ScanStep _stepOf(AppLocalizations l10n, ScanPhase phase) => switch (phase) {
        ScanPhase.pick => _ScanStep(
            title: l10n.scanDrawing,
            note: l10n.scanIntro,
            hint: ('scan.pick', l10n.hintScanPick),
            body: _choose(l10n)),
        ScanPhase.finding => _ScanStep(
            title: l10n.scanFindingTitle, body: _workingView(l10n.scanFinding)),
        ScanPhase.saving => _ScanStep(
            title: l10n.scanSavingTitle, body: _workingView(l10n.scanSaving)),
        ScanPhase.adjust => _ScanStep(
            title: _session.count > 1
                ? l10n.scanStep(_session.index + 1, _session.count)
                : l10n.scanAdjustTitle,
            note: _session.unreadable
                ? '${l10n.scanUnreadable} ${l10n.scanAdjustHint}'
                : l10n.scanAdjustHint,
            hint: ('scan.adjust', l10n.hintScanAdjust),
            body: _adjust(l10n)),
        ScanPhase.done => _ScanStep(
            title: l10n.scanDoneTitle,
            hint: ('scan.done', l10n.hintScanDone),
            body: _summary(l10n)),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final step = _stepOf(l10n, _session.phase);
    return PopScope<Object?>(
      canPop: !_session.busy && !_session.canGoBack && _session.saved.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: PaperScreen(
        title: step.title,
        screenId: 'scan',
        pictures: true,
        note: step.note,
        // Each step has its own hint (plan screen-hints); none while working.
        actions: [
          if (step.hint case (final id, final text))
            ScreenHint(id: id, text: text),
        ],
        body: step.body,
      ),
    );
  }

  Widget _choose(AppLocalizations l10n) {
    final k = componentScaleOf(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            KritzelButton(
              key: const ValueKey('scanTakePhoto'),
              icon: KIcons.scanCamera,
              label: l10n.scanTakePhoto,
              onPressed: _session.takePhoto,
            ),
            SizedBox(height: 16 * k),
            KritzelButton(
              key: const ValueKey('scanPickPhotos'),
              icon: KIcons.pictures,
              label: l10n.scanPickPhotos,
              onPressed: _session.pickPhotos,
              rank: ActionRank.secondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _workingView(String text) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(text),
        ],
      ),
    );
  }

  Widget _adjust(AppLocalizations l10n) {
    final detection = _session.detection!;
    final editor = CornerEditor(
      key: ValueKey('cornerEditor${_session.index}'),
      preview: detection.preview,
      photoWidth: detection.width,
      photoHeight: detection.height,
      corners: _session.corners!,
      onChanged: _session.moveCorners,
    );
    return CropStepLayout(
      editor: editor,
      buttons: cropStepButtons(l10n,
          onReset: _session.resetCorners,
          onTurn: _session.rotate,
          onSkip: _session.skip,
          onSave: _session.save),
    );
  }

  Widget _summary(AppLocalizations l10n) {
    final saved = _session.saved;
    final k = componentScaleOf(context);
    final more = KritzelButton(
      key: const ValueKey('scanMore'),
      onPressed: _analysing ? null : _session.more,
      icon: KIcons.scanMore,
      label: l10n.scanMore,
      rank: ActionRank.secondary,
    );
    final thumbnails = Wrap(
      spacing: 12 * k,
      runSpacing: 12 * k,
      alignment: WrapAlignment.center,
      children: [
        for (final drawing in saved)
          SizedBox.square(
              dimension: 120 * k,
              child: DrawingMat(
                  padding: const EdgeInsets.all(6),
                  child: DrawingThumbnail(drawing: drawing))),
      ],
    );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.scanSaved(saved.length),
                key: const ValueKey('scanSummary'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall),
            if (_session.unreadable) ...[
              const SizedBox(height: 8),
              Text(l10n.scanUnreadable, textAlign: TextAlign.center),
            ],
            const SizedBox(height: 24),
            if (saved.isEmpty) ...[
              thumbnails,
              const SizedBox(height: 32),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  more,
                  KritzelButton(
                    key: const ValueKey('scanDone'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: KIcons.done,
                    label: l10n.scanDone,
                  ),
                ],
              ),
            ] else
              // "Find figures" (plan one-tap-story): with the AI first when an account is
              // connected, then the figure review, one drawing after another.
              FindFiguresStep(
                drawings: saved,
                preview: thumbnails,
                onBusyChanged: (busy) => setState(() => _analysing = busy),
                leading: [
                  more,
                  KritzelButton(
                    key: const ValueKey('scanDone'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: KIcons.done,
                    label: l10n.scanDone,
                    rank: ActionRank.secondary,
                  ),
                ],
                onReview: ({required analysed}) => Navigator.of(context)
                    .pushReplacement(themedRoute<void>((_) =>
                        FigureReviewScreen(
                            drawings: saved,
                            // Analysed pictures go on to the AI's results.
                            checkAiResults: analysed,
                            onMakeStageSet: widget.onMakeStageSet,
                            // The scan ends on what it made.
                            then: (_) => ScanWhatNextScreen(
                                drawings: [for (final d in saved) d.id],
                                onMakeStageSet: widget.onMakeStageSet)))),
              ),
          ],
        ),
      ),
    );
  }
}

/// One step of the scan as the screen shows it ([_ScanScreenState._stepOf]).
class _ScanStep {
  const _ScanStep(
      {required this.title, required this.body, this.note, this.hint});

  final String title;

  /// The step's instruction, on the paper note under the heading.
  final String? note;

  /// The step's spoken hint: its id and its text.
  final (String, String)? hint;
  final Widget body;
}
