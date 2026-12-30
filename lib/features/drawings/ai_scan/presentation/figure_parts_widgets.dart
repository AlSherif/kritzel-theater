// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import '../domain/drawing_analyzer.dart';
import 'ai_scan_widgets.dart'
    show
        aiScanFailureMessage,
        aiScanFailureNeedsSettings,
        aiScanUnsuitableActions,
        openAiSettings;
import 'figure_parts_run.dart';

/// A part's label, or "Part n" when the AI gave none.
String partLabel(AppLocalizations l10n, List<PartFinding> parts, int index) =>
    switch (parts[index].label) {
      final label? when label.trim().isNotEmpty => label,
      _ => l10n.partUnnamed(index + 1),
    };

/// The localized kind of connection.
String partLinkLabel(AppLocalizations l10n, PartLink link) => switch (link) {
      PartLink.joint => l10n.partLinkJoint,
      PartLink.held => l10n.partLinkHeld,
      PartLink.worn => l10n.partLinkWorn,
      PartLink.fixed => l10n.partLinkFixed,
    };

/// What a part's chip says on a long press: its description, then how and to what it is
/// attached ("joint → body").
String partTooltip(AppLocalizations l10n, List<PartFinding> parts, int index) {
  final part = parts[index];
  final to = part.attachedTo;
  final parent = to != null && to >= 0 && to < parts.length
      ? partLabel(l10n, parts, to)
      : l10n.partBody;
  return [
    partLabel(l10n, parts, index),
    if (part.summary case final summary? when summary.trim().isNotEmpty)
      summary,
    [if (part.link case final link?) partLinkLabel(l10n, link), parent]
        .join(' → '),
  ].join(' · ');
}

/// The friendly message for a failed parts request of one figure: the scan's messages, with
/// the figure's own wording when it couldn't be prepared.
String partsFailureMessage(
        AppLocalizations l10n, AnalysisFailure failure, String language,
        {AiAllowanceUse allowance = AiAllowanceUse.none}) =>
    failure is AnalysisImageUnusable
        ? l10n.findPartsErrorImage
        : aiScanFailureMessage(l10n, failure, language, allowance: allowance);

/// "Find parts (AI)" for [figures] (plan figure-parts, Decision 5): the question with the send
/// notice for one request per figure (and, when some have parts already, that finding them
/// again replaces them), then the parent's consent, then the requests one after another with
/// their progress rows ("Stop" ends after the running one). Cancel sends nothing. Figures whose
/// parts can't be asked for ([canFindParts]) are left out. Returns the records of the figures
/// whose parts were found, by figure.
Future<Map<FigureId, StoredParts>> findPartsWithAi(BuildContext context,
    {required List<Figure> figures,
    required DrawingAnalyzer analyzer,
    required DrawingLibrary library}) async {
  final chosen = [
    for (final f in figures)
      if (canFindParts(f)) f
  ];
  if (chosen.isEmpty) return const {};
  var withParts = 0;
  for (final figure in chosen) {
    try {
      final description =
          (await library.figureMetadata(figure.id))?.description;
      if (description?.parts.isNotEmpty ?? false) withParts++;
    } on Object {
      // Counted as none: the question is a notice, not a must.
    }
  }
  if (!context.mounted) return const {};
  final run = FigurePartsRun(
      figures: chosen,
      analyzer: analyzer,
      library: library,
      language: aiTextLanguageOf(context));
  try {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => _PartsQuestion(
            run: run, count: chosen.length, withParts: withParts));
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
        builder: (context) => _PartsProgressDialog(run: run));
    return {
      for (final item in run.items)
        if (item.result case final result?) item.figure.id: result,
    };
  } finally {
    run.dispose();
  }
}

class _PartsQuestion extends StatelessWidget {
  const _PartsQuestion(
      {required this.run, required this.count, required this.withParts});

  final FigurePartsRun run;
  final int count;
  final int withParts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const ValueKey('findPartsQuestion'),
      title: Text(l10n.findPartsQuestionTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (withParts > 0) ...[
              Text(l10n.findPartsReplace(withParts, count),
                  key: const ValueKey('findPartsReplace')),
              const SizedBox(height: 12),
            ],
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
          key: const ValueKey('findPartsCancel'),
          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton.icon(
          key: const ValueKey('findPartsConfirm'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.auto_awesome),
          label: Text(l10n.findPartsConfirm),
        ),
      ],
    );
  }
}

/// Runs [run] and shows its rows; "Stop" while a request runs, "Done" once none does.
class _PartsProgressDialog extends StatefulWidget {
  const _PartsProgressDialog({required this.run});

  final FigurePartsRun run;

  @override
  State<_PartsProgressDialog> createState() => _PartsProgressDialogState();
}

class _PartsProgressDialogState extends State<_PartsProgressDialog> {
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
            widget.run.items.any((i) => i.status == PartsStatus.waiting);
        return PopScope(
          canPop: !running,
          child: AlertDialog(
            key: const ValueKey('findPartsProgress'),
            title: Text(l10n.findPartsRunning),
            content: SingleChildScrollView(
                child: FigurePartsProgress(run: widget.run)),
            actions: [
              if (running && waiting)
                TextButton(
                  key: const ValueKey('findPartsStop'),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: widget.run.stop,
                  child: Text(l10n.aiScanStop),
                ),
              FilledButton(
                key: const ValueKey('findPartsClose'),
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

/// One row per figure of [run]: its sprite, its name, where it stands (waiting, running, the
/// parts found, the failure message with "try again" and, where it helps, the AI settings, or
/// stopped).
class FigurePartsProgress extends StatelessWidget {
  const FigurePartsProgress({super.key, required this.run});

  final FigurePartsRun run;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: run,
      builder: (context, _) => Column(
        key: const ValueKey('findPartsRows'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, item) in run.items.indexed)
            Padding(
              key: ValueKey('findPartsItem-$index'),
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
      BuildContext context, AppLocalizations l10n, int index, PartsItem item) {
    final key = ValueKey('findPartsStatus-$index');
    final language = Localizations.localeOf(context).toLanguageTag();
    switch (item.status) {
      case PartsStatus.waiting:
        return Text(l10n.aiScanWaiting, key: key);
      case PartsStatus.stopped:
        return Text(l10n.aiScanStopped, key: key);
      case PartsStatus.running:
        return Row(key: key, children: [
          const SizedBox.square(
              dimension: 20, child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(width: 8),
          Flexible(child: Text(l10n.aiScanRunning)),
        ]);
      case PartsStatus.done:
        final parts = item.result!.result.parts;
        return Row(key: key, children: [
          Icon(Icons.check_circle,
              color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Flexible(
            child: Text(l10n.findPartsFound(
                parts.length,
                [
                  for (var i = 0; i < parts.length; i++)
                    partLabel(l10n, parts, i)
                ].join(', '))),
          ),
        ]);
      case PartsStatus.failed:
        final failure = item.failure!;
        return Column(
          key: key,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                partsFailureMessage(l10n, failure, language,
                    allowance: aiUsesAllowance(context)),
                key: ValueKey('findPartsError-$index'),
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 8, children: [
              // Trying again can't store it either.
              if (failure is! AnalysisNotStored)
                OutlinedButton.icon(
                  key: ValueKey('findPartsRetry-$index'),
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
                  prefix: 'findParts',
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
                  key: ValueKey('findPartsSettings-$index'),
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
