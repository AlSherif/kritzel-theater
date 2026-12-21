// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/app_overrides.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/library_story.dart';
import 'support/quiet_hints.dart';

/// Versions and "Translate this story" (plan versions-and-translation) on a device, with a
/// fake gateway behind the real translator (nothing leaves the device): a stored German story
/// with the fox → "Make a new story from this" (version 2, done) → "Translate into English"
/// from its card's menu (the screen, the send) → the English draft in the review, played in
/// English → back in the Stories tab one card with "Version 3" and both languages, and the
/// versions sheet with the three versions. In the German app an English story is translated
/// into German. Screenshots `story-versions-en`, `story-translate-de`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  /// The world's libraries with [gateway] (it answers the translator).
  Future<void> startApp(
      WidgetTester tester, LibraryStoryWorld w, AiGateway gateway) async {
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        drawingLibraryProvider.overrideWithValue(w.library),
        stageSetLibraryProvider.overrideWithValue(w.stageSets),
        storyLibraryProvider.overrideWithValue(w.stories),
        aiGatewayProvider.overrideWithValue(gateway),
        aiAccountConnectedProvider.overrideWith((ref) async => true),
        ...appOverrides(),
      ],
      child: const KritzelTheaterApp(),
    ));
    await tester.pumpAndSettle();
  }

  Story foxStory(LibraryStoryWorld w, String id, String language) => Story(
        id: StoryId(id),
        title: language == 'de' ? 'Der Fuchs im Garten' : 'The fox at home',
        language: language,
        createdAt: DateTime.utc(2026, 12, 20),
        updatedAt: DateTime.utc(2026, 12, 20),
        sources: [DrawingRef(w.room.id.value)],
        content: ScriptedStory(StoryScript(
          cast: [
            CastMember(
                id: const RoleId('fuchs'),
                name: language == 'de' ? 'Fuchs' : 'Fox',
                figure: FigureRef(w.fox.id.value)),
          ],
          scenes: [
            Scene(
              id: 'one',
              onStage: const [
                Placement(role: RoleId('fuchs'), at: StagePoint(0.5, 0.9)),
              ],
              timeline: [
                SayStep(
                    const Narrator(),
                    language == 'de'
                        ? 'Der Fuchs spielt im Garten.'
                        : 'The fox plays at home.'),
                SayStep(const RoleSpeaker(RoleId('fuchs')),
                    language == 'de' ? 'Hallo!' : 'Hello!'),
              ],
            ),
          ],
        )),
      );

  testWidgets(
      'a new version and its translation share one card; the translation '
      'plays in English', (tester) async {
    final w = LibraryStoryWorld();
    await w.seed(tester);
    await tester.runAsync(() => w.stories.save(foxStory(w, 'garten', 'de')));
    final gateway = _TranslationGateway();
    await binding.convertFlutterSurfaceToImage();
    await startApp(tester, w, gateway);
    await w.tapKey(tester, 'library');
    await w.tapKey(tester, 'libraryTab-stories');

    // Version 2: "Make a new story from this", done.
    await w.tapKey(tester, 'storyMenu-garten');
    await w.tapKey(tester, 'makeNewFromStory-garten');
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
    await w.tapKey(tester, 'reviewDone');
    final second = (await w.stories.stories())
        .singleWhere((s) => s.id.value != 'garten')
        .id
        .value;
    expect(find.byKey(ValueKey('story-$second')), findsOneWidget);
    expect(find.byKey(const ValueKey('story-garten')), findsNothing);

    // Translate version 2 into English from its card's menu.
    await w.tapKey(tester, 'storyMenu-$second');
    expect(find.text('Translate into English'), findsOneWidget);
    await w.tapKey(tester, 'translateStory-$second');
    expect(find.byKey(const ValueKey('translateStory')), findsOneWidget);
    await w.tapKey(tester, 'translateStart');
    await w.waitFor(tester, find.byKey(const ValueKey('storyReview')));
    await w.settle(tester);
    expect(gateway.translations, 1);
    final all = await w.stories.stories();
    expect(all, hasLength(3));
    final translation = all.singleWhere((s) => s.language == 'en');
    expect(translation.basedOn, StoryId(second));
    expect(translation.isDraft, isTrue);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('reviewRole-fuchs')),
            matching: find.text('Fox')),
        findsOneWidget,
        reason: 'the role name');

    // The translation plays in English.
    await w.tapKey(tester, 'reviewPlay', settled: false);
    await w.waitFor(tester, find.byType(TheaterScreen));
    expect(tester.widget<TheaterScreen>(find.byType(TheaterScreen)).language,
        startsWith('en'));
    await w.waitFor(tester, find.byKey(const ValueKey('close')));
    await tester.tap(find.byKey(const ValueKey('close')));
    await w.settle(tester);
    await w.tapKey(tester, 'reviewDone');

    // One card for the chain: version 3, both languages, three versions.
    final id = translation.id.value;
    expect(find.byKey(ValueKey('story-$id')), findsOneWidget);
    expect(find.byKey(ValueKey('story-$second')), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(ValueKey('storyVersions-$id')),
            matching: find.text('Version 3')),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(ValueKey('storyLanguages-$id')),
            matching: find.text('EN · DE')),
        findsOneWidget);
    await binding.takeScreenshot('story-versions-en');
    await w.tapKey(tester, 'storyVersions-$id');
    for (final story in all) {
      expect(find.byKey(ValueKey('storyVersion-${story.id.value}')),
          findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('in the German app an English story is translated into German',
      (tester) async {
    final w = LibraryStoryWorld();
    await w.seed(tester);
    tester.platformDispatcher.localesTestValue = [const Locale('de')];
    await tester.runAsync(() => w.stories.save(foxStory(w, 'home', 'en')));
    final gateway = _TranslationGateway();
    await binding.convertFlutterSurfaceToImage();
    await startApp(tester, w, gateway);
    await w.tapKey(tester, 'library');
    await w.tapKey(tester, 'libraryTab-stories');
    await w.tapKey(tester, 'storyMenu-home');
    expect(find.text('Ins Deutsche übersetzen'), findsOneWidget);
    await w.tapKey(tester, 'translateStory-home');
    await binding.takeScreenshot('story-translate-de');
    await w.tapKey(tester, 'translateStart');
    await w.waitFor(tester, find.byKey(const ValueKey('storyReview')));
    await w.settle(tester);
    final translation =
        (await w.stories.stories()).singleWhere((s) => s.id.value != 'home');
    expect((translation.language, translation.basedOn),
        ('de', const StoryId('home')));
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('reviewRole-fuchs')),
            matching: find.text('Fuchs')),
        findsOneWidget,
        reason: 'the role name');
    expect(tester.takeException(), isNull);
  });
}

/// Answers the translator: every text by a small dictionary (names) or marked with the target
/// language; the title too. Other requests are not expected.
class _TranslationGateway implements AiGateway {
  var translations = 0;

  static const _names = {
    ('de', 'en'): {'Fuchs': 'Fox'},
    ('en', 'de'): {'Fox': 'Fuchs'},
  };

  @override
  Future<CostEstimate?> estimate(AiRequest request) async =>
      const CostEstimate(minUsd: 0.0005, maxUsd: 0.001);

  @override
  Future<AiResult> complete(AiRequest request) async {
    expect(request.schemaName, 'translation');
    translations++;
    final input =
        jsonDecode(request.parts.whereType<AiText>().map((t) => t.text).join())
            as Map<String, Object?>;
    final from = input['from']! as String, to = input['to']! as String;
    final names = _names[(from, to)]!;
    String translate(String text) => names[text] ?? '$text [$to]';
    return AiResult(
      json: {
        'title': translate((input['title']! as Map)['text']! as String),
        'texts': [
          for (final t
              in (input['texts']! as List).cast<Map<String, Object?>>())
            {'id': t['id'], 'text': translate(t['text']! as String)},
        ],
      },
      model: 'fake/story',
      usage:
          const AiUsage(inputTokens: 500, outputTokens: 300, costUsd: 0.0005),
    );
  }
}
