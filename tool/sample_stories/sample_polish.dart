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

/// The edits per story id. Pack 2 (plan replace-real-drawings, read 2026-12-23): the English
/// stories whose writer kept the German scan names get English role names; no line needed a
/// change.
final Map<String, List<SampleEdit>> samplePolish = {
  'sample-story-knights-en': [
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
