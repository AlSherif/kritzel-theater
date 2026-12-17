// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/widgets/parent_gate.dart';
import '../domain/drawing.dart';
import '../domain/drawing_analysis.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart' show DefaultRole;
import '../domain/finding_match.dart' show normalizedBox;
import '../domain/stored_analysis.dart';
import 'ai_results_pager.dart';
import 'ai_scan_run.dart';
import 'drawing_thumbnail.dart';
import 'library_widgets.dart' show MakeStageSetDrafts;
import 'review_controller.dart' show ReviewMode;
import 'review_screen.dart';

/// The language the AI writes texts in: the app's ('de' or 'en').
String analysisLanguageOf(BuildContext context) {
  final code = Localizations.localeOf(context).languageCode;
  return analysisLanguages.contains(code) ? code : 'en';
}

/// The friendly message for a failed AI scan of one picture (plan ai-scan, Decision 8); the
/// free models' daily limit says when it resets and the way out ([dailyLimitMessage]).
/// [language] is the app's locale tag.
String aiScanFailureMessage(
        AppLocalizations l10n, AnalysisFailure failure, String language) =>
    switch (failure) {
      AnalysisNotConnected() => l10n.aiScanErrorNotConnected,
      AnalysisNoConsent() => l10n.aiScanErrorNoConsent,
      AnalysisInvalidKey() => l10n.aiErrorInvalidKey,
      AnalysisNoCredit() => l10n.aiErrorNoCredit,
      AnalysisRateLimited(:final dailyLimitResetsAt?) =>
        dailyLimitMessage(l10n, dailyLimitResetsAt, language),
      AnalysisRateLimited() => l10n.aiErrorRateLimited,
      AnalysisOffline() => l10n.aiErrorOffline,
      AnalysisProviderUnavailable() => l10n.aiErrorProvider,
      AnalysisModelUnsupported() => l10n.aiScanErrorModel,
      AnalysisInvalidOutput() => l10n.aiScanErrorAnswer,
      AnalysisImageUnusable() => l10n.aiScanErrorImage,
    };

/// Whether the way out of [failure] is in the AI settings (connect, another key or model).
bool aiScanFailureNeedsSettings(AnalysisFailure failure) => switch (failure) {
      AnalysisNotConnected() ||
      AnalysisInvalidKey() ||
      AnalysisNoCredit() ||
      AnalysisModelUnsupported() =>
        true,
      AnalysisRateLimited(:final dailyLimitResetsAt) =>
        dailyLimitResetsAt != null,
      _ => false,
    };

/// What a finished scan did, in a few words: when it matched no cut-out figure (a picture
/// without figures yet, as at the end of a scan) how many the AI found; otherwise how many
/// figures got the AI's name and how many more it found (to cut out later).
String aiScanSummary(AppLocalizations l10n, StoredAnalysis result) {
  final applied = result.applied;
  if (applied.figures.isEmpty) {
    return l10n.aiScanFound(result.analysis.figures.length);
  }
  final named =
      l10n.aiScanNamed(applied.figures.where((f) => f.aiName != null).length);
  return applied.unmatched.isEmpty
      ? named
      : '$named, ${l10n.aiScanMoreFound(applied.unmatched.length)}';
}

/// "Cut out the figures the AI found" (plan ai-cut-assist): a "Cut more" round on [drawing]
/// that proposes only the figures for the AI's open findings.
Future<void> cutAiFound(BuildContext context, Drawing drawing) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => FigureReviewScreen(
            drawings: [drawing], mode: ReviewMode.more, aiFoundOnly: true)));

/// "Check the AI's results" (plan ai-results-review): the pager through [drawings] and their
/// figures.
Future<void> checkAiResults(BuildContext context, List<Drawing> drawings,
        {MakeStageSetDrafts? onMakeStageSet}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => AiResultsPager(
            drawings: drawings, onMakeStageSet: onMakeStageSet)));

/// Opens the AI settings behind the parent gate.
Future<void> openAiSettings(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  if (!await confirmByParent(context, action: l10n.aiScanSettingsGate)) return;
  if (!context.mounted) return;
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const AiSettingsScreen()));
}

/// Asks for consent (behind the parent gate, once) and then sends picture [index] of [run]
/// again.
Future<void> retryAiScan(BuildContext context, AiScanRun run, int index) async {
  if (!await ensureAiConsent(context)) return;
  await run.retry(index);
}

/// One row per picture of [run]: its thumbnail, where it stands (waiting, running, the summary,
/// the failure message with "try again" and, where it helps, the AI settings, or stopped).
class AiScanProgress extends ConsumerWidget {
  const AiScanProgress({super.key, required this.run});

  final AiScanRun run;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: run,
      builder: (context, _) {
        final items = run.items;
        return Column(
          key: const ValueKey('aiScanProgress'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, item) in items.indexed)
              Padding(
                key: ValueKey('aiScanItem-$index'),
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox.square(
                        dimension: 72,
                        child: DrawingThumbnail(drawing: item.drawing)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (items.length > 1)
                            Text(l10n.aiScanPicture(index + 1),
                                style: theme.textTheme.titleSmall),
                          _status(context, l10n, language, index, item),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _status(BuildContext context, AppLocalizations l10n, String language,
      int index, AiScanItem item) {
    final key = ValueKey('aiScanStatus-$index');
    switch (item.status) {
      case AiScanStatus.waiting:
        return Text(l10n.aiScanWaiting, key: key);
      case AiScanStatus.stopped:
        return Text(l10n.aiScanStopped, key: key);
      case AiScanStatus.running:
        return Row(key: key, children: [
          const SizedBox.square(
              dimension: 20, child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(width: 8),
          Flexible(child: Text(l10n.aiScanRunning)),
        ]);
      case AiScanStatus.done:
        return Row(key: key, children: [
          Icon(Icons.check_circle,
              color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Flexible(child: Text(aiScanSummary(l10n, item.result!))),
        ]);
      case AiScanStatus.failed:
        final failure = item.failure!;
        return Column(
          key: key,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(aiScanFailureMessage(l10n, failure, language),
                key: ValueKey('aiScanError-$index'),
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                key: ValueKey('aiScanRetry-$index'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed:
                    run.running ? null : () => retryAiScan(context, run, index),
                icon: const Icon(Icons.refresh),
                label: Text(l10n.aiScanRetry),
              ),
              if (aiScanFailureNeedsSettings(failure))
                TextButton.icon(
                  key: ValueKey('aiScanSettings-$index'),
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

/// How many of the AI's findings on [drawing] "Cut out the figures the AI found" offers to cut
/// ([StoredAnalysis.findingsToCut]; [record] if just applied, otherwise the stored one). Errors
/// count as none: the entry is an offer, not a must.
Future<int> aiFoundToCut(DrawingLibrary library, Drawing drawing,
    {StoredAnalysis? record}) async {
  try {
    final stored = record ?? await library.analysis(drawing.id);
    if (stored == null) return 0;
    final saved = await library.figures(drawing: drawing.id);
    return stored.findingsToCut(background: [
      for (final f in saved)
        if (f.defaultRole == DefaultRole.fixed)
          normalizedBox(f.box, drawing.widthPx, drawing.heightPx)
    ]).length;
  } on Object {
    return 0;
  }
}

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
