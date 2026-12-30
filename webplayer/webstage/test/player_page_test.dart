// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/theater_stage.dart';
import 'package:kritzel_web_stage/src/stage_pack.dart';
import 'package:kritzel_web_stage/src/web_stage_app.dart';
import 'package:kritzel_web_stage/src/web_wiring.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_page.dart';

Map<String, Object> bundleFiles() => {
      'bundle/index.json': indexOf([
        ('little-tone-funny-c', 'little-tone-funny', 'C', 'Die Fahne', 'de'),
        ('little-tone-funny-d', 'little-tone-funny', 'D', 'Hopp hopp', 'de'),
        ('adult-genre-fable-a', 'adult-genre-fable', 'A', 'The Fox', 'en'),
      ]),
      'bundle/packs/p.json': StagePack(name: 'p').toJson(),
      'bundle/stories/adult-genre-fable-a.json':
          paperStory('adult-genre-fable-a', 'The Fox'),
    };

Future<FakePage> pumpPlayer(WidgetTester tester, Size size,
    {String fragment = ''}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final page = FakePage(bundleFiles(), fragment: fragment);
  await tester.pumpWidget(ProviderScope(
      overrides: webStageOverrides(page), child: const WebStageApp()));
  await tester.pumpAndSettle();
  return page;
}

void main() {
  for (final (name, size) in [
    ('wide', const Size(1280, 800)),
    ('narrow', const Size(600, 800)),
  ]) {
    testWidgets('$name: lists every story by input; the search narrows it',
        (tester) async {
      await pumpPlayer(tester, size);
      expect(find.text('3 of 3 stories'), findsOneWidget);
      expect(find.text('little-tone-funny'), findsOneWidget);
      expect(find.text('Story C · Die Fahne'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('search')), 'fox');
      await tester.pumpAndSettle();
      expect(find.text('1 of 3 stories'), findsOneWidget);
      expect(find.byKey(const ValueKey('story-adult-genre-fable-a')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('story-little-tone-funny-c')),
          findsNothing);
    });

    testWidgets('$name: the address opens its story; a tap writes it there',
        (tester) async {
      final page = await pumpPlayer(tester, size,
          fragment: '#story-little-tone-funny-d');
      expect(find.byKey(const ValueKey('chosenTitle')), findsOneWidget);
      expect(
          tester.widget<Text>(find.byKey(const ValueKey('chosenTitle'))).data,
          'Story D · Hopp hopp');
      expect(find.byKey(const ValueKey('play')), findsOneWidget);
      page.go('#story-adult-genre-fable-a');
      await tester.pumpAndSettle();
      expect(
          tester.widget<Text>(find.byKey(const ValueKey('chosenTitle'))).data,
          'Story A · The Fox');
      if (name == 'narrow') {
        await tester.tap(find.byKey(const ValueKey('backToList')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const ValueKey('story-little-tone-funny-c')));
      await tester.pumpAndSettle();
      expect(page.fragment, '#story-little-tone-funny-c');
    });

    testWidgets('$name: an unknown id says so', (tester) async {
      await pumpPlayer(tester, size, fragment: '#story-no-such-story');
      expect(find.textContaining('No story "no-such-story" in this bundle'),
          findsOneWidget);
    });
  }

  testWidgets('Play opens the stage on the story, after the click',
      (tester) async {
    await pumpPlayer(tester, const Size(1280, 800),
        fragment: '#story-adult-genre-fable-a');
    expect(find.byType(TheaterScreen), findsNothing);
    await tester.tap(find.byKey(const ValueKey('play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TheaterScreen), findsOneWidget);
    // Take the stage down (its show stops) before the test ends.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
