// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../core/widgets/parent_gate.dart';
import '../features/ai_access/ai_access.dart'
    show AiAudience, AudienceRules, currentAudienceProvider;
import '../features/themes/themes.dart';

/// Which look goes with which story audience (ADR-0031 with its amendment of 2026-12-27,
/// ADR-0039): one row per pair. The table lives in the composition root because neither
/// module knows the other: `themes` knows no audience, `ai_access` no look. A look or an
/// audience that is not in it (a newer version's, a broken setting) has no partner, so
/// nothing is offered for it.
const lookAudienceTable = <(PresetId, AiAudience)>[
  (PresetId.little, AiAudience.little),
  (PresetId.kids, AiAudience.child),
  (PresetId.teens, AiAudience.teen),
  (PresetId.grown, AiAudience.adult),
];

/// The look that goes with [audience], or null for one the table doesn't know.
PresetId? lookForAudience(AiAudience audience) => lookAudienceTable
    .where((row) => row.$2 == audience)
    .map((row) => row.$1)
    .firstOrNull;

/// The story audience that goes with the look [preset], or null for one the table doesn't
/// know.
AiAudience? audienceForLook(PresetId preset) => lookAudienceTable
    .where((row) => row.$1 == preset)
    .map((row) => row.$2)
    .firstOrNull;

/// The question and the one sentence on whom [audience] is for (the same sentence the AI
/// settings show under that choice).
(String question, String hint)? _audienceOfferTexts(
        AppLocalizations l10n, AiAudience audience) =>
    switch (audience) {
      AiAudience.little => (
          l10n.lookOfferAudienceLittle,
          l10n.audienceLittleHint
        ),
      AiAudience.child => (l10n.lookOfferAudienceChild, l10n.audienceChildHint),
      AiAudience.teen => (l10n.lookOfferAudienceTeen, l10n.audienceTeenHint),
      AiAudience.adult => (l10n.lookOfferAudienceAdult, l10n.audienceAdultHint),
      _ => null,
    };

/// A failed save: the offer goes on, and the error goes where the app's errors go (never
/// logged; architecture §8).
void _report(Object error, StackTrace stack, String what) =>
    FlutterError.reportError(FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'app',
      context: ErrorDescription('while $what'),
    ));

/// One sheet with a question, a sentence and two answers; true when the first was taken.
/// Closing it any other way is the safe answer.
Future<bool> _ask(
  BuildContext context, {
  required String sheetKey,
  required String question,
  required String body,
  required String yes,
  required String keep,
}) async {
  final answer = await showPaperSheet<bool>(
    context,
    builder: (context) => Column(
      key: ValueKey(sheetKey),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
            header: true,
            label: question,
            excludeSemantics: true,
            child: WrittenText(question, size: WrittenSize.title, maxLines: 3)),
        const SizedBox(height: 10),
        Text(body, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 16),
        ActionsRowOrColumn(actions: [
          ActionSpec(
              key: const ValueKey('lookOfferYes'),
              label: yes,
              onPressed: () => Navigator.of(context).pop(true)),
          ActionSpec(
              key: const ValueKey('lookOfferKeep'),
              label: keep,
              rank: ActionRank.secondary,
              onPressed: () => Navigator.of(context).pop(false)),
        ]),
      ],
    ),
  );
  return answer ?? false;
}

/// Story audience → look (plan look-setting, T3): after a parent changed "Who are the stories
/// for?" to [audience], one sheet offers the matching look ("Also change the look?") with
/// "Change" and "Keep". Not shown when the look already matches, when the look was offered
/// for this audience before (remembered, `themes.offeredFor`), for an audience without a look
/// or a look the definitions lack, or where nobody read what was offered before
/// (`lookMemoryProvider` is null: a test, a lab). Shown behind the settings' parent gate, so
/// it asks no gate of its own; it never touches the story audience.
Future<void> offerLookForAudience(
    BuildContext context, WidgetRef ref, AiAudience audience) async {
  final memory = ref.read(lookMemoryProvider);
  final look = lookForAudience(audience);
  if (memory == null || look == null) return;
  if (ref.read(lookChoiceProvider).preset == look) return;
  if (memory.offeredLookFor.contains(audience.id)) return;
  final catalog = ref.read(lookCatalogProvider).value;
  if (catalog == null || !catalog.has(look)) return;
  final l10n = AppLocalizations.of(context);
  final name = catalog
      .presetOrDefault(look)
      .nameFor(Localizations.localeOf(context).languageCode);
  final notes = ref.read(lookMemoryProvider.notifier);
  final change = await _ask(context,
      sheetKey: 'lookOfferLook',
      question: l10n.lookOfferLookTitle,
      body: l10n.lookOfferLookBody(name),
      yes: l10n.lookOfferChange,
      keep: l10n.lookOfferKeep);
  // noted once the sheet was closed, not when it opened: an app that was closed on the
  // sheet offers again
  notes
      .rememberLookOffer(audience.id)
      .catchError((Object e, StackTrace s) => _report(e, s, 'noting an offer'));
  if (!change || !context.mounted) return;
  try {
    await ref
        .read(lookChoiceProvider.notifier)
        .choose(ref.read(lookChoiceProvider).copyWith(preset: look));
  } on Object catch (e, s) {
    _report(e, s, 'saving the look');
  }
}

/// Look → story audience (plan look-setting, revision 3; ADR-0031's amendment): after a look
/// was picked (at the first start or under Settings → Look) and the story audience does not
/// match, one sheet offers the matching one ("Make the stories for the little ones too?",
/// with the sentence on whom that audience is for) with "Yes" and "Keep". "Yes" asks the
/// parent gate unless the sheet is shown behind it ([behindParentGate]: the settings), and
/// only then writes the audience, through `ai_access`'s [currentAudienceProvider]; "Keep",
/// closing the sheet or failing the gate change nothing. So the look never changes the story
/// audience by itself.
///
/// Once per picked look (remembered once the sheet was answered or closed,
/// `themes.offeredAudienceFor`; a "Yes" that ended at the parent gate is not an answer). Not shown when the audience
/// already matches (so never for the kids' look on an install whose audience is still the
/// default), for a look without an audience, while the stored audience can't be read or is one
/// this version doesn't know, or where nobody read what was offered before.
Future<void> offerAudienceForLook(BuildContext context, WidgetRef ref,
    {required bool behindParentGate}) async {
  final memory = ref.read(lookMemoryProvider);
  final preset = ref.read(lookChoiceProvider).preset;
  final audience = audienceForLook(preset);
  if (memory == null || audience == null) return;
  if (memory.offeredAudienceFor.contains(preset.id)) return;
  final AudienceRules rules;
  try {
    rules = await ref.read(currentAudienceProvider.future);
  } on Object {
    return;
  }
  if (!context.mounted) return;
  if (!rules.chosen.isKnown || rules.chosen == audience) return;
  // the look may have changed while the audience was read
  if (ref.read(lookChoiceProvider).preset != preset) return;
  final l10n = AppLocalizations.of(context);
  final texts = _audienceOfferTexts(l10n, audience);
  if (texts == null) return;
  final notes = ref.read(lookMemoryProvider.notifier);
  // noted once the sheet was answered or closed, not when it opened, and not when "Yes"
  // ended at the parent gate (a child tapped it): then the parent is offered it again
  void note() => notes
      .rememberAudienceOffer(preset.id)
      .catchError((Object e, StackTrace s) => _report(e, s, 'noting an offer'));
  final yes = await _ask(context,
      sheetKey: 'lookOfferAudience',
      question: texts.$1,
      body: texts.$2,
      yes: l10n.yes,
      keep: l10n.lookOfferKeep);
  if (!yes) return note();
  if (!context.mounted) return;
  if (!behindParentGate) {
    final allowed =
        await confirmByParent(context, action: l10n.lookOfferAudienceGate);
    if (!allowed || !context.mounted) return;
  }
  note();
  try {
    await ref.read(currentAudienceProvider.notifier).setAudience(audience);
  } on Object catch (e, s) {
    _report(e, s, 'saving the story audience');
  }
}
