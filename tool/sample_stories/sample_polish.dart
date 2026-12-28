// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';

// The polish of the written sample stories (plan sample-stories, Decision 1): what a parent
// would change after the writer, recorded as code so the pack is reproducible and every change
// reviewable. Lines would be changed with the story editor's own operation (`setLineText`); roles are
// renamed into the story's language (a cast name is "in the story language, used in captions",
// but the figures carry the German names of the German scan and the writer kept them; the
// editor has no rename yet, so the build does it here, as a family edit).

/// One edit: what it does (for a refusal's message) and the operation.
typedef SampleEdit = ({String what, EditResult Function(StoryScript) apply});

/// Renames the roles of [names] (role id to name); a role that isn't in the cast is a mistake.
SampleEdit _names(Map<String, String> names) => (
      what: 'role names ${names.keys}',
      apply: (script) {
        final missing = names.keys
            .toSet()
            .difference({for (final c in script.cast) c.id.value});
        if (missing.isNotEmpty) throw StateError('No roles $missing');
        return Edited(StoryScript(
          cast: [
            for (final c in script.cast)
              CastMember(
                  id: c.id,
                  name: names[c.id.value] ?? c.name,
                  figure: c.figure,
                  voice: c.voice),
          ],
          scenes: script.scenes,
          mood: script.mood,
          style: script.style,
        ));
      },
    );

/// Changes scene [scene]'s (from 1) look and timeline; a scene the story lacks is a mistake.
SampleEdit _scene(int scene, String what,
        {SceneLook Function(SceneLook)? look,
        List<TimelineStep> Function(List<TimelineStep>)? timeline}) =>
    (
      what: 'scene $scene: $what',
      apply: (script) {
        if (scene > script.scenes.length) throw StateError('No scene $scene');
        return Edited(script.copyWith(scenes: [
          for (final (i, s) in script.scenes.indexed)
            if (i == scene - 1)
              s.copyWith(
                  look: look?.call(s.look),
                  timeline: timeline?.call(s.timeline))
            else
              s,
        ]));
      },
    );

/// The scene's time of day.
SampleEdit _time(int scene, String time) =>
    _scene(scene, 'at $time', look: (l) => l.copyWith(time: LookId(time)));

/// The morning shower (plan writer-lights, Decision 7): the scene opens in the rain of a
/// morning, the rain ends into sunshine and a rainbow stands over the lake; then the story's
/// own steps, without a rainbow of their own.
SampleEdit _morningShower(int scene) => _scene(scene, 'a morning shower',
    look: (l) => l.copyWith(
        weather: const LookId('rainy'), time: const LookId('morning')),
    timeline: (steps) => [
          const WaitStep(Duration(milliseconds: 2500)),
          const LookStep(weather: LookId('sunny'), pace: ChangePace.slow),
          const StageEffectStep(EffectIds.weatherRainbow),
          ...steps,
        ]);

/// The story's own steps without a rainbow (the shower's bow is the story's one).
SampleEdit _noRainbow(int scene) => _scene(scene, 'no second rainbow',
    timeline: (steps) => [
          for (final step in steps)
            if (step case StageEffectStep(:final effect)
                when effect == EffectIds.weatherRainbow)
              ...const <TimelineStep>[]
            else
              step,
        ]);

/// Day turns to night before the scene's last line (through the times between).
SampleEdit _nightFalls(int scene) => _scene(scene, 'night falls',
    timeline: (steps) => [
          ...steps.take(steps.length - 1),
          const LookStep(
              time: LookId('night'),
              nightStrength: TimeStrength.soft,
              pace: ChangePace.slow),
          steps.last,
        ]);

/// The words of a line (the editor's `setLineText`): the line [from] becomes [to].
SampleEdit _line(int scene, String from, String to) =>
    _scene(scene, 'the line "$from"', timeline: (steps) {
      if (!steps.any((s) => s is SayStep && s.text == from)) {
        throw StateError('No line "$from"');
      }
      return [
        for (final step in steps)
          if (step case SayStep(:final speaker, :final text, :final recording)
              when text == from)
            SayStep(speaker, to, recording: recording, extras: step.extras)
          else
            step,
      ];
    });

/// The edits per story id. Pack 2 (plan replace-real-drawings, read 2026-12-23): the English
/// stories whose writer kept the German scan names get English role names; no line needed a
/// change. Plan writer-lights (2026-12-28, Decision 7), at 0 USD from the kept answers: the
/// boats play a morning shower that ends with a rainbow, then the day turns to night; the
/// knights play at the golden hour before their sunset. Story-quality plan 11 (T0) writes
/// every sample story anew after the figure animation and replaces these.
final Map<String, List<SampleEdit>> samplePolish = {
  'sample-story-boats-en': [
    _morningShower(1),
    _line(1, 'On a sunny lake, Duck wanted a race. Fish just wanted to splash.',
        'After a morning shower on the lake, Duck wanted a race. Fish just wanted to splash.'),
    _time(2, 'noon'),
    _time(3, 'afternoon'),
    _time(4, 'goldenHour'),
    _nightFalls(4),
  ],
  'sample-story-boats-de': [
    _morningShower(1),
    _time(2, 'afternoon'),
    _time(3, 'goldenHour'),
    _noRainbow(3),
    _nightFalls(3),
  ],
  'sample-story-knights-de': [
    _time(1, 'goldenHour'),
  ],
  'sample-story-knights-en': [
    _time(1, 'goldenHour'),
    _names({
      'drache': 'Green Dragon',
      'rot': 'Red Knight',
      'gelb': 'Yellow Knight',
      'klein': 'Little Knight',
      'sonne': 'the Sun',
    }),
  ],
  'sample-story-dog-en': [
    _names({'dog': 'the Dog', 'ball': 'the Ball'}),
  ],
  'sample-story-robots-en': [
    _names({
      'robot': 'Robot',
      'threeeyes': 'Three-Eyed Alien',
      'antenna': 'Antenna Alien',
      'rocket': 'Rocket',
      'doggy': 'Robot Dog',
    }),
  ],
  'sample-story-kitchen-en': [
    _names({
      'child': 'the Happy Child',
      'cat': 'the Orange Cat',
      'cake': 'the Birthday Cake',
      'clock': 'the Clock',
    }),
  ],
  'sample-story-spell-en': [
    _names({
      'alien': 'Three-Eyed Alien',
      'antennalien': 'Antenna Alien',
      'dog': 'Robot Dog',
    }),
  ],
};

/// A title the family gives instead of the writer's, per story id.
const Map<String, String> sampleTitles = {};
