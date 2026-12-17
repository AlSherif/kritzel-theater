// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:intl/intl.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/drawing.dart';
import '../domain/drawing_analyzer.dart';
import '../domain/drawing_library.dart';
import '../domain/stored_analysis.dart';
import 'ai_scan_run.dart';
import 'ai_scan_widgets.dart';
import 'library_widgets.dart' show MakeStageSetDrafts;
import 'review_controller.dart' show ReviewMode;
import 'review_screen.dart';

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
      language: analysisLanguageOf(context));
  try {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => _AnalyzeQuestion(drawing: drawing, run: run));
    if (confirmed != true || !context.mounted) return;
    if (!await ensureAiConsent(context) || !context.mounted) return;
    final next = await showDialog<_AfterAnalysis>(
        context: context,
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
    return AlertDialog(
      key: const ValueKey('aiAnalyzeQuestion'),
      title: Text(analysedAt == null
          ? l10n.drawingAnalyze
          : l10n.drawingAnalyzeAgainTitle),
      content: SingleChildScrollView(
        child: Column(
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
        TextButton(
          key: const ValueKey('aiAnalyzeCancel'),
          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton.icon(
          key: const ValueKey('aiAnalyzeConfirm'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.auto_awesome),
          label: Text(analysedAt == null
              ? l10n.drawingAnalyze
              : l10n.drawingAnalyzeAgain),
        ),
      ],
    );
  }
}

/// Runs [run] (one picture) and shows its progress, then its result or failure; closes once
/// it isn't running.
class _AnalyzeProgress extends StatefulWidget {
  const _AnalyzeProgress(
      {required this.run, required this.drawing, required this.library});

  final AiScanRun run;
  final Drawing drawing;
  final DrawingLibrary library;

  @override
  State<_AnalyzeProgress> createState() => _AnalyzeProgressState();
}

class _AnalyzeProgressState extends State<_AnalyzeProgress> {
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
          child: AlertDialog(
            key: const ValueKey('aiAnalyzeProgress'),
            title: Text(l10n.drawingAnalyze),
            content:
                SingleChildScrollView(child: AiScanProgress(run: widget.run)),
            actions: [
              if (result != null)
                FutureBuilder<int>(
                  future: _toCut,
                  builder: (context, toCut) => switch (toCut.data) {
                    final count? when count > 0 => TextButton.icon(
                        key: const ValueKey('aiAnalyzeCutFound'),
                        style: TextButton.styleFrom(
                            minimumSize: const Size(0, 48)),
                        onPressed: () =>
                            Navigator.of(context).pop(_AfterAnalysis.cut),
                        icon: const Icon(Icons.auto_fix_high),
                        label: Text(l10n.drawingCutAiFound(count)),
                      ),
                    _ => const SizedBox.shrink(),
                  },
                ),
              if (result != null)
                FilledButton.icon(
                  key: const ValueKey('aiAnalyzeCheck'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () =>
                      Navigator.of(context).pop(_AfterAnalysis.check),
                  icon: const Icon(Icons.fact_check),
                  label: Text(l10n.aiAnalyzeCheckResults),
                ),
              TextButton(
                key: const ValueKey('aiAnalyzeClose'),
                style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: running ? null : () => Navigator.of(context).pop(),
                child: Text(l10n.scanDone),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// "Cut out the figures the AI found" (plan ai-cut-assist): a "Cut more" round on [drawing]
/// that proposes only the figures for the AI's open findings.
Future<void> cutAiFound(BuildContext context, Drawing drawing) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => FigureReviewScreen(
            drawings: [drawing], mode: ReviewMode.more, aiFoundOnly: true)));
