// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import '../domain/drawing_analyzer.dart';
import '../domain/reassess_figure_use_case.dart';
import 'ai_scan_widgets.dart'
    show aiScanFailureNeedsSettings, aiScanUnsuitableActions, openAiSettings;
import 'figure_assessment_run.dart';
import 'figure_parts_widgets.dart' show partsFailureMessage;

/// "Ask the AI again" for [figures] (plan ask-the-ai-again): the question with the send notice
/// and its estimate (one request per figure), then the parent's consent and the cost gate
/// (`ensureAiSend`), then the requests one after another with their progress rows ("Stop" ends
/// after the running one; a failed one offers "Try again"). Cancel sends nothing; figures that
/// can't be assessed ([canAssessFigure]) are left out. Returns the answers stored, by figure.
Future<Map<FigureId, Reassessed>> askAgainWithAi(BuildContext context,
    {required List<Figure> figures,
    required DrawingAnalyzer analyzer,
    required DrawingLibrary library}) async {
  final chosen = [
    for (final f in figures)
      if (canAssessFigure(f)) f
  ];
  if (chosen.isEmpty) return const {};
  final run = FigureAssessmentRun(
      figures: chosen,
      reassess: ReassessFigure(analyzer: analyzer, library: library),
      language: aiTextLanguageOf(context));
  try {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) =>
            _AskAgainQuestion(run: run, count: chosen.length));
    if (confirmed != true || !context.mounted) return const {};
    if (!await ensureAiSend(context,
            slot: AiModelSlot.vision,
            maxCostUsd: () async => (await run.estimate())?.maxUsd) ||
        !context.mounted) {
      return const {};
    }
    await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => _AskAgainProgressDialog(run: run));
    return {
      for (final item in run.items)
        if (item.result case final result?) item.figure.id: result,
    };
  } finally {
    run.dispose();
  }
}

class _AskAgainQuestion extends StatelessWidget {
  const _AskAgainQuestion({required this.run, required this.count});

  final FigureAssessmentRun run;
  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const ValueKey('askAgainQuestion'),
      title: Text(l10n.askAgainQuestionTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.askAgainQuestionText(count)),
            const SizedBox(height: 12),
            AiSendNotice.estimated(
              pictures: count,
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
          key: const ValueKey('askAgainCancel'),
          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton.icon(
          key: const ValueKey('askAgainConfirm'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.auto_awesome),
          label: Text(l10n.askAgainConfirm),
        ),
      ],
    );
  }
}

/// Runs [run] and shows its rows; "Stop" while a request runs and others wait, "Done" once
/// none runs.
class _AskAgainProgressDialog extends StatefulWidget {
  const _AskAgainProgressDialog({required this.run});

  final FigureAssessmentRun run;

  @override
  State<_AskAgainProgressDialog> createState() =>
      _AskAgainProgressDialogState();
}

class _AskAgainProgressDialogState extends State<_AskAgainProgressDialog> {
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
        final waiting =
            widget.run.items.any((i) => i.status == AssessStatus.waiting);
        return PopScope(
          canPop: !running,
          child: AlertDialog(
            key: const ValueKey('askAgainProgress'),
            title: Text(l10n.askAgainRunning),
            content: SingleChildScrollView(
                child: FigureAssessmentProgress(run: widget.run)),
            actions: [
              if (running && waiting)
                TextButton(
                  key: const ValueKey('askAgainStop'),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: widget.run.stop,
                  child: Text(l10n.aiScanStop),
                ),
              FilledButton(
                key: const ValueKey('askAgainClose'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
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

/// One row per figure of [run]: its sprite, its name, where it stands (waiting, running, how
/// many values changed, the failure message with "Try again" and, where it helps, the AI
/// settings, or stopped).
class FigureAssessmentProgress extends StatelessWidget {
  const FigureAssessmentProgress({super.key, required this.run});

  final FigureAssessmentRun run;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: run,
      builder: (context, _) => Column(
        key: const ValueKey('askAgainRows'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, item) in run.items.indexed)
            Padding(
              key: ValueKey('askAgainItem-$index'),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox.square(
                      dimension: 64,
                      child: FigureSprite(figure: item.figure.id)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.figure.name ?? l10n.figureNumbered(index + 1),
                            style: theme.textTheme.titleSmall),
                        _status(context, l10n, index, item),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _status(
      BuildContext context, AppLocalizations l10n, int index, AssessItem item) {
    final key = ValueKey('askAgainStatus-$index');
    final language = Localizations.localeOf(context).toLanguageTag();
    switch (item.status) {
      case AssessStatus.waiting:
        return Text(l10n.aiScanWaiting, key: key);
      case AssessStatus.stopped:
        return Text(l10n.aiScanStopped, key: key);
      case AssessStatus.running:
        return Row(key: key, children: [
          const SizedBox.square(
              dimension: 20, child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(width: 8),
          Flexible(child: Text(l10n.aiScanRunning)),
        ]);
      case AssessStatus.done:
        return Row(key: key, children: [
          Icon(Icons.check_circle,
              color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Flexible(child: Text(l10n.askAgainDone(item.result!.changed))),
        ]);
      case AssessStatus.failed:
        final failure = item.failure!;
        return Column(
          key: key,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                partsFailureMessage(l10n, failure, language,
                    allowance: aiUsesAllowance(context)),
                key: ValueKey('askAgainError-$index'),
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 8, children: [
              // Trying again can't store it either.
              if (failure is! AnalysisNotStored)
                OutlinedButton.icon(
                  key: ValueKey('askAgainRetry-$index'),
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: run.running
                      ? null
                      : () async {
                          if (!await ensureAiSend(context,
                              slot: AiModelSlot.vision,
                              maxCostUsd: () async =>
                                  (await run.estimate(only: index))?.maxUsd)) {
                            return;
                          }
                          await run.retry(index);
                        },
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.aiScanRetry),
                ),
              ...aiScanUnsuitableActions(context, failure,
                  prefix: 'askAgain',
                  index: index,
                  figureName: item.figure.name,
                  figure: item.figure.id,
                  afterRename: () => run.reread(
                      index,
                      ProviderScope.containerOf(context, listen: false)
                          .read(drawingLibraryProvider)
                          .figure),
                  busy: run.running,
                  onShowAnyway: () => run.showAnyway(index)),
              if (aiScanFailureNeedsSettings(failure))
                TextButton.icon(
                  key: ValueKey('askAgainSettings-$index'),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () => openAiSettings(context),
                  icon: const Icon(Icons.settings),
                  label: Text(l10n.aiScanOpenSettings),
                ),
            ]),
          ],
        );
    }
  }
}
