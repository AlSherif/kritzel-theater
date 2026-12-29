// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/components/presentation/look_sounds.dart';
import 'package:kritzel_theater/features/themes/definitions/data/sound_codec.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/look_app.dart';
import '../../support/media.dart';

/// The look's sounds (plan motion-and-sound, T3; design system section 7): which sound each
/// kind of event makes per theme and medium, never when "Sounds" is off, never more than one
/// within 80 ms, heard through the port (here a fake that writes them down).
void main() {
  group('the sounds file', () {
    test('the bundled file reads without a problem and names seven sounds', () {
      expect(testSounds.problems, isEmpty);
      expect(testSounds.files.keys.map((id) => id.id).toSet(), {
        'pencil', 'rip', 'pageTurn', 'tabSlide', 'marker', 'dab', 'tap', //
      });
      expect(testSounds.assetOf(SoundId.pageTurn),
          'assets/themes/sounds/page_turn.m4a');
      expect(testSounds.assetOf(const SoundId('nothing')), isNull);
    });

    test('every kind of event has one sound in every bundled look', () {
      const events = [
        LookEvent.writing,
        LookEvent.screenChange,
        LookEvent.tab,
        LookEvent.filterMark,
        LookEvent.tap,
      ];
      const expected = {
        // preset: writing, screen change, tab, filter mark, tap
        'kids': ['pencil', 'rip', 'tabSlide', 'rip', 'tap'],
        'little': ['dab', 'pageTurn', 'tabSlide', 'tabSlide', 'tap'],
        'teens': ['marker', 'marker', 'marker', 'marker', 'tap'],
        'grown': ['pencil', 'rip', 'tabSlide', 'rip', 'tap'],
      };
      for (final preset in testCatalog.presets) {
        final media = [
          preset.medium,
          if (preset.shadedMedium case final shaded?) shaded,
        ];
        for (final medium in media) {
          final sounds = [
            for (final event in events)
              testSounds
                  .soundFor(event, theme: preset.theme, medium: medium)
                  ?.id,
          ];
          expect(sounds, expected[preset.id.id],
              reason: '${preset.id.id} in $medium');
        }
      }
    });

    test('the reader keeps what it doesn\'t know and skips what is broken', () {
      final map = decodeSounds('''
{"format": "kritzel-theater.themes.sounds", "version": 2, "later": true,
 "sounds": {"tap": {"file": "tap.m4a", "more": 1}, "whoosh": {"file": "whoosh.m4a"},
            "bad": {"file": "../secrets.m4a"}, "none": {}},
 "events": {"tap": {"default": "tap"},
            "shake": {"default": "whoosh", "themes": {"zeichenblock": "gone"}},
            "broken": 7}}''');
      // an event and a sound of a later version are kept
      expect(
          map
              .soundFor(const LookEvent('shake'),
                  theme: 'bilderbuch', medium: '')
              ?.id,
          'whoosh');
      expect(map.soundFor(LookEvent.tap, theme: '', medium: '')?.id, 'tap');
      // a file outside the folder and a sound without a file are skipped and named
      expect(map.files.keys.map((id) => id.id), ['tap', 'whoosh']);
      expect(map.problems.map((p) => p.toString()), [
        contains('newer'),
        contains('bad'),
        contains('none'),
        contains('"gone"'),
        contains('broken'),
      ]);
      // an event nothing names is silent
      expect(map.soundFor(LookEvent.writing, theme: '', medium: ''), isNull);
    });

    test('a file that is no sounds file gives no sounds', () {
      for (final text in ['', '[]', '{"format": "other", "version": 1}']) {
        final map = decodeSounds(text);
        expect(map.files, isEmpty);
        expect(map.problems, hasLength(1));
      }
    });
  });

  group('what is heard', () {
    LookSounds soundsOn(HeardSounds port) => LookSounds()
      ..port = port
      ..map = testSounds
      ..theme = 'zeichenblock'
      ..medium = 'colouredPencil';

    testWidgets('one sound per kind of event', (tester) async {
      final port = HeardSounds();
      final sounds = soundsOn(port);
      for (final event in [
        LookEvent.writing,
        LookEvent.screenChange,
        LookEvent.tab,
        LookEvent.filterMark,
        LookEvent.tap,
      ]) {
        sounds.play(event);
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(port.played.map((id) => id.id),
          ['pencil', 'rip', 'tabSlide', 'rip', 'tap']);
      sounds.dispose();
    });

    testWidgets('none when "Sounds" is off', (tester) async {
      final port = HeardSounds();
      final sounds = soundsOn(port)..enabled = false;
      sounds
        ..play(LookEvent.screenChange)
        ..play(LookEvent.tap);
      await tester.pump(const Duration(seconds: 1));
      expect(port.played, isEmpty);
      sounds.dispose();
    });

    testWidgets('none more often than every 80 ms', (tester) async {
      final port = HeardSounds();
      final sounds = soundsOn(port);
      // a screen of headings starts to be written at once
      for (var i = 0; i < 6; i++) {
        sounds.play(LookEvent.writing);
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(port.played, [SoundId.pencil]);
      await tester.pump(const Duration(milliseconds: 19));
      sounds.play(LookEvent.tab);
      expect(port.played, [SoundId.pencil], reason: '79 ms after the first');
      await tester.pump(const Duration(milliseconds: 1));
      sounds.play(LookEvent.tab);
      expect(port.played, [SoundId.pencil, SoundId.tabSlide]);
      sounds.dispose();
    });

    testWidgets(
        'a tap gives way to what it set off: a button that opens a screen is '
        'heard as the screen\'s change', (tester) async {
      final port = HeardSounds();
      final sounds = soundsOn(port);
      sounds.play(LookEvent.tap);
      expect(port.played, isEmpty, reason: 'a tap waits a moment');
      await tester.pump(const Duration(milliseconds: 16));
      sounds.play(LookEvent.screenChange);
      await tester.pump(const Duration(milliseconds: 300));
      expect(port.played, [SoundId.rip]);
      // a tap that sets nothing off is heard
      sounds.play(LookEvent.tap);
      await tester.pump(LookSounds.tapDelay);
      expect(port.played, [SoundId.rip, SoundId.tap]);
      sounds.dispose();
    });

    testWidgets(
        'an event without a sound is silent and a broken port is not heard',
        (tester) async {
      final port = HeardSounds();
      final sounds = soundsOn(port)..theme = 'unknownTheme';
      sounds.play(LookEvent.screenChange);
      sounds.play(const LookEvent('later'));
      await tester.pump(const Duration(seconds: 1));
      expect(port.played, isEmpty);
      sounds
        ..port = _Throwing()
        ..play(LookEvent.tab);
      await tester.pump(const Duration(seconds: 1));
      sounds.dispose();
    });
  });

  group('the components', () {
    testWidgets('a button taps, a tab slides, a filter mark tears',
        (tester) async {
      final port = HeardSounds();
      var index = 0;
      await tester.pumpWidget(scopedLookApp(
        sounds: port,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(children: [
              KritzelButton(label: 'Los', onPressed: () {}),
              DrawnTabs(
                tabs: const [
                  TabSpec(label: 'Figuren'),
                  TabSpec(label: 'Bilder'),
                ],
                index: index,
                onChanged: (i) => setState(() => index = i),
              ),
              FilterMark(label: 'Wald', onRemove: () {}),
              const KritzelButton(label: 'Geht nicht', onPressed: null),
            ]),
          ),
        ),
      ));
      await tester.pump();
      Future<void> take(String label) async {
        await tester.tap(find.bySemanticsLabel(label));
        await tester.pump(const Duration(milliseconds: 200));
      }

      await take('Los');
      expect(port.played, [SoundId.tap]);
      await take('Bilder');
      expect(port.played, [SoundId.tap, SoundId.tabSlide]);
      await take('Remove filter Wald');
      expect(port.played, [SoundId.tap, SoundId.tabSlide, SoundId.rip]);
      // what can't be taken makes no sound
      await tester.tap(find.bySemanticsLabel('Geht nicht'),
          warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 200));
      expect(port.played, hasLength(3));
    });

    testWidgets('setting a filter in the filter sheet makes the mark\'s sound',
        (tester) async {
      final port = HeardSounds();
      await tester.pumpWidget(scopedLookApp(
        preset: 'little',
        sounds: port,
        home: Scaffold(
          body: FilterSheet(
            groups: const [
              FilterGroupSpec(id: 'tag', label: 'Tags', choices: [
                ChoiceSpec(id: 'forest', label: 'Wald'),
              ]),
            ],
            onChanged: (_, __) {},
          ),
        ),
      ));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('filter-tag-forest')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(port.played, [SoundId.tabSlide],
          reason: 'the picture book\'s tab');
      // removing it again: the same sound
      await tester.tap(find.byKey(const ValueKey('filter-tag-forest')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(port.played, [SoundId.tabSlide, SoundId.tabSlide]);
    });

    testWidgets(
        'a heading being written is heard once, in the medium\'s sound; with '
        '"Sounds" off or reduced motion nothing is', (tester) async {
      final media = await loadTestMedia(tester);
      for (final (preset, sound) in [
        ('kids', SoundId.pencil),
        ('little', SoundId.dab),
        ('teens', SoundId.marker),
        ('grown', SoundId.pencil),
      ]) {
        final port = HeardSounds();
        await tester.pumpWidget(scopedLookApp(
          key: ValueKey(preset),
          preset: preset,
          sounds: port,
          media: media,
          home: const Scaffold(
            body: Column(children: [
              ScreenHeading('Meine Geschichten'),
              WrittenText('Noch eine Zeile'),
            ]),
          ),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(port.played, [sound], reason: preset);
        await tester.pumpAndSettle();
        expect(port.played, [sound], reason: 'one stroke of sound, no loop');
      }
      for (final (choice, still) in [
        (const LookChoice(sounds: false), false),
        // the sounds on, and still nothing: reduced motion writes no heading
        (const LookChoice(sounds: true), true),
        (const LookChoice(lessMotion: true, sounds: true), false),
      ]) {
        final port = HeardSounds();
        await tester.pumpWidget(scopedLookApp(
          key: ValueKey('$choice $still'),
          choice: choice,
          sounds: port,
          media: media,
          disableAnimations: still,
          home: Scaffold(
            body: Column(children: [
              const ScreenHeading('Meine Geschichten'),
              KritzelButton(label: 'Los', onPressed: () {}),
            ]),
          ),
        ));
        await tester.pump();
        await tester.pumpAndSettle();
        expect(port.played, isEmpty, reason: '$choice, still: $still');
        if (!choice.sounds) {
          await tester.tap(find.bySemanticsLabel('Los'));
          await tester.pump(const Duration(milliseconds: 200));
          expect(port.played, isEmpty, reason: 'off is off for every sound');
        }
      }
    });

    testWidgets('without the shell\'s wiring the port is silent',
        (tester) async {
      await tester.pumpWidget(scopedLookApp(
          home: Scaffold(body: KritzelButton(label: 'Los', onPressed: () {}))));
      await tester.pump();
      final container = ProviderScope.containerOf(
          tester.element(find.bySemanticsLabel('Los')));
      expect(container.read(interfaceSoundsProvider), isA<SilentSounds>());
      await tester.tap(find.bySemanticsLabel('Los'));
      // no timer is left behind by a sound nobody hears
    });
  });
}

final class _Throwing implements InterfaceSounds {
  @override
  void play(SoundId id) => throw StateError('broken');
}
