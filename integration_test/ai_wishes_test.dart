// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart'
    show OneTapScreen;
import 'package:kritzel_theater/features/stories/stories.dart'
    show AiWishesScreen;
import 'package:material_ui/material_ui.dart';

import 'support/library_story.dart';
import 'support/quiet_hints.dart';
import 'support/typing.dart';

/// "What the AI asked for" on a device (plan ai-wishes-and-test-stories, T8) with a fake writer
/// behind the real one (nothing leaves the device): the fake answers each scene with the look
/// "aurora night", a weather the app lacks; home → "Create a story" → "One idea, one tap" →
/// the review; then home → settings (parent gate) → "What the AI asked for" shows the weather
/// `aurora` in one story; Copy shows "Copied"; Clear, confirmed, empties the list. Screenshot
/// `ai-wishes-en`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('a weather the app lacks is listed, copied and cleared',
      (tester) async {
    final w = LibraryStoryWorld();
    await w.seed(tester);
    w.gateway.sceneLook = 'aurora night';
    await binding.convertFlutterSurfaceToImage();
    await w.startApp(tester);

    await w.tapKey(tester, 'homeCreateStory');
    await w.tapKey(tester, 'createFromIdea');
    await w.waitFor(tester, find.byType(OneTapScreen));
    await typeInto(tester, find.byKey(const ValueKey('oneTapPrompt')),
        'The owl gives a party');
    await w.tapKey(tester, 'oneTapGo');
    await w.waitFor(tester, find.byKey(const ValueKey('storyReview')));
    await w.settle(tester);
    expect(w.gateway.texts, isNotEmpty);

    // Back home, then the settings behind the parent gate.
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((route) => route.isFirst);
    await w.settle(tester);
    await w.tapKey(tester, 'settings');
    await w.waitFor(tester, find.byKey(const ValueKey('parentGateHold')));
    final hold = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('parentGateHold'))));
    for (var i = 0; i < 22; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await hold.up();
    await tester.pumpAndSettle();
    await w.tapKey(tester, 'settingsAiWishes');
    await w.waitFor(tester, find.byType(AiWishesScreen));
    await w.waitFor(tester, find.byKey(const ValueKey('aiWish-0')));
    await w.settle(tester);

    final row = find.byKey(const ValueKey('aiWish-0'));
    expect(find.descendant(of: row, matching: find.text('Weather')),
        findsOneWidget);
    expect(find.descendant(of: row, matching: find.textContaining('aurora')),
        findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('1')), findsOneWidget);
    expect(find.byKey(const ValueKey('aiWish-1')), findsNothing);
    await binding.takeScreenshot('ai-wishes-en');

    await w.tapKey(tester, 'aiWishesCopy');
    await w.waitFor(tester, find.text('Copied'));

    await w.tapKey(tester, 'aiWishesClear');
    await w.tapKey(tester, 'aiWishesClearYes');
    await w.waitFor(tester, find.byKey(const ValueKey('aiWishesEmpty')));
    expect(find.byKey(const ValueKey('aiWish-0')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
