// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/look_offer.dart';
import 'package:kritzel_theater/app/look_settings_screen.dart';
import 'package:kritzel_theater/app/settings_screen.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_connection.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/look.dart';
import '../support/look_app.dart';
import '../support/media.dart';
import '../support/parent_gate.dart';
import '../support/finding.dart';

class _Disconnected extends AiConnectionNotifier {
  @override
  Future<AiConnectionState> build() async => const AiDisconnected();
}

/// The look and the story audience are two settings (ADR-0031 with its amendments, ADR-0039).
/// The first start sets both (owner, 2026-12-29): the picked look's story audience is
/// written, for big kids and teens and for grown-ups only after the parent gate. In the
/// settings the shell offers the partner of the one that was changed (plan look-setting, T3
/// and revision 3): after a look was picked the matching story audience, written only after
/// "Yes"; after the story audience was changed the matching look. Each offer once; in the
/// settings the look never writes the story audience by itself.
void main() {
  const audienceKey = 'ai_access.audience';
  const asked = LookMemory(firstStartAsked: true);
  const done = LookMemory(firstStartAsked: true, firstStartDone: true);
  final l10n = lookupAppLocalizations(const Locale('en'));

  final offerAudience = find.byKey(const ValueKey('lookOfferAudience'));
  final offerLook = find.byKey(const ValueKey('lookOfferLook'));
  final yes = find.byKey(const ValueKey('lookOfferYes'));
  final keep = find.byKey(const ValueKey('lookOfferKeep'));
  Finder card(String id) => find.byKey(ValueKey('lookPreset-$id'));

  Future<String?> storedAudience() async =>
      (await SharedPreferences.getInstance()).getString(audienceKey);

  /// The app as the shell builds it, with the look's memory [memory] (null: nobody read it)
  /// and the stored story audience [audience] (null: the default, kids).
  Future<MemoryLookStore> pumpApp(
    WidgetTester tester, {
    LookMemory? memory = done,
    String? audience,
    LookChoice choice = LookChoice.defaults,
    Size size = const Size(390, 844),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(
        {if (audience != null) audienceKey: audience});
    for (final channel in [
      SystemChannels.platform,
      const MethodChannel('flutter_tts')
    ]) {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));
    }
    final store =
        MemoryLookStore(choice: choice, memory: memory ?? LookMemory.fresh);
    await tester.pumpWidget(ProviderScope(
      // a test may start the app again: a new app each time
      key: UniqueKey(),
      overrides: [
        initialLookChoiceProvider.overrideWithValue(choice),
        initialLookMemoryProvider.overrideWithValue(memory),
        lookChoiceStoreProvider.overrideWithValue(store),
        lookMemoryStoreProvider.overrideWithValue(store),
        lookCatalogProvider.overrideWith((ref) => testCatalog),
        iconLibraryProvider.overrideWith((ref) => testIcons),
        soundMapProvider.overrideWith((ref) => testSounds),
        aiConnectionProvider.overrideWith(_Disconnected.new),
      ],
      child: const KritzelTheaterApp(),
    ));
    await tester.pumpAndSettle();
    return store;
  }

  PresetId lookNow(WidgetTester tester) =>
      // the family's look: the home screen's, under the parents' area's own look
      KritzelThemeScope.of(
              tester.element(find.byType(Scaffold, skipOffstage: false).first))
          .preset
          .id;

  Future<void> tapShown(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await passParentGate(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
  }

  /// Settings → Look → [id] → back to the hub.
  Future<void> pickLookInSettings(WidgetTester tester, String id) async {
    await tapShown(tester, find.byKey(const ValueKey('settingsLook')));
    expect(find.byType(LookSettingsScreen), findsOneWidget);
    await tapShown(tester, card(id));
    // nothing is offered in the middle of choosing
    expect(offerAudience, findsNothing);
    await tester.tap(backMark());
    await tester.pumpAndSettle();
  }

  /// Settings → AI → "Who are the stories for?" [id] → back to the hub.
  Future<void> pickAudienceInSettings(WidgetTester tester, String id) async {
    await tapShown(tester, find.byKey(const ValueKey('settingsAi')));
    await tapShown(tester, find.byKey(ValueKey('aiAudience-$id')));
    // nothing covers the AI settings while the parent is in them
    expect(offerLook, findsNothing);
    await tester.tap(backMark());
    await tester.pumpAndSettle();
  }

  test('the table: one look per story audience, none for what it doesn\'t know',
      () {
    expect(lookAudienceTable, hasLength(4));
    for (final (look, audience) in [
      (PresetId.little, AiAudience.little),
      (PresetId.kids, AiAudience.child),
      (PresetId.teens, AiAudience.teen),
      (PresetId.grown, AiAudience.adult),
    ]) {
      expect(lookForAudience(audience), look);
      expect(audienceForLook(look), audience);
    }
    // every audience and every bundled look has its partner
    expect(AiAudience.known.map(lookForAudience), everyElement(isNotNull));
    expect(testCatalog.presets.map((p) => audienceForLook(p.id)),
        everyElement(isNotNull));
    expect(lookForAudience(const AiAudience('elders')), isNull);
    expect(lookForAudience(AudienceRules.unread.chosen), isNull);
    expect(audienceForLook(const PresetId('pirates')), isNull);
  });

  group('the first start', () {
    testWidgets(
        'is shown once, before home, and not where nobody read the '
        'memory', (tester) async {
      await pumpApp(tester, memory: null);
      expect(find.byType(LookFirstStart), findsNothing);
      expect(find.byKey(const ValueKey('homePlayStory')), findsOneWidget);

      await pumpApp(tester, memory: done);
      expect(find.byType(LookFirstStart), findsNothing);

      await pumpApp(tester, memory: LookMemory.fresh);
      expect(find.byType(LookFirstStart), findsNothing);

      final store = await pumpApp(tester, memory: asked);
      expect(find.byType(LookFirstStart), findsOneWidget);
      expect(find.byKey(const ValueKey('homePlayStory')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('lookFirstStartLater')));
      await tester.pumpAndSettle();
      expect(find.byType(LookFirstStart), findsNothing);
      expect(find.byKey(const ValueKey('homePlayStory')), findsOneWidget);
      expect(lookNow(tester), PresetId.kids);
      expect(store.memory.firstStartDone, isTrue);
      // "Later" picked no look: nothing is asked, offered or written
      expect(offerAudience, findsNothing);
      expect(find.byType(ParentGateDialog), findsNothing);
      expect(await storedAudience(), isNull);
    });

    final gate = find.byType(ParentGateDialog);
    final kept = find.byKey(const ValueKey('lookFirstStartAudienceKept'));
    Finder inGate(String text) =>
        find.descendant(of: gate, matching: saying(text));

    testWidgets(
        'the kids\' look sets the kids\' stories: nothing to write on a new '
        'install, written directly over another audience', (tester) async {
      final store = await pumpApp(tester, memory: asked);
      await tester.tap(card('kids'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('homePlayStory')), findsOneWidget);
      expect(offerAudience, findsNothing);
      expect(gate, findsNothing);
      // the default already
      expect(await storedAudience(), isNull);
      expect(store.memory.offeredAudienceFor, isEmpty);

      await pumpApp(tester, memory: asked, audience: 'teen');
      await tester.tap(card('kids'));
      await tester.pumpAndSettle();
      expect(offerAudience, findsNothing);
      expect(gate, findsNothing);
      // the default is stored as no entry
      expect(await storedAudience(), isNull);
      expect(lookNow(tester), PresetId.kids);
    });

    testWidgets(
        'the little ones\' look sets their stories directly: no sheet, no '
        'parent gate', (tester) async {
      final store = await pumpApp(tester, memory: asked);
      await tester.tap(card('little'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('homePlayStory')), findsOneWidget);
      expect(lookNow(tester), PresetId.little);
      expect(offerAudience, findsNothing);
      expect(gate, findsNothing);
      expect(kept, findsNothing);
      expect(await storedAudience(), 'little');
      // nothing was offered, so the settings' offers are all still to come
      expect(store.memory.offeredAudienceFor, isEmpty);
      expect(store.memory.firstStartDone, isTrue);
    });

    for (final (id, audience, question, hint) in [
      ('teens', 'teen', l10n.lookOfferAudienceTeen, l10n.audienceTeenHint),
      ('grown', 'adult', l10n.lookOfferAudienceAdult, l10n.audienceAdultHint),
    ]) {
      testWidgets(
          'picking "$id" sets its story audience only after the parent gate, '
          'without a sheet', (tester) async {
        await pumpApp(tester, memory: asked);
        await tester.tap(card(id));
        await tester.pumpAndSettle();
        // home, in the picked look, with the maths question on top; nothing written yet
        expect(find.byKey(const ValueKey('homePlayStory')), findsOneWidget);
        expect(lookNow(tester).id, id);
        expect(offerAudience, findsNothing);
        expect(gate, findsOneWidget);
        expect(inGate(question), findsOneWidget);
        expect(inGate(hint), findsOneWidget);
        expect(await storedAudience(), isNull);
        // a wrong answer writes nothing
        await answerParentGate(
            tester, parentGateOf(tester).question.answer + 1);
        await tester.pumpAndSettle();
        expect(await storedAudience(), isNull);

        await passParentGate(tester);
        expect(gate, findsNothing);
        expect(await storedAudience(), audience);
        expect(kept, findsNothing);
        expect(offerAudience, findsNothing);
        // the look is what was picked
        expect(lookNow(tester).id, id);
      });

      testWidgets(
          'a parent gate left for "$id" keeps the look and the stories as '
          'they were, and says so', (tester) async {
        final store = await pumpApp(tester, memory: asked);
        await tester.tap(card(id));
        await tester.pumpAndSettle();
        expect(gate, findsOneWidget);
        // the way back leaves the gate
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(gate, findsNothing);
        expect(await storedAudience(), isNull);
        expect(lookNow(tester).id, id);
        expect(kept, findsOneWidget);
        expect(saying(l10n.lookFirstStartAudienceKept), findsOneWidget);
        expect(find.byKey(const ValueKey('homePlayStory')), findsOneWidget);
        // the question is answered all the same: the next start asks nothing
        expect(store.memory.firstStartDone, isTrue);
        expect(store.memory.offeredAudienceFor, isEmpty);
      });
    }

    testWidgets(
        'after a gate that was left, a parent finds the audience in the '
        'settings: offered there for the look, without a second gate',
        (tester) async {
      final store = await pumpApp(tester, memory: asked);
      await tester.tap(card('teens'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(await storedAudience(), isNull);
      // the note at the top edge is gone before the parent goes on: a tap takes it away
      await tester.tap(find.byKey(const ValueKey('lookNote')));
      await tester.pumpAndSettle();
      await openSettings(tester);
      await pickLookInSettings(tester, 'kids');
      expect(offerAudience, findsNothing);
      await tapShown(tester, find.byKey(const ValueKey('settingsLook')));
      await tapShown(tester, find.byKey(const ValueKey('lookPreset-teens')));
      await tester.tap(backMark());
      await tester.pumpAndSettle();
      expect(offerAudience, findsOneWidget);
      await tester.tap(yes);
      await tester.pumpAndSettle();
      expect(gate, findsNothing);
      expect(await storedAudience(), 'teen');
      expect(store.memory.offeredAudienceFor, {'teens'});
    });

    testWidgets(
        'a look whose story audience is already chosen asks and writes '
        'nothing', (tester) async {
      for (final (id, audience) in [('teens', 'teen'), ('grown', 'adult')]) {
        await pumpApp(tester, memory: asked, audience: audience);
        await tester.tap(card(id));
        await tester.pumpAndSettle();
        expect(gate, findsNothing);
        expect(offerAudience, findsNothing);
        expect(await storedAudience(), audience);
      }
    });

    testWidgets(
        'a stored story audience this version doesn\'t know is left '
        'alone', (tester) async {
      for (final id in ['grown', 'little']) {
        await pumpApp(tester, memory: asked, audience: 'elders');
        await tester.tap(card(id));
        await tester.pumpAndSettle();
        expect(gate, findsNothing);
        expect(offerAudience, findsNothing);
        expect(await storedAudience(), 'elders');
      }
    });

    testWidgets(
        'an app closed on the maths question asks it again at the next start; '
        'once answered or left, never again', (tester) async {
      var store = await pumpApp(tester, memory: asked);
      await tester.tap(card('grown'));
      await tester.pumpAndSettle();
      expect(gate, findsOneWidget);
      // the pick stays noted while the question is open
      expect(store.memory.firstStartLook, 'grown');
      expect(store.memory.firstStartDone, isTrue);

      // the app is gone; the next start reads what was stored
      store = await pumpApp(tester, memory: store.memory, choice: store.choice);
      expect(find.byType(LookFirstStart), findsNothing);
      expect(lookNow(tester), PresetId.grown);
      expect(gate, findsOneWidget);
      expect(inGate(l10n.lookOfferAudienceAdult), findsOneWidget);
      expect(await storedAudience(), isNull);
      await passParentGate(tester);
      expect(await storedAudience(), 'adult');
      expect(store.memory.firstStartLook, isNull);

      // settled: the start after that asks nothing
      store = await pumpApp(tester,
          memory: store.memory, choice: store.choice, audience: 'adult');
      expect(gate, findsNothing);
      expect(kept, findsNothing);

      // a gate that was left is settled too
      store = await pumpApp(tester, memory: asked);
      await tester.tap(card('teens'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(kept, findsOneWidget);
      expect(store.memory.firstStartLook, isNull);
      store = await pumpApp(tester, memory: store.memory, choice: store.choice);
      expect(gate, findsNothing);
      expect(await storedAudience(), isNull);
    });

    testWidgets('the directly set audiences and "Later" leave nothing open',
        (tester) async {
      for (final id in ['little', 'kids']) {
        final store = await pumpApp(tester, memory: asked);
        await tester.tap(card(id));
        await tester.pumpAndSettle();
        expect(store.memory.firstStartLook, isNull, reason: id);
      }
      final store = await pumpApp(tester, memory: asked);
      await tester.tap(find.byKey(const ValueKey('lookFirstStartLater')));
      await tester.pumpAndSettle();
      expect(store.memory.firstStartLook, isNull);
      expect(store.memories.where((m) => m.firstStartLook != null), isEmpty);
    });

    test('only the audiences that open content wait for the parent gate', () {
      expect(
          firstStartAudiencesBehindGate, {AiAudience.teen, AiAudience.adult});
    });
  });

  group('Settings → Look', () {
    testWidgets('the hub lists "Look" first, after the language',
        (tester) async {
      await pumpApp(tester);
      await openSettings(tester);
      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
      expect(top('settingsLanguage'), lessThan(top('settingsLook')));
      expect(top('settingsLook'), lessThan(top('settingsStage')));
      expect(saying(l10n.settingsLook), findsOneWidget);
      expect(saying(l10n.settingsLookHint), findsOneWidget);
      expect(tester.getSize(find.byKey(const ValueKey('settingsLook'))).height,
          greaterThanOrEqualTo(72));
    });

    testWidgets(
        'a changed look offers its story audience back on the hub, '
        'without a second gate, once per look', (tester) async {
      final store = await pumpApp(tester);
      await openSettings(tester);
      await pickLookInSettings(tester, 'teens');
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(lookNow(tester), PresetId.teens);
      expect(find.bySemanticsLabel(l10n.lookOfferAudienceTeen), findsOneWidget);
      expect(await storedAudience(), isNull);
      await tester.tap(yes);
      await tester.pumpAndSettle();
      // behind the settings' gate already: written at once, no maths question
      expect(find.byType(ParentGateDialog), findsNothing);
      expect(await storedAudience(), 'teen');
      // the audience's change offers no look: it matches
      expect(offerLook, findsNothing);

      // another look: its audience is offered; "Keep" leaves the stories as they are
      await pickLookInSettings(tester, 'little');
      expect(
          find.bySemanticsLabel(l10n.lookOfferAudienceLittle), findsOneWidget);
      await tester.tap(keep);
      await tester.pumpAndSettle();
      expect(await storedAudience(), 'teen');
      expect(lookNow(tester), PresetId.little);

      // back to a look that was offered before: no sheet again
      await pickLookInSettings(tester, 'grown');
      await tester.tap(keep);
      await tester.pumpAndSettle();
      await pickLookInSettings(tester, 'little');
      expect(offerAudience, findsNothing);
      expect(store.memory.offeredAudienceFor, {'teens', 'little', 'grown'});
      expect(await storedAudience(), 'teen');
    });

    testWidgets('a look left as it was offers nothing', (tester) async {
      await pumpApp(tester, audience: 'adult');
      await openSettings(tester);
      await tapShown(tester, find.byKey(const ValueKey('settingsLook')));
      await tapShown(tester, find.byKey(const ValueKey('lookSounds')));
      await tapShown(tester, find.byKey(const ValueKey('lookLessMotion')));
      await tester.tap(backMark());
      await tester.pumpAndSettle();
      expect(offerAudience, findsNothing);
      expect(await storedAudience(), 'adult');
    });

    testWidgets('no look change writes the story audience by itself',
        (tester) async {
      // every look, the pencil choices and the switches, with a story audience that matches
      // none of the picks' partners at the time and every offer made before
      final store = await pumpApp(tester,
          audience: 'adult',
          memory: const LookMemory(
              firstStartAsked: true,
              firstStartDone: true,
              offeredAudienceFor: {'little', 'kids', 'teens', 'grown'}));
      await openSettings(tester);
      for (final id in ['little', 'teens', 'grown', 'kids', 'grown']) {
        await pickLookInSettings(tester, id);
        expect(offerAudience, findsNothing);
        expect(lookNow(tester).id, id);
        expect(await storedAudience(), 'adult');
      }
      await tapShown(tester, find.byKey(const ValueKey('settingsLook')));
      for (final key in [
        'lookPencil-line',
        'lookPencil-shaded',
        'lookPencil-byContent',
        'lookPencil-random',
        'lookLessMotion',
        'lookSounds'
      ]) {
        await tapShown(tester, find.byKey(ValueKey(key)));
        expect(await storedAudience(), 'adult');
      }
      expect(store.choices.length, greaterThanOrEqualTo(11));
      // and with an audience that matches none: nothing is written without "Yes"
      await pumpApp(tester, audience: 'little');
      await openSettings(tester);
      for (final id in ['teens', 'grown', 'kids']) {
        await pickLookInSettings(tester, id);
        expect(offerAudience, findsOneWidget);
        expect(await storedAudience(), 'little');
        await tester.tap(keep);
        await tester.pumpAndSettle();
        expect(await storedAudience(), 'little');
      }
    });
  });

  group('after the story audience was changed', () {
    testWidgets(
        'the matching look is offered back on the hub: "Change" takes '
        'it, the audience stays', (tester) async {
      final store = await pumpApp(tester);
      await openSettings(tester);
      await pickAudienceInSettings(tester, 'teen');
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(offerLook, findsOneWidget);
      expect(find.bySemanticsLabel(l10n.lookOfferLookTitle), findsOneWidget);
      expect(saying(l10n.lookOfferLookBody('For big kids and teens')),
          findsOneWidget);
      expect(lookNow(tester), PresetId.kids);
      await tester.tap(yes);
      await tester.pumpAndSettle();
      expect(offerLook, findsNothing);
      expect(lookNow(tester), PresetId.teens);
      expect(store.choice.preset, PresetId.teens);
      expect(await storedAudience(), 'teen');
      expect(store.memory.offeredLookFor, {'teen'});
      // taking the look offers no audience: it matches
      expect(offerAudience, findsNothing);
    });

    testWidgets(
        '"Keep" keeps the look; each audience is offered once; a look '
        'that matches is not offered', (tester) async {
      final store = await pumpApp(tester);
      await openSettings(tester);
      await pickAudienceInSettings(tester, 'little');
      expect(saying(l10n.lookOfferLookBody('For the little ones')),
          findsOneWidget);
      await tester.tap(keep);
      await tester.pumpAndSettle();
      expect(lookNow(tester), PresetId.kids);
      expect(await storedAudience(), 'little');

      // back to kids: the look matches, nothing to offer
      await pickAudienceInSettings(tester, 'child');
      expect(offerLook, findsNothing);
      // the little ones again: offered before
      await pickAudienceInSettings(tester, 'little');
      expect(offerLook, findsNothing);
      // grown-ups: a new audience, offered
      await pickAudienceInSettings(tester, 'adult');
      expect(saying(l10n.lookOfferLookBody('For grown-ups')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(offerLook, findsNothing);
      expect(lookNow(tester), PresetId.kids);
      expect(store.choices, isEmpty);
      expect(store.memory.offeredLookFor, {'little', 'adult'});
      expect(await storedAudience(), 'adult');
    });

    testWidgets('trying several audiences offers the look of the last one',
        (tester) async {
      await pumpApp(tester);
      await openSettings(tester);
      await tapShown(tester, find.byKey(const ValueKey('settingsAi')));
      await tapShown(tester, find.byKey(const ValueKey('aiAudience-little')));
      await tapShown(tester, find.byKey(const ValueKey('aiAudience-adult')));
      await tester.tap(backMark());
      await tester.pumpAndSettle();
      expect(saying(l10n.lookOfferLookBody('For grown-ups')), findsOneWidget);
      await tester.tap(keep);
      await tester.pumpAndSettle();
      expect(offerLook, findsNothing);
    });

    testWidgets('an audience tried and set back offers nothing',
        (tester) async {
      final store = await pumpApp(tester,
          audience: 'child', choice: const LookChoice(preset: PresetId.grown));
      await openSettings(tester);
      await tapShown(tester, find.byKey(const ValueKey('settingsAi')));
      await tapShown(tester, find.byKey(const ValueKey('aiAudience-teen')));
      await tapShown(tester, find.byKey(const ValueKey('aiAudience-child')));
      await tester.tap(backMark());
      await tester.pumpAndSettle();
      expect(offerLook, findsNothing);
      expect(store.memory.offeredLookFor, isEmpty);
    });

    testWidgets('where nobody read the memory nothing is offered either way',
        (tester) async {
      await pumpApp(tester, memory: null);
      await openSettings(tester);
      await pickAudienceInSettings(tester, 'teen');
      expect(offerLook, findsNothing);
      await pickLookInSettings(tester, 'grown');
      expect(offerAudience, findsNothing);
      expect(await storedAudience(), 'teen');
    });
  });

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(1024, 1366), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    testWidgets(
        'both sheets fit and their answers can be taken ($label, de, '
        'text scale 2.0)', (tester) async {
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final de = lookupAppLocalizations(const Locale('de'));
      await pumpApp(tester, size: size);
      await openSettings(tester);
      await pickLookInSettings(tester, 'little');
      expect(find.bySemanticsLabel(de.lookOfferAudienceLittle), findsOneWidget);
      expect(saying(de.audienceLittleHint), findsOneWidget);
      for (final action in [yes, keep]) {
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        expect(action.hitTestable(), findsOneWidget);
        expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);
      await tester.tap(keep);
      await tester.pumpAndSettle();
      await pickAudienceInSettings(tester, 'adult');
      expect(find.bySemanticsLabel(de.lookOfferLookTitle), findsOneWidget);
      await tester.ensureVisible(yes);
      await tester.pumpAndSettle();
      await tester.tap(yes);
      await tester.pumpAndSettle();
      expect(lookNow(tester), PresetId.grown);
      expect(tester.takeException(), isNull);
    });
  }
}
