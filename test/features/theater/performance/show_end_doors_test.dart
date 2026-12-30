// SPDX-License-Identifier: AGPL-3.0-or-later

// The end of a stored story's show (plan made-together, T2): "Edit" and "Made together"
// beside "Play again", through the doors the app shell wires; each closes the theater and
// opens its screen where the show was started. A draft's show and an unwired app have none.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../stories/library/stories_tab_test.dart' show LanguageVoice;

Story _story() => Story(
      id: const StoryId('s-1'),
      title: 'A story',
      language: 'en',
      createdAt: DateTime.utc(2026, 12, 20),
      updatedAt: DateTime.utc(2026, 12, 20),
      content: ScriptedStory(StoryScript(cast: const [], scenes: [
        Scene(
            id: 'one',
            timeline: const [SayStep(Narrator(), 'Once upon a time.')]),
      ])),
    );

void main() {
  final h = LibraryTabHarness.install();
  final calls = <(String, StoryId)>[];

  setUp(calls.clear);

  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 1200 && !done(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(done(), isTrue);
  }

  /// A door that notes its call and opens a screen named [name].
  Future<void> Function(BuildContext, StoryId) door(String name) =>
      (context, story) {
        calls.add((name, story));
        return Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => Scaffold(body: Text('screen $name'))));
      };

  Future<void> pumpAndPlay(WidgetTester tester,
      {List<Override> extra = const [], bool draft = false}) async {
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final stage = TheaterStoryStage(voice: LanguageVoice());
    await tester.runAsync(() => h.stories.save(_story()));
    await h.pump(
        tester,
        const Size(1180, 820),
        Builder(
            builder: (context) => FilledButton(
                key: const ValueKey('play'),
                onPressed: () => draft
                    ? stage.playDraft(context, _story())
                    : stage.playStory(context, const StoryId('s-1')),
                child: const Text('Play'))),
        locale: 'en',
        extra: extra);
    await tester.tap(find.byKey(const ValueKey('play')));
    await pumpUntil(tester,
        () => find.byKey(const ValueKey('replay')).evaluate().isNotEmpty);
  }

  final wired = <Override>[
    showEndDoorsProvider.overrideWithValue(
        ShowEndDoors(edit: door('editor'), madeTogether: door('together'))),
  ];

  testWidgets('"Edit" closes the theater and opens the editor on the story',
      (tester) async {
    await pumpAndPlay(tester, extra: wired);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Made together'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('showEndEdit')));
    await tester.pumpAndSettle();
    expect(find.byType(TheaterScreen), findsNothing);
    expect(find.text('screen editor'), findsOneWidget);
    expect(calls, [('editor', const StoryId('s-1'))]);
    // Back from the editor: where the show was started.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('play')), findsOneWidget);
  });

  testWidgets('"Made together" closes the theater and opens the story\'s chain',
      (tester) async {
    await pumpAndPlay(tester, extra: wired);
    await tester.tap(find.byKey(const ValueKey('showEndMadeTogether')));
    await tester.pumpAndSettle();
    expect(find.byType(TheaterScreen), findsNothing);
    expect(find.text('screen together'), findsOneWidget);
    expect(calls, [('together', const StoryId('s-1'))]);
  });

  testWidgets('"Play again" still plays again', (tester) async {
    await pumpAndPlay(tester, extra: wired);
    await tester.tap(find.byKey(const ValueKey('replay')));
    await tester.pump();
    expect(find.byKey(const ValueKey('replay')), findsNothing);
    expect(find.byKey(const ValueKey('showEndEdit')), findsNothing);
    expect(find.byType(TheaterScreen), findsOneWidget);
  });

  testWidgets('a door that is not wired leaves its button out', (tester) async {
    await pumpAndPlay(tester, extra: [
      showEndDoorsProvider
          .overrideWithValue(ShowEndDoors(madeTogether: door('together'))),
    ]);
    expect(find.byKey(const ValueKey('showEndEdit')), findsNothing);
    expect(find.byKey(const ValueKey('showEndMadeTogether')), findsOneWidget);
  });

  testWidgets('unwired: "Play again" alone', (tester) async {
    await pumpAndPlay(tester);
    expect(find.byKey(const ValueKey('replay')), findsOneWidget);
    expect(find.byKey(const ValueKey('showEndEdit')), findsNothing);
    expect(find.byKey(const ValueKey('showEndMadeTogether')), findsNothing);
  });

  testWidgets('a draft played from its review has no ways on', (tester) async {
    await pumpAndPlay(tester, extra: wired, draft: true);
    expect(find.byKey(const ValueKey('replay')), findsOneWidget);
    expect(find.byKey(const ValueKey('showEndEdit')), findsNothing);
    expect(find.byKey(const ValueKey('showEndMadeTogether')), findsNothing);
  });
}
