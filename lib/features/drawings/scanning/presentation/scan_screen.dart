// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../ai_scan/ai_scan.dart';
import 'corner_editor.dart';
import '../../library/library.dart';
import 'scanning_providers.dart';
import '../../review/review.dart';
import 'scan_session.dart';

/// The scan flow: take a photo or pick several, then one crop step per photo (drag the corners,
/// turn, skip or save), and at the end the drawings saved in this session. The session's rules
/// (photo queue, discarding every photo once its step is done or the screen closes early) live
/// in [ScanSession]; this screen renders its state and forwards taps. In a crop step after the
/// first, the app bar's back and the system back go to the previous photo's crop step (plan
/// ai-review-fixes), also while the next photo is read (once it is read); otherwise they leave,
/// after asking when drawings saved in this session have no figures cut yet (plan
/// exploration-fixes, U20). While the first photo is read or a drawing is stored, back waits.
///
/// At the end the family may "Let the AI analyze and name the figures" (plan ai-scan): with the
/// send notice for the pictures and their estimated cost, after the parent's consent, one
/// request per picture in the foreground ([AiScanRun]), each with its progress, result or
/// failure and "try again"; "Stop" ends after the running request, leaving the screen too.
/// "Find figures" then shows the AI's names and roles in the review; without the AI the flow
/// stays as it was.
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

  /// The AI scan of this session's drawings, once the family asked for it (or its cost).
  AiScanRun? _run;

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    // Discards every photo not yet done.
    _session
      ..removeListener(_changed)
      ..dispose();
    // Stops after the running request (its answer is still stored).
    _run
      ?..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  /// The run for the drawings saved so far (more photos scanned later join it).
  AiScanRun _runOf(BuildContext context) {
    final run = _run ??= AiScanRun(
      drawings: _session.saved,
      analyzer: ref.read(drawingAnalyzerProvider),
      library: ref.read(drawingLibraryProvider),
      language: aiTextLanguageOf(context),
    )..addListener(_changed);
    return run..include(_session.saved);
  }

  Future<void> _analyze() async {
    final run = _runOf(context);
    if (!await ensureAiSend(context,
        slot: AiModelSlot.vision,
        maxCostUsd: () async => (await run.estimate())?.maxUsd)) {
      return;
    }
    await run.start();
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final phase = _session.phase;
    final title = phase == ScanPhase.adjust && _session.count > 1
        ? l10n.scanStep(_session.index + 1, _session.count)
        : l10n.scanDrawing;
    return PopScope<Object?>(
      canPop: !_session.busy && !_session.canGoBack && _session.saved.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: _scaffold(l10n, phase, title),
    );
  }

  Widget _scaffold(AppLocalizations l10n, ScanPhase phase, String title) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: switch (phase) {
          ScanPhase.pick => _choose(l10n),
          ScanPhase.finding => _workingView(l10n.scanFinding),
          ScanPhase.saving => _workingView(l10n.scanSaving),
          ScanPhase.adjust => _adjust(l10n),
          ScanPhase.done => _summary(l10n),
        },
      ),
    );
  }

  Widget _choose(AppLocalizations l10n) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.scanIntro,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 32),
              _BigButton(
                key: const ValueKey('scanTakePhoto'),
                icon: Icons.photo_camera,
                label: l10n.scanTakePhoto,
                onPressed: _session.takePhoto,
              ),
              const SizedBox(height: 16),
              _BigButton(
                key: const ValueKey('scanPickPhotos'),
                icon: Icons.photo_library,
                label: l10n.scanPickPhotos,
                onPressed: _session.pickPhotos,
                tonal: true,
              ),
            ],
          ),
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
    final editor = Padding(
      padding: const EdgeInsets.all(cornerHandleSize / 2),
      child: CornerEditor(
        key: ValueKey('cornerEditor${_session.index}'),
        preview: detection.preview,
        photoWidth: detection.width,
        photoHeight: detection.height,
        corners: _session.corners!,
        onChanged: _session.moveCorners,
      ),
    );
    final buttons = <Widget>[
      OutlinedButton.icon(
        key: const ValueKey('scanReset'),
        onPressed: _session.resetCorners,
        icon: const Icon(Icons.restart_alt),
        label: Text(l10n.scanReset),
        style: _buttonStyle,
      ),
      OutlinedButton.icon(
        key: const ValueKey('scanRotate'),
        onPressed: _session.rotate,
        icon: const Icon(Icons.rotate_90_degrees_cw),
        label: Text(l10n.scanRotate),
        style: _buttonStyle,
      ),
      OutlinedButton.icon(
        key: const ValueKey('scanSkip'),
        onPressed: _session.skip,
        icon: const Icon(Icons.skip_next),
        label: Text(l10n.scanSkip),
        style: _buttonStyle,
      ),
      FilledButton.icon(
        key: const ValueKey('scanSave'),
        onPressed: _session.save,
        icon: const Icon(Icons.check),
        label: Text(l10n.scanSave),
        style: _buttonStyle,
      ),
    ];
    final hint = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(
        _session.unreadable
            ? '${l10n.scanUnreadable} ${l10n.scanAdjustHint}'
            : l10n.scanAdjustHint,
        textAlign: TextAlign.center,
      ),
    );
    return LayoutBuilder(builder: (context, constraints) {
      final landscape = constraints.maxWidth > constraints.maxHeight * 1.2;
      if (landscape) {
        return Row(
          children: [
            Expanded(
              child: Column(children: [hint, Expanded(child: editor)]),
            ),
            SizedBox(
              width: 220,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final button in buttons.reversed) ...[
                      button,
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      }
      return Column(
        children: [
          hint,
          Expanded(child: editor),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: buttons,
            ),
          ),
        ],
      );
    });
  }

  /// The AI step: the send notice and "Let the AI analyze and name the figures", or "Stop"
  /// while it runs.
  Widget _aiStep(AppLocalizations l10n, int remaining, bool analysing) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AiSendNotice.estimated(
          key: const ValueKey('scanAnalyzeNotice'),
          pictures: remaining,
          estimateKey: remaining,
          estimate: () async => switch (await _runOf(context).estimate()) {
            final cost? =>
              CostEstimate(minUsd: cost.minUsd, maxUsd: cost.maxUsd),
            null => null,
          },
        ),
        const SizedBox(height: 12),
        if (analysing)
          OutlinedButton.icon(
            key: const ValueKey('scanAnalyzeStop'),
            onPressed: () => _run?.stop(),
            icon: const Icon(Icons.stop),
            label: Text(l10n.aiScanStop),
            style: _buttonStyle,
          )
        else
          FilledButton.tonalIcon(
            key: const ValueKey('scanAnalyze'),
            onPressed: _analyze,
            icon: const Icon(Icons.auto_awesome),
            label: Text(l10n.scanAnalyze, textAlign: TextAlign.center),
            style: _buttonStyle,
          ),
      ],
    );
  }

  Widget _summary(AppLocalizations l10n) {
    final saved = _session.saved;
    final run = _run?..include(saved);
    final remaining = run == null ? saved.length : run.remaining;
    final analysing = run?.running ?? false;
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
            if (run != null && run.started)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: AiScanProgress(run: run),
              )
            else
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  for (final drawing in saved)
                    SizedBox.square(
                        dimension: 120,
                        child: DrawingThumbnail(drawing: drawing)),
                ],
              ),
            if (saved.isNotEmpty && remaining > 0) ...[
              const SizedBox(height: 24),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: _aiStep(l10n, remaining, analysing),
              ),
            ],
            const SizedBox(height: 32),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('scanMore'),
                  onPressed: analysing ? null : _session.more,
                  icon: const Icon(Icons.add_a_photo),
                  label: Text(l10n.scanMore),
                  style: _buttonStyle,
                ),
                if (saved.isEmpty)
                  FilledButton.icon(
                    key: const ValueKey('scanDone'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.check),
                    label: Text(l10n.scanDone),
                    style: _buttonStyle,
                  )
                else ...[
                  OutlinedButton.icon(
                    key: const ValueKey('scanDone'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.check),
                    label: Text(l10n.scanDone),
                    style: _buttonStyle,
                  ),
                  // The scan session goes on into the figure review, one drawing after another.
                  FilledButton.icon(
                    key: const ValueKey('scanReviewFigures'),
                    // While the AI runs, its answers aren't there for the review yet.
                    onPressed: analysing
                        ? null
                        : () => Navigator.of(context)
                            .pushReplacement(MaterialPageRoute<void>(
                                builder: (_) => FigureReviewScreen(
                                    drawings: saved,
                                    // Analysed pictures go on to the AI's results.
                                    checkAiResults: run?.started ?? false,
                                    onMakeStageSet: widget.onMakeStageSet))),
                    icon: const Icon(Icons.auto_fix_high),
                    label: Text(l10n.scanReviewFigures),
                    style: _buttonStyle,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

final _buttonStyle = ButtonStyle(
  minimumSize: WidgetStateProperty.all(const Size(120, 56)),
  padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 20)),
);

class _BigButton extends StatelessWidget {
  const _BigButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tonal = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool tonal;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      minimumSize: const Size(280, 72),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      textStyle: Theme.of(context).textTheme.titleLarge,
    );
    final iconWidget = Icon(icon, size: 36);
    return tonal
        ? FilledButton.tonalIcon(
            onPressed: onPressed,
            icon: iconWidget,
            label: Text(label),
            style: style)
        : FilledButton.icon(
            onPressed: onPressed,
            icon: iconWidget,
            label: Text(label),
            style: style);
  }
}
