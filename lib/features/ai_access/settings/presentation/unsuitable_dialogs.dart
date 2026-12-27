// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';
import '../../safety/safety.dart';
import 'ai_settings_screen.dart';

/// The audience in the language check's sentences ("can't be sent for kids"); an unknown id
/// reads as kids, as the gateway reads it. Grown-ups are not checked and have no name here.
String unsuitableAudienceName(AppLocalizations l10n, String audience) =>
    switch (AiAudience(audience).effective) {
      AiAudience.little => l10n.unsuitableAudienceLittle,
      AiAudience.teen => l10n.unsuitableAudienceTeen,
      _ => l10n.unsuitableAudienceChild,
    };

/// A fix for one place (plan language-check, "Consumers and their fixes"): its [label] and how
/// it opens the screen that already edits that place.
final class InputFix {
  const InputFix(this.label, this.open);

  final String label;
  final Future<void> Function() open;
}

/// How a consumer names a place of the outgoing package: the [place] ("Figure 'Rumpel'",
/// "Scene 2, line 3") and its [fixes] (e.g. "Change the line" and "Remove the line"), none when
/// there is no screen to change it.
typedef UnsuitablePlace = ({String place, List<InputFix> fixes});

/// One finding as the consumers carry it across their domains: a place's kind and ref (opaque to
/// `ai_access`: `AiTextOrigin`'s) and the words found there.
typedef UnsuitableFinding = ({String kind, String? ref, List<String> words});

/// What the family did with the blocked package's dialog.
enum UnsuitableInputChoice {
  /// A place's fix was opened.
  fixed,

  /// Every word was marked as fine: the request may be sent again.
  tryAgain,

  /// Closed without a fix.
  closed,
}

/// The blocked package (plan language-check, Decision 3): "This can't be sent for" the audience
/// and a row per finding with where it is ([placeOf], `ai_access`'s own places first: the extra
/// rules, whose fix opens the AI settings behind the parent gate, and an unlabelled text), its
/// words, its fix and, behind the parent gate, "‘…’ is fine" per word (the device's list). A
/// chosen fix is opened after the dialog closes. No "send anyway".
Future<UnsuitableInputChoice> resolveUnsuitableInput(BuildContext context,
    {required String audience,
    required List<UnsuitableFinding> findings,
    required UnsuitablePlace Function(String kind, String? ref)
        placeOf}) async {
  final l10n = AppLocalizations.of(context);
  final rows = [
    for (final f in findings)
      (
        finding: f,
        place: switch (f.kind) {
          AiTextOrigin.extraRulesKind => (
              place: l10n.unsuitablePlaceExtraRules,
              fixes: [
                InputFix(l10n.unsuitableFixExtraRules,
                    () => _openAiSettings(context)),
              ],
            ),
          AiTextOrigin.unlabelledKind => (
              place: l10n.unsuitablePlaceUnlabelled,
              fixes: const <InputFix>[],
            ),
          _ => placeOf(f.kind, f.ref),
        },
      ),
  ];
  final chosen = await showDialog<Object>(
    context: context,
    builder: (_) => _UnsuitableInputDialog(
        audience: unsuitableAudienceName(l10n, audience), rows: rows),
  );
  if (chosen is InputFix) {
    await chosen.open();
    return UnsuitableInputChoice.fixed;
  }
  return chosen == UnsuitableInputChoice.tryAgain
      ? UnsuitableInputChoice.tryAgain
      : UnsuitableInputChoice.closed;
}

Future<void> _openAiSettings(BuildContext context) async {
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context);
  if (!await confirmByParent(context, action: l10n.aiScanSettingsGate) ||
      !context.mounted) {
    return;
  }
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const AiSettingsScreen()));
}

typedef _Row = ({UnsuitableFinding finding, UnsuitablePlace place});

class _UnsuitableInputDialog extends ConsumerStatefulWidget {
  const _UnsuitableInputDialog({required this.audience, required this.rows});

  final String audience;
  final List<_Row> rows;

  @override
  ConsumerState<_UnsuitableInputDialog> createState() =>
      _UnsuitableInputDialogState();
}

class _UnsuitableInputDialogState
    extends ConsumerState<_UnsuitableInputDialog> {
  final _fine = <String>{};

  bool get _allFine =>
      widget.rows.every((r) => r.finding.words.every((w) => _fine.contains(w)));

  Future<void> _markFine(String word) async {
    final l10n = AppLocalizations.of(context);
    if (!await confirmByParent(context,
            action: l10n.unsuitableWordFineGate(word)) ||
        !mounted) {
      return;
    }
    await ref.read(fineWordsProvider).add(word);
    ref.invalidate(fineWordListProvider);
    if (mounted) setState(() => _fine.add(word));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AlertDialog(
      key: const ValueKey('unsuitableInput'),
      scrollable: true,
      title: Text(l10n.unsuitableInputTitle(widget.audience)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.unsuitableInputIntro),
          const SizedBox(height: 12),
          for (final (i, row) in widget.rows.indexed)
            Card(
              key: ValueKey('unsuitableRow-$i'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row.place.place,
                        key: ValueKey('unsuitablePlace-$i'),
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(l10n.unsuitableWords(row.finding.words.join(', ')),
                        key: ValueKey('unsuitableWords-$i')),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final (j, fix) in row.place.fixes.indexed)
                        FilledButton.tonal(
                          key: ValueKey('unsuitableFix-$i-$j'),
                          style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48)),
                          onPressed: () => Navigator.of(context).pop(fix),
                          child: Text(fix.label),
                        ),
                      for (final word in row.finding.words)
                        _fine.contains(word)
                            ? Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                child: Text(
                                    '“$word”: ${l10n.unsuitableWordMarkedFine}',
                                    key: ValueKey('unsuitableFine-$i-$word')),
                              )
                            : TextButton(
                                key: ValueKey('unsuitableMarkFine-$i-$word'),
                                style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 48)),
                                onPressed: () => _markFine(word),
                                child: Text(l10n.unsuitableWordFine(word)),
                              ),
                    ]),
                  ],
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('unsuitableClose'),
          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () =>
              Navigator.of(context).pop(UnsuitableInputChoice.closed),
          child: Text(l10n.unsuitableClose),
        ),
        if (_allFine)
          FilledButton(
            key: const ValueKey('unsuitableTryAgain'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () =>
                Navigator.of(context).pop(UnsuitableInputChoice.tryAgain),
            child: Text(l10n.unsuitableTryAgain),
          ),
      ],
    );
  }
}

/// The parent gate before a kept answer the word check flagged is shown ("Show anyway", plan
/// language-check, Decision 4); true when a parent passed it.
Future<bool> confirmShowAnyway(BuildContext context) => confirmByParent(context,
    action: AppLocalizations.of(context).unsuitableShowAnywayGate);

/// What the family did with an answer the word check flagged twice.
enum UnsuitableAnswerChoice {
  /// Send the request again.
  tryAgain,

  /// A parent passed the gate: show the kept answer.
  showAnyway,

  /// Closed.
  closed,
}

/// The flagged answer (plan language-check, Decision 4): "The AI's answer isn't suitable for" the
/// audience with its [words], "Try again" and, when the consumer kept an answer to show
/// ([canShow]), "Show anyway" behind the parent gate: the consumer continues with the kept
/// answer as if it had succeeded, so no paid request is repeated and nothing is dropped.
Future<UnsuitableAnswerChoice> resolveUnsuitable(BuildContext context,
    {required String audience,
    required List<String> words,
    bool canShow = true}) async {
  final l10n = AppLocalizations.of(context);
  final choice = await showDialog<UnsuitableAnswerChoice>(
    context: context,
    builder: (dialog) => AlertDialog(
      key: const ValueKey('unsuitableAnswer'),
      scrollable: true,
      title: Text(
          l10n.unsuitableAnswerTitle(unsuitableAudienceName(l10n, audience))),
      content: Text(l10n.unsuitableAnswerText(words.join(', '))),
      actions: [
        TextButton(
          key: const ValueKey('unsuitableClose'),
          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () =>
              Navigator.of(dialog).pop(UnsuitableAnswerChoice.closed),
          child: Text(l10n.unsuitableClose),
        ),
        if (canShow)
          OutlinedButton(
            key: const ValueKey('unsuitableShowAnyway'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () =>
                Navigator.of(dialog).pop(UnsuitableAnswerChoice.showAnyway),
            child: Text(l10n.unsuitableShowAnyway),
          ),
        FilledButton(
          key: const ValueKey('unsuitableRetry'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () =>
              Navigator.of(dialog).pop(UnsuitableAnswerChoice.tryAgain),
          child: Text(l10n.unsuitableTryAgain),
        ),
      ],
    ),
  );
  if (choice != UnsuitableAnswerChoice.showAnyway) {
    return choice ?? UnsuitableAnswerChoice.closed;
  }
  if (!context.mounted ||
      !await confirmByParent(context, action: l10n.unsuitableShowAnywayGate)) {
    return UnsuitableAnswerChoice.closed;
  }
  return UnsuitableAnswerChoice.showAnyway;
}
