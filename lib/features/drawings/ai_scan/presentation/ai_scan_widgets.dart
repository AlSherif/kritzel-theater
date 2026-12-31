// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../library/library.dart';
import '../domain/drawing_analyzer.dart';
import '../domain/sent_texts.dart';
import 'ai_results_pager.dart';
import 'ai_scan_run.dart';

/// The [AiProblem] behind [failure]; null for the scan's own failures (architecture review A5:
/// the message and the way out of an AI problem are `ai_access`'s, the same for every consumer).
AiProblem? _problemOf(AnalysisFailure failure) => switch (failure) {
      AnalysisNotConnected() => AiProblem.notConnected,
      AnalysisNoConsent() => AiProblem.noConsent,
      AnalysisInvalidKey() => AiProblem.invalidKey,
      AnalysisNoCredit() => AiProblem.noCredit,
      AnalysisRateLimited(freeModelBusy: true, dailyLimitResetsAt: null) =>
        AiProblem.freeModelBusy,
      AnalysisRateLimited() => AiProblem.rateLimited,
      AnalysisOffline() => AiProblem.offline,
      AnalysisProviderUnavailable() => AiProblem.providerUnavailable,
      AnalysisModelUnsupported() => AiProblem.modelUnsupported,
      AnalysisInvalidOutput() => AiProblem.invalidOutput,
      AnalysisUnsuitableInput() ||
      AnalysisUnsuitableAnswer() =>
        AiProblem.unsuitable,
      AnalysisImageUnusable() || AnalysisNotStored() => null,
    };

DateTime? _resetsAt(AnalysisFailure failure) =>
    failure is AnalysisRateLimited ? failure.dailyLimitResetsAt : null;

/// The friendly message for a failed AI scan of one picture (plan ai-scan, Decision 8): an AI
/// problem's from [aiProblemMessage] (the free models' daily limit says when it resets and the
/// way out), the scan's own for an image it couldn't prepare or an answer it couldn't store.
/// [language] is the app's locale tag; [allowance]: requests go through Kritzel AI's allowance
/// ([aiUsesAllowance]).
String aiScanFailureMessage(
        AppLocalizations l10n, AnalysisFailure failure, String language,
        {AiAllowanceUse allowance = AiAllowanceUse.none}) =>
    switch (_problemOf(failure)) {
      final problem? => aiProblemMessage(l10n, problem, language,
          dailyLimitResetsAt: _resetsAt(failure), allowance: allowance),
      null => failure is AnalysisNotStored
          ? l10n.actionFailed
          : l10n.aiScanErrorImage,
    };

/// Whether the way out of [failure] is in the AI settings ([aiProblemNeedsSettings]).
bool aiScanFailureNeedsSettings(AnalysisFailure failure) =>
    switch (_problemOf(failure)) {
      final problem? =>
        aiProblemNeedsSettings(problem, dailyLimitResetsAt: _resetsAt(failure)),
      null => false,
    };

/// "Show where" and "Show anyway" for a request or an answer of the AI scan that the language
/// check stopped (plan language-check), keyed `<prefix>ShowWhere-<index>` and
/// `<prefix>ShowAnyway-<index>`. The places are the family's hint and the figure's name or what it
/// is ([figureName]). With [figure] (the requests about one figure: "Find parts", "Ask the AI
/// again") the figure's row offers "Rename the figure", which opens the figure's page through
/// `drawings`' door ([drawingsItemLinksProvider]; review "Easy AI access & content safety", G9)
/// and runs [afterRename] when the family is back (the run reads the figure again, so "Try
/// again" sends the new name); unwired, or without a figure, the row names it without a fix.
/// "Show anyway" asks the parent gate, then [onShowAnyway] stores the kept answer (no new
/// request).
List<Widget> aiScanUnsuitableActions(
    BuildContext context, AnalysisFailure failure,
    {required String prefix,
    required int index,
    String? figureName,
    FigureId? figure,
    Future<void> Function()? afterRename,
    bool busy = false,
    Future<void> Function()? onShowAnyway}) {
  final l10n = AppLocalizations.of(context);
  switch (failure) {
    case AnalysisUnsuitableInput(:final findings, :final audience):
      final open = figure == null
          ? null
          : ProviderScope.containerOf(context, listen: false)
              .read(drawingsItemLinksProvider)
              .open;
      return [
        KritzelButton(
          key: ValueKey('${prefix}ShowWhere-$index'),
          rank: ActionRank.secondary,
          icon: KIcons.search,
          label: l10n.unsuitableShowWhere,
          onPressed: () => resolveUnsuitableInput(context,
              audience: audience,
              findings: [
                for (final f in findings)
                  (kind: f.kind, ref: f.ref, words: f.words)
              ],
              placeOf: (kind, ref) => kind == ScanTextKind.hint
                  ? (
                      place: l10n.unsuitablePlaceHint,
                      fixes: const <InputFix>[],
                    )
                  : (
                      place: l10n.unsuitablePlaceFigure(figureName ?? '…'),
                      fixes: [
                        if (open != null)
                          InputFix(l10n.unsuitableFixFigure, () async {
                            await open(
                                context,
                                ResourceRef(
                                    ResourceKind.figure, figure!.value));
                            // gone when the figure's page was open below
                            if (context.mounted) await afterRename?.call();
                          }),
                      ],
                    )),
        ),
      ];
    case AnalysisUnsuitableAnswer(kept: _?) when onShowAnyway != null:
      return [
        KritzelButton(
          key: ValueKey('${prefix}ShowAnyway-$index'),
          rank: ActionRank.secondary,
          label: l10n.unsuitableShowAnyway,
          onPressed: busy
              ? null
              : () async {
                  if (!await confirmShowAnyway(context) || !context.mounted) {
                    return;
                  }
                  await onShowAnyway();
                },
        ),
      ];
    default:
      return const [];
  }
}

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

/// "Check the AI's results" (plan ai-results-review): the pager through [drawings] and their
/// figures.
Future<void> checkAiResults(BuildContext context, List<Drawing> drawings,
        {MakeStageSetDrafts? onMakeStageSet}) =>
    Navigator.of(context).push(themedRoute<void>((_) =>
        AiResultsPager(drawings: drawings, onMakeStageSet: onMakeStageSet)));

/// Opens the AI settings behind the parent gate.
Future<void> openAiSettings(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  if (!await confirmByParent(context, action: l10n.aiScanSettingsGate)) return;
  if (!context.mounted) return;
  await Navigator.of(context)
      .push(themedRoute<void>((_) => const AiSettingsScreen()));
}

/// Asks for consent (behind the parent gate, once) and the cost gate ([ensureAiSend]), then
/// sends picture [index] of [run] again.
Future<void> retryAiScan(BuildContext context, AiScanRun run, int index) async {
  if (!await ensureAiSend(context,
      slot: AiModelSlot.vision,
      maxCostUsd: () async => (await run.estimate(only: index))?.maxUsd)) {
    return;
  }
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
                        child: DrawingMat(
                            padding: const EdgeInsets.all(4),
                            child: DrawingThumbnail(drawing: item.drawing))),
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
          const DrawnIcon(KIcons.doneCircle, size: 24),
          const SizedBox(width: 8),
          Flexible(child: Text(aiScanSummary(l10n, item.result!))),
        ]);
      case AiScanStatus.failed:
        final failure = item.failure!;
        return Column(
          key: key,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                aiScanFailureMessage(l10n, failure, language,
                    allowance: aiUsesAllowance(context)),
                key: ValueKey('aiScanError-$index'),
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 4),
            Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Trying again can't store it either.
                  if (failure is! AnalysisNotStored)
                    KritzelButton(
                      key: ValueKey('aiScanRetry-$index'),
                      rank: ActionRank.secondary,
                      onPressed: run.running
                          ? null
                          : () => retryAiScan(context, run, index),
                      icon: KIcons.refresh,
                      label: l10n.aiScanRetry,
                    ),
                  ...aiScanUnsuitableActions(context, failure,
                      prefix: 'aiScan',
                      index: index,
                      busy: run.running,
                      onShowAnyway: () => run.showAnyway(index)),
                  if (aiScanFailureNeedsSettings(failure))
                    KritzelButton(
                      key: ValueKey('aiScanSettings-$index'),
                      rank: ActionRank.secondary,
                      onPressed: () => openAiSettings(context),
                      icon: KIcons.settings,
                      label: l10n.aiScanOpenSettings,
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
