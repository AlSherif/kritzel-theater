// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import '../../ai_scan/ai_scan.dart';
import '../../review/review.dart';

/// "Let the AI analyze" from an image's menu (plan ai-scan, Decision 7): first the send notice
/// with the cost (for an image analysed before: when, and that analysing again replaces the AI's
/// values but keeps the family's), then the parent's consent, then the request with its
/// progress, result or failure in a dialog. Cancel sends nothing. The result offers to check the
/// AI's results ([checkAiResults], plan ai-results-review) and, when the AI found figures that
/// aren't cut out yet, to cut them out ([cutAiFound], plan ai-cut-assist).
Future<void> analyzeDrawingWithAi(BuildContext context,
    {required Drawing drawing,
    required DrawingAnalyzer analyzer,
    required DrawingLibrary library,
    MakeStageSetDrafts? onMakeStageSet}) async {
  final run = AiScanRun(
      drawings: [drawing],
      analyzer: analyzer,
      library: library,
      language: aiTextLanguageOf(context));
  try {
    final confirmed = await showPaperDialog<bool>(context,
        builder: (context) => _AnalyzeQuestion(drawing: drawing, run: run));
    if (confirmed != true || !context.mounted) return;
    if (!await ensureAiSend(context,
            slot: AiModelSlot.vision,
            maxCostUsd: () async => (await run.estimate())?.maxUsd) ||
        !context.mounted) {
      return;
    }
    final next = await showPaperDialog<_AfterAnalysis>(context,
        barrierDismissible: false,
        builder: (context) =>
            _AnalyzeProgress(run: run, drawing: drawing, library: library));
    if (!context.mounted) return;
    switch (next) {
      case _AfterAnalysis.cut:
        await cutAiFound(context, drawing);
      case _AfterAnalysis.check:
        await checkAiResults(context, [drawing],
            onMakeStageSet: onMakeStageSet);
      case null:
        break;
    }
  } finally {
    run.dispose();
  }
}

/// What the family chose after an analysis.
enum _AfterAnalysis { cut, check }

class _AnalyzeQuestion extends StatelessWidget {
  const _AnalyzeQuestion({required this.drawing, required this.run});

  final Drawing drawing;
  final AiScanRun run;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).toLanguageTag();
    final analysedAt = drawing.analysedAt;
    return PaperDialog(
      key: const ValueKey('aiAnalyzeQuestion'),
      title: analysedAt == null
          ? l10n.drawingAnalyze
          : l10n.drawingAnalyzeAgainTitle,
      body: Builder(
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (analysedAt != null) ...[
              Text(
                  l10n.drawingAnalyzedOn(
                      DateFormat.yMMMd(language).format(analysedAt.toLocal())),
                  key: const ValueKey('aiAnalyzedOn')),
              const SizedBox(height: 12),
            ],
            AiSendNotice.estimated(
              pictures: 1,
              estimate: () async => switch (await run.estimate()) {
                final cost? =>
                  CostEstimate(minUsd: cost.minUsd, maxUsd: cost.maxUsd),
                null => null,
              },
            ),
          ],
        ),
      ),
      actions: [
        ActionSpec(
          key: const ValueKey('aiAnalyzeCancel'),
          label: l10n.cancel,
          rank: ActionRank.secondary,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        ActionSpec(
          key: const ValueKey('aiAnalyzeConfirm'),
          label: analysedAt == null
              ? l10n.drawingAnalyze
              : l10n.drawingAnalyzeAgain,
          icon: KIcons.ai,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}

/// Runs [run] (one picture) and shows its progress, then its result or failure; closes once
/// it isn't running.
class _AnalyzeProgress extends ConsumerStatefulWidget {
  const _AnalyzeProgress(
      {required this.run, required this.drawing, required this.library});

  final AiScanRun run;
  final Drawing drawing;
  final DrawingLibrary library;

  @override
  ConsumerState<_AnalyzeProgress> createState() => _AnalyzeProgressState();
}

class _AnalyzeProgressState extends ConsumerState<_AnalyzeProgress> {
  /// The number of findings to cut for [_toCutOf] (another result after "Try again").
  Future<int>? _toCut;
  StoredAnalysis? _toCutOf;

  @override
  void initState() {
    super.initState();
    widget.run.start();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Cutting more waits while a one-tap run works on the picture, as on its page.
    final inOneTap = ref.watch(picturesInOneTapProvider
        .select((busy) => busy.contains(widget.drawing.id)));
    return ListenableBuilder(
      listenable: widget.run,
      builder: (context, _) {
        final running = widget.run.running;
        final result = running ? null : widget.run.items.single.result;
        if (result != null && !identical(result, _toCutOf)) {
          _toCutOf = result;
          _toCut = aiFoundToCut(widget.library, widget.drawing, record: result);
        }
        return PopScope(
          canPop: !running,
          // How many findings are still to cut decides whether "Cut out" is offered.
          child: FutureBuilder<int>(
            future: result == null ? null : _toCut,
            builder: (context, toCut) {
              final canCut = result != null && (toCut.data ?? 0) > 0;
              return PaperDialog(
                key: const ValueKey('aiAnalyzeProgress'),
                title: l10n.drawingAnalyze,
                body: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AiScanProgress(run: widget.run),
                    if (canCut && inOneTap) ...[
                      const SizedBox(height: 12),
                      Text(l10n.pictureInOneTap,
                          key: const ValueKey('aiAnalyzeInOneTap')),
                    ],
                  ],
                ),
                actions: [
                  if (canCut)
                    ActionSpec(
                      key: const ValueKey('aiAnalyzeCutFound'),
                      label: l10n.drawingCutAiFound(toCut.data!),
                      icon: KIcons.refine,
                      rank: ActionRank.secondary,
                      onPressed: inOneTap
                          ? null
                          : () => Navigator.of(context).pop(_AfterAnalysis.cut),
                    ),
                  ActionSpec(
                    key: const ValueKey('aiAnalyzeClose'),
                    label: l10n.scanDone,
                    rank: ActionRank.secondary,
                    onPressed:
                        running ? null : () => Navigator.of(context).pop(),
                  ),
                  if (result != null)
                    ActionSpec(
                      key: const ValueKey('aiAnalyzeCheck'),
                      label: l10n.aiAnalyzeCheckResults,
                      icon: KIcons.checked,
                      onPressed: () =>
                          Navigator.of(context).pop(_AfterAnalysis.check),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// "Cut out the figures the AI found" (plan ai-cut-assist): a "Cut more" round on [drawing]
/// that proposes only the figures for the AI's open findings.
Future<void> cutAiFound(BuildContext context, Drawing drawing) =>
    Navigator.of(context).push(themedRoute<void>((_) => FigureReviewScreen(
        drawings: [drawing], mode: ReviewMode.more, aiFoundOnly: true)));
