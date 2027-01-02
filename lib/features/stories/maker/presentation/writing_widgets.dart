// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../library/library.dart' show OwnLine;
import 'speaker_picker.dart';
import 'story_maker_controller.dart';

/// The widest the maker and the review lay their content out (centred on a tablet).
const writingMaxWidth = 760.0;

/// A big target for a child's finger.
const writingButtonHeight = 56.0;

/// A section heading of the maker and the review: written in the look's hand.
Widget writingHeading(BuildContext context, String text, {Key? key}) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Semantics(
          header: true,
          label: text,
          excludeSemantics: true,
          child: WrittenText(text, key: key, size: WrittenSize.small)),
    );

/// The cover's ground while the writer works: the look's ground, nearly opaque.
Color writingCoverOf(BuildContext context) =>
    Theme.of(context).colorScheme.surface.withValues(alpha: 0.92);

/// The wish on a paper note: the field and, beside it, the dictation button ([children]: a
/// row's, the field `Expanded`).
Widget wishNote(BuildContext context, {required List<Widget> children}) =>
    KritzelThemeScope.of(context).shapes.surface(SurfaceKind.note,
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: children));

/// [child] centred and no wider than [writingMaxWidth].
Widget writingColumn(Widget child) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: writingMaxWidth),
        child: child,
      ),
    );

/// Covers the screen while the writer works: [message] as a written heading, the look's
/// waiting mark (drawn again slowly, no spinner; still with reduced motion), "Stop waiting"
/// and what happens to a story that still arrives.
class WritingBusy extends StatelessWidget {
  const WritingBusy({super.key, required this.message, required this.onStop});

  final String message;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Positioned.fill(
      child: ColoredBox(
        key: const ValueKey('writingBusy'),
        color: writingCoverOf(context),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const WaitingMark(size: 64),
                const SizedBox(height: 16),
                WrittenText(message,
                    size: WrittenSize.title,
                    maxLines: 3,
                    align: WritingAlign.centre),
                const SizedBox(height: 24),
                KritzelButton(
                  key: const ValueKey('writingStop'),
                  rank: ActionRank.secondary,
                  onPressed: onStop,
                  icon: KIcons.close,
                  label: l10n.makerStopWaiting,
                ),
                const SizedBox(height: 8),
                Text(l10n.makerStopWaitingNote,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The friendly message of a [problem] (Decision 7), with "Try again" where it helps ([onRetry])
/// and the AI settings where the way out is there; for lost own lines also "Keep it without
/// the line" ([onKeep]).
class WritingProblemCard extends StatelessWidget {
  const WritingProblemCard(
      {super.key,
      required this.problem,
      this.onRetry,
      this.onKeep,
      this.onShowWhere,
      this.onShowAnyway,
      this.retryNotSaved = false,
      this.message});

  final MakerProblem problem;

  /// What to say instead of the problem's own message (the translate screen's words for an
  /// invalid answer or a story too long).
  final String? message;
  final VoidCallback? onRetry;

  /// Whether "Try again" is offered when the story couldn't be stored (the one-tap screen
  /// stores the written story again).
  final bool retryNotSaved;
  final VoidCallback? onKeep;

  /// For a request the language check blocked: "Show where" (the places and their fixes).
  final VoidCallback? onShowWhere;

  /// For an answer the language check flagged with a kept story: "Show anyway" (the caller asks
  /// the parent gate).
  final VoidCallback? onShowAnyway;

  /// Own [lines], each with who was to say it.
  static String _linesOf(AppLocalizations l10n, List<OwnLine> lines) => [
        for (final line in lines)
          '${speakerLabel(l10n, line.speaker)}: ${line.text}',
      ].join(' / ');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).toLanguageTag();
    final problem = this.problem;
    final message = this.message ??
        switch (problem) {
          MakerTooMuch() => l10n.makerTooMuch,
          MakerAiFailed(:final problem, :final dailyLimitResetsAt) =>
            aiProblemMessage(l10n, problem, language,
                dailyLimitResetsAt: dailyLimitResetsAt,
                allowance: aiUsesAllowance(context)),
          MakerInvalid() => l10n.makerInvalid,
          MakerOwnLinesLost(:final lost, :final misgiven) => [
              if (lost.isNotEmpty) l10n.makerOwnLinesLost(_linesOf(l10n, lost)),
              if (misgiven.isNotEmpty)
                l10n.makerOwnLinesMisgiven(_linesOf(l10n, misgiven)),
            ].join(' '),
          MakerNotSaved() => l10n.makerNotSaved,
          MakerFailed() => l10n.actionFailed,
          MakerUnsuitableRequest(:final audience) =>
            l10n.unsuitableInputSummary(unsuitableAudienceName(l10n, audience)),
          MakerUnsuitableAnswer(
            :final audience,
            :final words,
            :final misgiven
          ) =>
            [
              '${l10n.unsuitableAnswerTitle(unsuitableAudienceName(l10n, audience))}.',
              l10n.unsuitableAnswerText(words.join(', ')),
              if (misgiven.isNotEmpty)
                l10n.makerOwnLinesMisgiven(_linesOf(l10n, misgiven)),
            ].join(' '),
        };
    final retry = switch (problem) {
      MakerTooMuch() || MakerUnsuitableRequest() => false,
      MakerNotSaved() => retryNotSaved && onRetry != null,
      _ => onRetry != null,
    };
    final settings = problem is MakerAiFailed &&
        aiProblemNeedsSettings(problem.problem,
            dailyLimitResetsAt: problem.dailyLimitResetsAt);
    final keep =
        problem is MakerOwnLinesLost && problem.story != null && onKeep != null;
    final showWhere = problem is MakerUnsuitableRequest && onShowWhere != null;
    final showAnyway = problem is MakerUnsuitableAnswer &&
        (problem.story != null || problem.texts != null) &&
        onShowAnyway != null;
    final colors = Theme.of(context).colorScheme;
    return KeyedSubtree(
      key: const ValueKey('writingProblem'),
      child: KritzelThemeScope.of(context).shapes.surface(
            SurfaceKind.note,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const DrawnIcon(KIcons.warning, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(message,
                        key: const ValueKey('writingProblemText'),
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge
                            ?.copyWith(color: colors.onSurface)),
                  ),
                ]),
                if (retry || settings || keep || showWhere || showAnyway)
                  const SizedBox(height: 12),
                Wrap(spacing: 12, runSpacing: 8, children: [
                  if (retry)
                    KritzelButton(
                      key: const ValueKey('writingRetry'),
                      rank: ActionRank.secondary,
                      onPressed: onRetry,
                      icon: KIcons.refresh,
                      label: l10n.aiScanRetry,
                    ),
                  if (showWhere)
                    KritzelButton(
                      key: const ValueKey('writingShowWhere'),
                      rank: ActionRank.secondary,
                      onPressed: onShowWhere,
                      icon: KIcons.search,
                      label: l10n.unsuitableShowWhere,
                    ),
                  if (showAnyway)
                    KritzelButton(
                      key: const ValueKey('writingShowAnyway'),
                      rank: ActionRank.secondary,
                      onPressed: onShowAnyway,
                      label: l10n.unsuitableShowAnyway,
                    ),
                  if (keep)
                    KritzelButton(
                      key: const ValueKey('writingKeepWithout'),
                      rank: ActionRank.secondary,
                      onPressed: onKeep,
                      // Nothing is missing when a line only went to somebody else.
                      label: problem.lost.isEmpty
                          ? l10n.makerKeepAsIs
                          : l10n.makerKeepWithout,
                    ),
                  if (settings)
                    KritzelButton(
                      key: const ValueKey('writingSettings'),
                      rank: ActionRank.secondary,
                      onPressed: () => openWritingAiSettings(context),
                      icon: KIcons.settings,
                      label: l10n.aiScanOpenSettings,
                    ),
                ]),
              ],
            ),
          ),
    );
  }
}

/// Opens the AI settings behind the parent gate (the writing screens' "AI settings").
Future<void> openWritingAiSettings(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  if (!await confirmByParent(context, action: l10n.aiScanSettingsGate) ||
      !context.mounted) {
    return;
  }
  await Navigator.of(context)
      .push(themedRoute<void>((_) => const AiSettingsScreen()));
}

/// The send notice for a story send: text only, the writer's estimate as the upper bound (the
/// first send and its retry and repair) and one send as the lower.
Widget storySendNotice(Future<double?> Function() estimate, Object key) =>
    AiSendNotice.estimated(
      pictures: 0,
      estimateKey: key,
      estimate: () async => switch (await estimate()) {
        final max? => CostEstimate(minUsd: max / 3, maxUsd: max),
        null => null,
      },
    );

/// The switch "Everyone plays" (ADR-0035; plan one-tap-from-anywhere): on the one-tap screen
/// and in the story maker; a choice while creating, never a setting.
Widget everyonePlaysSwitch(BuildContext context,
    {required String key,
    required bool value,
    required ValueChanged<bool> onChanged}) {
  final l10n = AppLocalizations.of(context);
  return SwitchListTile(
    key: ValueKey(key),
    contentPadding: EdgeInsets.zero,
    minTileHeight: 64,
    secondary: const DrawnIcon(KIcons.figures, size: 32),
    title: Text(l10n.everyonePlays),
    subtitle: Text(l10n.everyonePlaysLine),
    value: value,
    onChanged: onChanged,
  );
}

/// The switch "The AI may add more from the library" (plan story-types-b-c): on "One picture,
/// one tap" and in the story maker; a choice while creating, never a setting.
Widget withLibrarySwitch(BuildContext context,
    {required String key,
    required bool value,
    required ValueChanged<bool> onChanged}) {
  final l10n = AppLocalizations.of(context);
  return SwitchListTile(
    key: ValueKey(key),
    contentPadding: EdgeInsets.zero,
    minTileHeight: 64,
    secondary: const DrawnIcon(KIcons.library, size: 32),
    title: Text(l10n.withLibrarySwitch),
    subtitle: Text(l10n.withLibrarySwitchLine),
    value: value,
    onChanged: onChanged,
  );
}
