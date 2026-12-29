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

/// Look → story audience, in the settings (plan look-setting, revision 3; ADR-0031's
/// amendment): after a look was picked under Settings → Look and the story audience does not
/// match, one sheet offers the matching one ("Make the stories for the little ones too?",
/// with the sentence on whom that audience is for) with "Yes" and "Keep". "Yes" writes the
/// audience, through `ai_access`'s [currentAudienceProvider]; "Keep" or closing the sheet
/// changes nothing. The sheet is shown behind the settings' parent gate, so it asks none of
/// its own. In the settings the look never changes the story audience by itself; only the
/// first start sets both ([setAudienceForFirstLook]).
///
/// Once per picked look (remembered once the sheet was answered or closed,
/// `themes.offeredAudienceFor`). Not shown when the audience already matches, for a look
/// without an audience, while the stored audience can't be read or is one this version
/// doesn't know, or where nobody read what was offered before.
Future<void> offerAudienceForLook(BuildContext context, WidgetRef ref) async {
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
  final yes = await _ask(context,
      sheetKey: 'lookOfferAudience',
      question: texts.$1,
      body: texts.$2,
      yes: l10n.yes,
      keep: l10n.lookOfferKeep);
  // noted once the sheet was answered or closed, not when it opened: an app that was closed
  // on the sheet offers again
  notes
      .rememberAudienceOffer(preset.id)
      .catchError((Object e, StackTrace s) => _report(e, s, 'noting an offer'));
  if (!yes) return;
  try {
    await ref.read(currentAudienceProvider.notifier).setAudience(audience);
  } on Object catch (e, s) {
    _report(e, s, 'saving the story audience');
  }
}

/// The story audiences the first start writes only after the parent gate: the ones that open
/// content beyond the default (suspense and conflict, or no limits of the app's own). The
/// little ones' and the kids' are written directly.
const firstStartAudiencesBehindGate = {AiAudience.teen, AiAudience.adult};

/// The first start sets the look and the story audience (owner, 2026-12-29: "at the start the
/// choice chooses looks and audience"): once the family picked the look [preset] on "Who is
/// the app for?", the matching story audience is written, through `ai_access`'s
/// [currentAudienceProvider]. No sheet asks; the question's hint says that the choice sets
/// both.
///
/// - The little ones' and the kids' audience are written directly.
/// - Big kids and teens' and the grown-ups' ([firstStartAudiencesBehindGate]) ask the parent
///   gate first (its question names the audience, with the sentence on whom it is for): the
///   first start is open to anyone holding the device, and these open content. A gate that
///   was left keeps the look as it was tapped and the story audience as it was (the kids' on
///   a new install), and one line says so and where a parent changes it.
/// - Nothing is written when the audience already matches, for a look without an audience,
///   or when the stored audience is one this version doesn't know.
///
/// [preset] is the pick the look's memory still holds as open (`LookMemory.firstStartLook`).
/// It is settled here once the audience was written, the gate was left (with the line) or
/// there was nothing to write; a write that failed says the same line. It stays open while
/// the stored audience can't be read and when the app is closed on the maths question: the
/// next start takes it up again, so a family is never left with the kids' stories without a
/// word.
///
/// "Later" picks no look and never gets here. Afterwards the two are changed separately in
/// the settings (the look under "Look", the audience under "AI").
Future<void> setAudienceForFirstLook(
    BuildContext context, WidgetRef ref, PresetId preset) async {
  final notes = ref.read(lookMemoryProvider.notifier);
  final audiences = ref.read(currentAudienceProvider.notifier);
  void settle() => notes.settleFirstStartLook().catchError(
      (Object e, StackTrace s) => _report(e, s, 'noting the first look'));
  final audience = audienceForLook(preset);
  // a look without an audience, or a look that was changed since (in the settings)
  if (audience == null || ref.read(lookChoiceProvider).preset != preset) {
    return settle();
  }
  final AudienceRules rules;
  try {
    rules = await ref.read(currentAudienceProvider.future);
  } on Object {
    return;
  }
  if (!rules.chosen.isKnown || rules.chosen == audience) return settle();
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  void sayKept() => messenger?.showSnackBar(SnackBar(
      key: const ValueKey('lookFirstStartAudienceKept'),
      // two sentences: longer than a short note stays
      duration: const Duration(seconds: 8),
      content: Text(l10n.lookFirstStartAudienceKept)));
  if (firstStartAudiencesBehindGate.contains(audience)) {
    final texts = _audienceOfferTexts(l10n, audience);
    final allowed = texts != null &&
        await confirmByParent(context, action: texts.$1, detail: texts.$2);
    if (!allowed) {
      sayKept();
      return settle();
    }
  }
  try {
    await audiences.setAudience(audience);
  } on Object catch (e, s) {
    _report(e, s, 'saving the story audience');
    sayKept();
  }
  settle();
}
