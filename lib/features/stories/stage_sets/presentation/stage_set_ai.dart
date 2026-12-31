// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_analysis.dart';
import '../domain/stage_set_library.dart';
import 'stage_sets_providers.dart';

/// The [AiProblem] behind [problem]; null for the stage set's own problems (architecture review
/// A5: the message and the way out of an AI problem are `ai_access`'s, the same for every
/// consumer).
AiProblem? _aiProblemOf(StageSetAnalysisProblem problem) => switch (problem) {
      StageSetAnalysisProblem.notConnected => AiProblem.notConnected,
      StageSetAnalysisProblem.noConsent => AiProblem.noConsent,
      StageSetAnalysisProblem.invalidKey => AiProblem.invalidKey,
      StageSetAnalysisProblem.noCredit => AiProblem.noCredit,
      StageSetAnalysisProblem.rateLimited => AiProblem.rateLimited,
      StageSetAnalysisProblem.freeModelBusy => AiProblem.freeModelBusy,
      StageSetAnalysisProblem.offline => AiProblem.offline,
      StageSetAnalysisProblem.providerUnavailable =>
        AiProblem.providerUnavailable,
      StageSetAnalysisProblem.modelUnsupported => AiProblem.modelUnsupported,
      StageSetAnalysisProblem.invalidOutput => AiProblem.invalidOutput,
      StageSetAnalysisProblem.unsuitable => AiProblem.unsuitable,
      StageSetAnalysisProblem.imageUnusable ||
      StageSetAnalysisProblem.notStored =>
        null,
    };

/// The friendly message for a failed stage set description: an AI problem's from
/// [aiProblemMessage] (as the AI scan's; the free models' daily limit says when it resets), the
/// stage set's own for a contact sheet it couldn't make or an answer it couldn't store.
/// [language] is the app's locale tag; [allowance]: requests go through Kritzel AI's allowance
/// ([aiUsesAllowance]).
String stageSetFailureMessage(
        AppLocalizations l10n, StageSetAnalysisFailure failure, String language,
        {AiAllowanceUse allowance = AiAllowanceUse.none}) =>
    switch (_aiProblemOf(failure.problem)) {
      final problem? => aiProblemMessage(l10n, problem, language,
          dailyLimitResetsAt: failure.dailyLimitResetsAt, allowance: allowance),
      null => failure.problem == StageSetAnalysisProblem.notStored
          ? l10n.actionFailed
          : l10n.stageSetDescribeErrorImage,
    };

/// Whether the way out of [failure] is in the AI settings ([aiProblemNeedsSettings]).
bool stageSetFailureNeedsSettings(StageSetAnalysisFailure failure) =>
    switch (_aiProblemOf(failure.problem)) {
      final problem? => aiProblemNeedsSettings(problem,
          dailyLimitResetsAt: failure.dailyLimitResetsAt),
      null => false,
    };

/// What a finished description gives back: the stage set and its description as stored now,
/// and whether the family chose to check the results.
typedef DescribedStageSet = ({
  StageSet set,
  StoredStageSetDescription stored,
  bool check,
});

/// "Let the AI describe this stage set" (plan stage-set-drafts, Decision 4), as the image's
/// "Let the AI analyze" (plan ai-scan, Decision 7): first the send notice with the cost (for a
/// stage set described before: when, and that describing again replaces the AI's values but
/// keeps the family's), then the parent's consent, then the request with its progress, result or
/// failure (with "try again" and, where it helps, the AI settings) in a dialog. Cancel sends
/// nothing. The result is applied and stored ([StageSetLibrary.applyAnalysis]); with
/// [offerCheck] the result offers "Check the results". Null if nothing was applied.
Future<DescribedStageSet?> describeStageSetWithAi(
    BuildContext context, WidgetRef ref, StageSet set,
    {bool offerCheck = true}) async {
  final stageSets = ref.read(stageSetLibraryProvider);
  final analyzer = ref.read(stageSetAnalyzerProvider);
  final prepare = ref.read(stageSetAnalysisInputProvider);
  final language = aiTextLanguageOf(context);
  final analysedAt = (await stageSets.analysedStageSets())[set.id];
  if (!context.mounted) return null;
  // Painted once, for the estimate and the request.
  Future<StageSetAnalysisInput>? input;
  Future<StageSetAnalysisInput> inputOf() => input ??= prepare(set, language);
  Future<CostEstimate?> estimate() async {
    try {
      return switch (await analyzer.estimate(await inputOf())) {
        final cost? => CostEstimate(minUsd: cost.minUsd, maxUsd: cost.maxUsd),
        null => null,
      };
    } on Object {
      return null;
    }
  }

  Future<double?> maxCostUsd() async => (await estimate())?.maxUsd;

  final confirmed = await showPaperDialog<bool>(
    context,
    builder: (context) =>
        _DescribeQuestion(analysedAt: analysedAt, estimate: estimate),
  );
  if (confirmed != true || !context.mounted) return null;
  if (!await ensureAiSend(context,
          slot: AiModelSlot.vision, maxCostUsd: maxCostUsd) ||
      !context.mounted) {
    return null;
  }
  return showPaperDialog<DescribedStageSet>(context,
      barrierDismissible: false,
      builder: (context) => _DescribeProgress(
            run: ({StageSetAnalysis? flagged}) async {
              // Nothing is paid for that couldn't be stored (architecture review A8).
              if (!await stageSets.canStoreDescription(set.id)) {
                throw StateError(
                    'The description was written by a newer version');
              }
              final StageSetAnalysisInput prepared;
              try {
                prepared = await inputOf();
              } on Object {
                input = null;
                throw const StageSetAnalysisFailure(
                    StageSetAnalysisProblem.imageUnusable);
              }
              // "Show anyway" (plan language-check): the kept answer, no new request.
              final analysis = flagged ?? await analyzer.analyze(prepared);
              return stageSets.applyAnalysis(set.id, analysis);
            },
            offerCheck: offerCheck,
            maxCostUsd: maxCostUsd,
            figureName: (i) async {
              try {
                return (await inputOf()).figures.elementAtOrNull(i)?.name;
              } on Object {
                return null;
              }
            },
          ));
}

class _DescribeQuestion extends StatelessWidget {
  const _DescribeQuestion({required this.analysedAt, required this.estimate});

  final DateTime? analysedAt;
  final Future<CostEstimate?> Function() estimate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).toLanguageTag();
    final analysedAt = this.analysedAt;
    return PaperDialog(
      key: const ValueKey('stageSetDescribeQuestion'),
      title: analysedAt == null
          ? l10n.stageSetDescribe
          : l10n.stageSetDescribeAgainTitle,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (analysedAt != null) ...[
            Text(
                l10n.stageSetDescribedOn(
                    DateFormat.yMMMd(language).format(analysedAt.toLocal())),
                key: const ValueKey('stageSetDescribedOn')),
            const SizedBox(height: 12),
          ],
          // One picture: the scenes laid out side by side.
          AiSendNotice.estimated(pictures: 1, estimate: estimate),
        ],
      ),
      actions: [
        ActionSpec(
          key: const ValueKey('stageSetDescribeCancel'),
          rank: ActionRank.secondary,
          onPressed: () => Navigator.of(context).pop(false),
          label: l10n.cancel,
        ),
        ActionSpec(
          key: const ValueKey('stageSetDescribeConfirm'),
          onPressed: () => Navigator.of(context).pop(true),
          icon: KIcons.ai,
          label: analysedAt == null
              ? l10n.stageSetDescribe
              : l10n.stageSetDescribeAgain,
        ),
      ],
    );
  }
}

/// Runs the description and shows its progress, then its result or failure; closes once it
/// isn't running.
class _DescribeProgress extends StatefulWidget {
  const _DescribeProgress(
      {required this.run,
      required this.offerCheck,
      required this.maxCostUsd,
      required this.figureName});

  final Future<({StageSet set, StoredStageSetDescription stored})> Function(
      {StageSetAnalysis? flagged}) run;

  /// The name of the request's figure [i] (the language check's place).
  final Future<String?> Function(int i) figureName;
  final bool offerCheck;

  /// The request's upper estimate, for the cost gate before "try again".
  final Future<double?> Function() maxCostUsd;

  @override
  State<_DescribeProgress> createState() => _DescribeProgressState();
}

class _DescribeProgressState extends State<_DescribeProgress> {
  ({StageSet set, StoredStageSetDescription stored})? _result;
  StageSetAnalysisFailure? _failure;
  var _running = true;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start({StageSetAnalysis? flagged}) async {
    setState(() {
      _running = true;
      _failure = null;
    });
    try {
      final result = await widget.run(flagged: flagged);
      if (mounted) setState(() => _result = result);
    } on StageSetAnalysisFailure catch (failure) {
      if (mounted) setState(() => _failure = failure);
    } on StateError {
      // The stored description is a newer version's: left as it is (architecture review A8).
      if (mounted) {
        setState(() => _failure =
            const StageSetAnalysisFailure(StageSetAnalysisProblem.notStored));
      }
    } on Object {
      // A failed write after a good answer: as an unreadable answer (try again).
      if (mounted) {
        setState(() => _failure = const StageSetAnalysisFailure(
            StageSetAnalysisProblem.invalidOutput));
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _retry() async {
    if (!await ensureAiSend(context,
            slot: AiModelSlot.vision, maxCostUsd: widget.maxCostUsd) ||
        !mounted) {
      return;
    }
    await _start();
  }

  /// "Show where" (plan language-check): the places of the words, each a figure of the stage
  /// set (renamed in the stage set's editor, where this dialog comes from) or the extra rules.
  Future<void> _showWhere(StageSetAnalysisFailure failure) async {
    final l10n = AppLocalizations.of(context);
    final names = <String?, String?>{
      for (final f in failure.findings)
        f.ref: await widget.figureName(int.tryParse(f.ref ?? '') ?? -1),
    };
    if (!mounted) return;
    await resolveUnsuitableInput(context,
        audience: failure.audience ?? 'child',
        findings: failure.findings,
        placeOf: (kind, ref) => (
              place: l10n.unsuitablePlaceFigure(names[ref] ?? '…'),
              fixes: const <InputFix>[],
            ));
  }

  /// "Show anyway": the parent gate, then the kept answer is stored as any other.
  Future<void> _showAnyway(StageSetAnalysis kept) async {
    if (!await confirmShowAnyway(context) || !mounted) return;
    await _start(flagged: kept);
  }

  Future<void> _settings() async {
    final l10n = AppLocalizations.of(context);
    if (!await confirmByParent(context, action: l10n.aiScanSettingsGate)) {
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(themedRoute<void>(
      (_) => const AiSettingsScreen(),
    ));
  }

  void _close({required bool check}) {
    final result = _result;
    Navigator.of(context).pop<DescribedStageSet>(result == null
        ? null
        : (set: result.set, stored: result.stored, check: check));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final failure = _failure;
    final result = _result;
    final Widget content;
    if (_running) {
      content = Row(key: const ValueKey('stageSetDescribeRunning'), children: [
        const WaitingMark(icon: KIcons.ai, size: 28),
        const SizedBox(width: 8),
        Flexible(child: Text(l10n.aiScanRunning)),
      ]);
    } else if (failure != null) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              stageSetFailureMessage(l10n, failure, language,
                  allowance: aiUsesAllowance(context)),
              key: const ValueKey('stageSetDescribeError'),
              style: TextStyle(color: theme.colorScheme.error)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 8, children: [
            // Trying again can't store it either.
            if (failure.problem != StageSetAnalysisProblem.notStored)
              KritzelButton(
                key: const ValueKey('stageSetDescribeRetry'),
                rank: ActionRank.secondary,
                onPressed: _retry,
                icon: KIcons.refresh,
                label: l10n.aiScanRetry,
              ),
            if (failure.problem == StageSetAnalysisProblem.unsuitable &&
                failure.findings.isNotEmpty)
              KritzelButton(
                key: const ValueKey('stageSetDescribeShowWhere'),
                rank: ActionRank.secondary,
                onPressed: () => _showWhere(failure),
                icon: KIcons.search,
                label: l10n.unsuitableShowWhere,
              ),
            if (failure.kept case final kept?)
              KritzelButton(
                key: const ValueKey('stageSetDescribeShowAnyway'),
                rank: ActionRank.secondary,
                onPressed: () => _showAnyway(kept),
                label: l10n.unsuitableShowAnyway,
              ),
            if (stageSetFailureNeedsSettings(failure))
              KritzelButton(
                key: const ValueKey('stageSetDescribeSettings'),
                rank: ActionRank.secondary,
                onPressed: _settings,
                icon: KIcons.settings,
                label: l10n.aiScanOpenSettings,
              ),
          ]),
        ],
      );
    } else {
      content = Column(
        key: const ValueKey('stageSetDescribeResult'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            DrawnIcon(KIcons.doneCircle, size: 24),
            const SizedBox(width: 8),
            Flexible(child: Text(l10n.stageSetDescribeDone)),
          ]),
          if (result?.set.title case final title?) ...[
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleMedium),
          ],
          if (result?.stored.description.summary case final summary?) ...[
            const SizedBox(height: 8),
            Text(summary, key: const ValueKey('stageSetDescribeSummary')),
          ],
        ],
      );
    }
    return PopScope(
      canPop: !_running,
      child: PaperDialog(
        key: const ValueKey('stageSetDescribeProgress'),
        title: l10n.stageSetDescribe,
        body: content,
        actions: [
          if (result != null && widget.offerCheck)
            ActionSpec(
              key: const ValueKey('stageSetDescribeCheck'),
              onPressed: () => _close(check: true),
              icon: KIcons.checked,
              label: l10n.aiAnalyzeCheckResults,
            ),
          ActionSpec(
            key: const ValueKey('stageSetDescribeClose'),
            rank: ActionRank.secondary,
            onPressed: _running ? null : () => _close(check: false),
            label: l10n.scanDone,
          ),
        ],
      ),
    );
  }
}
