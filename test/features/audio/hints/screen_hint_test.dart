// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/audio/hints/hints.dart';
import 'package:material_ui/material_ui.dart';

import '../voices/voice_fakes.dart';

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

Finder get button => find.byKey(const ValueKey('hint-home'));

void main() {
  late CallLog log;
  late FakeVoice voice;
  late InMemoryHintMemory memory;
  late ProviderContainer container;

  setUp(() {
    log = CallLog();
    voice = FakeVoice(log);
    memory = InMemoryHintMemory();
  });

  Widget screen({String id = 'home', String text = 'Play a story.'}) =>
      Scaffold(
        appBar: AppBar(actions: [ScreenHint(id: id, text: text)]),
        body: const SizedBox.expand(),
      );

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(390, 844),
      Locale locale = const Locale('en'),
      Widget? home}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container = ProviderContainer(overrides: [
      hintMemoryProvider.overrideWithValue(memory),
      hintVoiceProvider.overrideWithValue(() => voice),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home ?? screen(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  for (final (size, label) in sizes) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'plays once by itself in the app language, a big button on a $label, '
          '${locale.languageCode}', (tester) async {
        await pump(tester, size: size, locale: locale);
        final l10n = lookupAppLocalizations(locale);
        expect(log.calls, ['speak Play a story.']);
        expect(voice.lines.single.language,
            locale.languageCode == 'de' ? 'de-DE' : 'en-US');
        expect(voice.lines.single.narrator, isTrue);
        expect(memory.heardIds, {'home'});
        expect(find.byTooltip(l10n.hintAgain), findsOneWidget);
        final box = tester.getSize(button);
        expect(box.width, greaterThanOrEqualTo(48));
        expect(box.height, greaterThanOrEqualTo(48));

        // The same screen again: heard already.
        await tester.pumpWidget(const SizedBox());
        await pump(tester, size: size, locale: locale);
        expect(log.calls, ['speak Play a story.']);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the button plays the hint again', (tester) async {
    await pump(tester);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(log.calls, ['speak Play a story.', 'speak Play a story.']);
  });

  testWidgets('hints off: nothing by itself, the button still works',
      (tester) async {
    await memory.setHintsOn(false);
    await pump(tester);
    expect(log.calls, isEmpty);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(log.calls, ['speak Play a story.']);
  });

  testWidgets('play all again: the hint plays once more by itself',
      (tester) async {
    await pump(tester);
    await memory.forgetAll();
    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    expect(log.calls, ['speak Play a story.', 'speak Play a story.']);
  });

  testWidgets('stops when another screen covers it', (tester) async {
    voice = FakeVoice(log, manual: true);
    await pump(tester);
    expect(log.calls, ['speak Play a story.']);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(
        builder: (_) => screen(id: 'scan.pick', text: 'Take a photo.')));
    await tester.pumpAndSettle();
    expect(voice.stops, greaterThanOrEqualTo(1));
    // The new screen's own hint plays.
    expect(log.calls, contains('speak Take a photo.'));
    voice.lines.last.done.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('stops when the screen goes away', (tester) async {
    voice = FakeVoice(log, manual: true);
    await pump(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(voice.stops, 1);
  });

  testWidgets('stops when dictation, a recording or a show takes the focus',
      (tester) async {
    voice = FakeVoice(log, manual: true);
    await pump(tester);
    final claim = container.read(soundFocusProvider).claim(SoundUse.show);
    await tester.pumpAndSettle();
    expect(voice.stops, 1);
    claim.release();
  });

  testWidgets('never starts while the focus is held', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    container = ProviderContainer(overrides: [
      hintMemoryProvider.overrideWithValue(memory),
      hintVoiceProvider.overrideWithValue(() => voice),
    ]);
    addTearDown(container.dispose);
    final claim = container.read(soundFocusProvider).claim(SoundUse.dictation);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(log.calls, isEmpty);
    expect(memory.heardIds, isEmpty);
    claim.release();
    addTearDown(tester.view.reset);
  });

  testWidgets(
      'a voice that cannot speak says so on the button, no error, '
      'and a tap tries again', (tester) async {
    voice = FakeVoice(log, failing: true);
    await pump(tester);
    await tester.pumpAndSettle();
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.byTooltip(l10n.hintUnavailable), findsOneWidget);
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
    final tries = log.calls.length;
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(log.calls.length, greaterThan(tries), reason: 'tried again');
  });
}
