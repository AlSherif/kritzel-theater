// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'sample_script.dart';

/// String fields of a stored script that are no text the family hears or reads: ids,
/// references and names of kinds. A new string field must be listed here or in [_textFields]
/// (so a format that adds a text field also adds it to `storyTexts`).
const _otherFields = {
  'id', 'figure', 'drawing', 'screen', 'role', 'recording', 'travellers', //
  'type', 'kind', 'look', 'mood', 'style', 'facing', 'from', 'to', 'toward',
  'direction', 'target', 'color', 'colour', 'top', 'bottom',
  // Format v5: looks and lights (look ids and closed values, never texts).
  'weather', 'time', 'nightStrength', 'lightOn', 'lightSources', 'skyBodies',
  'season', 'pace', 'edge', 'hint', 'preset', 'shape', 'sprite', 'source',
  'region', 'motion', 'blend', 'variant', 'colours', 'strength',
  // Format v6: effect ids, their categories and named settings (never texts).
  'effect', 'category', 'settings', 'flicker',
};

/// The text fields and the kind `storyTexts` gives them.
const _textFields = {
  'name': ScriptTextKind.name,
  'text': ScriptTextKind.line,
  'stageWish': ScriptTextKind.stageWish,
};

void main() {
  StoryScript scriptOf(Story story) => switch (story.content) {
        ScriptedStory(:final script) => script,
      };

  StoryScript edited(EditResult result) => switch (result) {
        Edited(:final script) => script,
        EditRefused() => fail('refused: $result'),
        Unchanged() => fail('unchanged'),
      };

  group('storyTexts', () {
    test('lists names, lines (travel, timeline, nested) and wishes with ids',
        () {
      final script = StoryScript(cast: const [
        foxMember,
        hedgehogMember
      ], scenes: [
        Scene(
          id: 'a',
          onStage: const [Placement(role: fox, at: left)],
          travel: Travel(
            tile: Backdrop.paper,
            screens: 1,
            travellers: const [fox],
            during: [SayStep(const Narrator(), 'On the way.')],
          ),
          timeline: [
            SayStep(const RoleSpeaker(fox), 'Hello!'),
            const BounceStep(fox),
            TogetherStep([
              const WiggleStep(fox),
              SayStep(const Narrator(), 'Together.'),
            ]),
          ],
          stageWish: 'Thunder',
        ),
      ]);
      expect(
          storyTexts(script)
              .map((t) => (t.id, t.kind, t.text, t.maxLength))
              .toList(),
          [
            ('n0', ScriptTextKind.name, 'Fox', ScriptLimits.maxNameLength),
            ('n1', ScriptTextKind.name, 'Hedgehog', ScriptLimits.maxNameLength),
            ('s0.d0', ScriptTextKind.line, 'On the way.', 2000),
            ('s0.t0', ScriptTextKind.line, 'Hello!', 2000),
            ('s0.t2.1', ScriptTextKind.line, 'Together.', 2000),
            ('s0.w', ScriptTextKind.stageWish, 'Thunder', 2000),
          ]);
      expect(storyTexts(script), storyTexts(script), reason: 'stable ids');
    });

    // Every good fixture of the format: every string field of its script is either a text
    // storyTexts lists, or a field known to be no text.
    for (final folder in ['v8']) {
      for (final file in Directory('test/fixtures/stories/$folder/good')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          // Unknown fields are kept, not translated (their own test below).
          .where((f) =>
              !f.path.contains('unknown_parts') &&
              !f.path.contains('newer_version'))) {
        test(
            'covers every text field of ${file.uri.pathSegments.last} ($folder)',
            () {
          final json = jsonDecode(file.readAsStringSync());
          final texts = storyTexts(scriptOf(decodeStory(json)));
          final found = <(ScriptTextKind, String)>[];
          void walk(Object? value, String key, String path) {
            switch (value) {
              // A scene look's variants: renderer keys to look ids (v5), no texts; an
              // effect's named settings (v6): names to numbers and words, no texts.
              case Map<String, Object?>()
                  when key == 'variants' || key == 'settings':
                break;
              case final Map<String, Object?> map:
                for (final MapEntry(key: k, value: v) in map.entries) {
                  walk(v, k, '$path/$k');
                }
              case final List<Object?> list:
                for (final item in list) {
                  walk(item, key, path);
                }
              case final String text:
                if (_textFields[key] case final kind?) {
                  found.add((kind, text));
                } else {
                  expect(_otherFields, contains(key),
                      reason: 'a string field storyTexts doesn\'t list: $path');
                }
            }
          }

          final script = ((json as Map)['story'] as Map)['content']['script'];
          walk(script, 'script', 'script');
          expect(texts.map((t) => (t.kind, t.text)).toList()..sort(_order),
              found..sort(_order));
        });
      }
    }
  });

  group('withTexts', () {
    test('round-trips: the texts given come back; the rest is kept', () {
      final script = sampleScript();
      final texts = storyTexts(script);
      final after = edited(withTexts(script, {
        for (final t in texts) t.id: '${t.text} (en)',
      }));
      expect(storyTexts(after).map((t) => (t.id, t.text)),
          [for (final t in texts) (t.id, '${t.text} (en)')]);
      expect(after.cast.map((c) => (c.id, c.figure, c.voice.pitch)),
          script.cast.map((c) => (c.id, c.figure, c.voice.pitch)));
      expect(after.scenes[1].backdrop, script.scenes[1].backdrop);
      expect(after.scenes[0].onStage, script.scenes[0].onStage);
      expect(after.scenes[2].travel!.screens, 2);
      expect(after.scenes[2].travel!.tile, script.scenes[2].travel!.tile);
      final back = edited(withTexts(after, {
        for (final t in texts) t.id: t.text,
      }));
      expect(storyTexts(back), texts);
      expect(encodeScriptJson(back), encodeScriptJson(script));
    });

    test('the same texts are Unchanged; a partial map changes only those', () {
      final script = sampleScript();
      expect(withTexts(script, const {}), isA<Unchanged>());
      expect(
          withTexts(script, {for (final t in storyTexts(script)) t.id: t.text}),
          isA<Unchanged>());
      final after = edited(withTexts(script, const {'n0': ' Fuchs '}));
      expect(after.cast[0].name, 'Fuchs');
      expect(after.cast[1], same(script.cast[1]));
      expect(storyTexts(after).skip(1), storyTexts(script).skip(1));
    });

    test('a line keeps its speaker, recording and unknown fields', () {
      final script = oneScene(timeline: [
        SayStep(const RoleSpeaker(fox), 'Hello',
            recording: const ClipRef('r-1'),
            extras: JsonExtras({'emphasis': 'loud'})),
      ]);
      final line = (edited(withTexts(script, const {'s0.t0': 'Hallo'}))
          .scenes
          .single
          .timeline
          .single as SayStep);
      expect(line.text, 'Hallo');
      expect(line.speaker, isA<RoleSpeaker>());
      expect(line.recording, const ClipRef('r-1'));
      expect(line.extras, JsonExtras({'emphasis': 'loud'}));
    });

    test('an empty wish removes it; refuses unknown ids, empty and long texts',
        () {
      final script = oneScene(timeline: [SayStep(const Narrator(), 'Once.')]);
      final wished = Scene(
          id: 's',
          onStage: script.scenes.single.onStage,
          timeline: script.scenes.single.timeline,
          stageWish: 'Rain');
      final withWish = StoryScript(cast: script.cast, scenes: [wished]);
      expect(
          edited(withTexts(withWish, const {'s0.w': ' '}))
              .scenes
              .single
              .stageWish,
          isNull);
      for (final (texts, reason) in [
        (const {'x': 'a'}, EditRefusal.noSuchText),
        (const {'s0.w': 'a'}, EditRefusal.noSuchText), // no wish to translate
        (const {'n0': ' '}, EditRefusal.emptyText),
        (const {'s0.t0': ''}, EditRefusal.emptyText),
        (
          {'s0.t0': 'x' * (ScriptLimits.maxLineLength + 1)},
          EditRefusal.textTooLong
        ),
        (
          {'n0': 'x' * (ScriptLimits.maxNameLength + 1)},
          EditRefusal.textTooLong
        ),
      ]) {
        expect((withTexts(script, texts) as EditRefused).reason, reason,
            reason: '$texts');
      }
    });

    test('refuses texts that make the story too long', () {
      final script = oneScene(timeline: [
        SayStep(const Narrator(), 'Once.'),
        SayStep(const Narrator(), 'Twice.'),
      ]);
      // 780 words take 312 s: over 200 s.
      final result =
          withTexts(script, {'s0.t0': words(390), 's0.t1': words(390)});
      expect((result as EditRefused).reason, EditRefusal.breaksRule);
    });

    test('unknown fields and opaque steps are copied unchanged', () {
      final file = File('test/fixtures/stories/v8/good/unknown_parts.json');
      final story = decodeStory(jsonDecode(file.readAsStringSync()));
      final script = scriptOf(story);
      final texts = storyTexts(script);
      expect(texts, isNotEmpty);
      final after = edited(withTexts(script, {
        for (final t in texts) t.id: '${t.text}!',
      }));
      final back = edited(withTexts(after, {
        for (final t in texts) t.id: t.text,
      }));
      expect(encodeStory(story.withContent(story.content.withScript(back))),
          encodeStory(story));
    });
  });
}

int _order((ScriptTextKind, String) a, (ScriptTextKind, String) b) {
  final kind = a.$1.index.compareTo(b.$1.index);
  return kind != 0 ? kind : a.$2.compareTo(b.$2);
}

/// [script] as stored JSON (a minimal story around it), for comparing two scripts by value.
Object? encodeScriptJson(StoryScript script) => encodeStory(Story(
      id: const StoryId('s'),
      title: 't',
      language: 'en',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      content: ScriptedStory(script),
    ));
