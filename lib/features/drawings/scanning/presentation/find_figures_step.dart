// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../ai_scan/ai_scan.dart';
import '../../library/library.dart';
import '../../review/review.dart';
import 'scanning_providers.dart';

/// "Find figures" as one flow (plan one-tap-story, Decision 8; the owner, 2026-12-20: "i still
/// have separate steps"): with a connected AI account and the switch "with the AI" on (the
/// family's last choice, on by default), one tap sends the send notice's pictures to the AI scan
/// (consent and cost gate first, one request per picture with its progress, "Stop" ending after
/// the running one), then opens the review, which cuts with the AI's boxes and the on-device
/// model ([onReview] with `analysed: true`). Without an account, or with the switch off, the tap
/// opens the review at once. A picture whose scan failed keeps its "try again"; the next tap
/// opens the review, which cuts it on the device alone.
///
/// Used at the end of a scan ([ScanScreen]) and by "Find the figures" for one picture
/// ([findFiguresIn]). [preview] shows the pictures before the AI runs; [leading] are the
/// caller's buttons before "Find figures"; [onBusyChanged] says when the AI runs.
class FindFiguresStep extends ConsumerStatefulWidget {
  const FindFiguresStep({
    super.key,
    required this.drawings,
    required this.onReview,
    this.preview,
    this.leading = const [],
    this.onBusyChanged,
  });

  final List<Drawing> drawings;
  final void Function({required bool analysed}) onReview;
  final Widget? preview;
  final List<Widget> leading;
  final ValueChanged<bool>? onBusyChanged;

  @override
  ConsumerState<FindFiguresStep> createState() => _FindFiguresStepState();
}

class _FindFiguresStepState extends ConsumerState<FindFiguresStep> {
  /// The AI scan of the pictures, once the family asked for it (or its cost).
  AiScanRun? _run;
  bool? _withAi;

  /// Whether the family set the AI switch on this screen (it then counts even while the AI still
  /// needs setting up).
  var _chosenHere = false;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    ref.read(findFiguresPreferencesProvider).withAi().then((on) {
      if (mounted) setState(() => _withAi ??= on);
    });
  }

  @override
  void didUpdateWidget(FindFiguresStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    // More photos scanned later join the run.
    _run?.include(widget.drawings);
  }

  @override
  void dispose() {
    // Stops after the running request (its answer is still stored).
    _run
      ?..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final running = _run?.running ?? false;
    if (running != _busy) {
      _busy = running;
      widget.onBusyChanged?.call(running);
    }
    setState(() {});
  }

  AiScanRun _runOf(BuildContext context) {
    final run = _run ??= AiScanRun(
      drawings: widget.drawings,
      analyzer: ref.read(drawingAnalyzerProvider),
      library: ref.read(drawingLibraryProvider),
      language: aiTextLanguageOf(context),
    )..addListener(_changed);
    return run..include(widget.drawings);
  }

  Future<void> _setWithAi(bool on) async {
    setState(() {
      _withAi = on;
      _chosenHere = true;
    });
    await ref.read(findFiguresPreferencesProvider).setWithAi(on);
  }

  Future<void> _find({required bool useAi}) async {
    // The AI first for the pictures it hasn't seen (failed ones keep their "try again" row and
    // go along with the new ones).
    if (useAi) {
      final started = _runOf(context);
      if (!await ensureAiSend(context,
              slot: AiModelSlot.vision,
              maxCostUsd: () async => (await started.estimate())?.maxUsd) ||
          !mounted) {
        return;
      }
      await started.start();
      if (!mounted || !started.allDone) return;
    }
    widget.onReview(analysed: _run?.started ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final connected = ref.watch(aiAccountConnectedProvider).value ?? false;
    // Kritzel AI not set up yet: the AI starts off here until the family turns it on, so a scan
    // never opens the set-up (parent gate, consent, invite code) unasked.
    final needsSetUp = ref.watch(aiNeedsSetUpProvider).value ?? false;
    final withAi = needsSetUp && !_chosenHere ? false : (_withAi ?? true);
    final run = _run?..include(widget.drawings);
    final remaining = run == null ? widget.drawings.length : run.remaining;
    final analysing = run?.running ?? false;
    // Pictures the AI hasn't been asked about (all of them before the run, then the photos
    // scanned later).
    final unsent = run == null ? widget.drawings.length : run.waiting;
    final useAi = connected && withAi && unsent > 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (run != null && run.started)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: AiScanProgress(run: run),
          )
        else if (widget.preview case final preview?)
          preview,
        if (connected && unsent > 0) ...[
          const SizedBox(height: 24),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  key: const ValueKey('findFiguresWithAi'),
                  value: withAi,
                  onChanged: _withAi == null ? null : _setWithAi,
                  secondary: const Icon(Icons.auto_awesome),
                  title: Text(l10n.findFiguresWithAi),
                  subtitle: Text(l10n.findFiguresWithAiHint),
                ),
                if (useAi) ...[
                  const SizedBox(height: 8),
                  AiSendNotice.estimated(
                    key: const ValueKey('scanAnalyzeNotice'),
                    pictures: remaining,
                    estimateKey: remaining,
                    estimate: () async =>
                        switch (await _runOf(context).estimate()) {
                      final cost? =>
                        CostEstimate(minUsd: cost.minUsd, maxUsd: cost.maxUsd),
                      null => null,
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 32),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          alignment: WrapAlignment.center,
          children: [
            ...widget.leading,
            if (analysing)
              OutlinedButton.icon(
                key: const ValueKey('scanAnalyzeStop'),
                onPressed: () => _run?.stop(),
                icon: const Icon(Icons.stop),
                label: Text(l10n.aiScanStop),
                style: findFiguresButtonStyle,
              )
            else
              FilledButton.icon(
                key: const ValueKey('scanReviewFigures'),
                onPressed: () => _find(useAi: useAi),
                icon: Icon(useAi ? Icons.auto_awesome : Icons.auto_fix_high),
                label: Text(l10n.scanReviewFigures),
                style: findFiguresButtonStyle,
              ),
          ],
        ),
      ],
    );
  }
}

/// The scan's end buttons' style (at least 56 dp high).
final findFiguresButtonStyle = ButtonStyle(
  minimumSize: WidgetStateProperty.all(const Size(120, 56)),
  padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 20)),
);

/// "Find the figures" in one picture without cut-outs (plan one-tap-story; "stage set from an
/// image"): the picture and [FindFiguresStep], then the review of [drawing]; completes when the
/// review is closed (the caller reads the picture's figures again).
Future<void> findFiguresIn(BuildContext context, DrawingId drawing) async {
  final library = ProviderScope.containerOf(context, listen: false)
      .read(drawingLibraryProvider);
  final Drawing? found;
  try {
    found = await library.drawing(drawing);
  } on Object {
    return;
  }
  if (found == null || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _FindFiguresScreen(drawing: found!)));
}

class _FindFiguresScreen extends StatelessWidget {
  const _FindFiguresScreen({required this.drawing});

  final Drawing drawing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
          title: Text(l10n.findFiguresTitle),
          actions: [ScreenHint(id: 'scan.done', text: l10n.hintScanDone)]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: FindFiguresStep(
              key: const ValueKey('findFiguresStep'),
              drawings: [drawing],
              preview: SizedBox.square(
                  dimension: 200, child: DrawingThumbnail(drawing: drawing)),
              onReview: ({required analysed}) async {
                final navigator = Navigator.of(context);
                await navigator.push(MaterialPageRoute<void>(
                    builder: (_) => FigureReviewScreen(drawings: [drawing])));
                if (navigator.mounted) navigator.pop();
              },
            ),
          ),
        ),
      ),
    );
  }
}
