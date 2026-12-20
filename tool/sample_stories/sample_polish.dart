// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';

// The polish of the written sample stories (plan sample-stories, Decision 1): what a parent
// would change after the writer, recorded as code so the pack is reproducible and every change
// reviewable. Lines are changed with the story editor's own operation (`setLineText`); roles are
// renamed into the story's language (a cast name is "in the story language, used in captions",
// but the figures carry the German names of the German scan and the writer kept them; the
// editor has no rename yet, so the build does it here, as a family edit).

/// One edit: what it does (for a refusal's message) and the operation.
typedef SampleEdit = ({String what, EditResult Function(StoryScript) apply});

SampleEdit _line(String scene, List<int> steps, String text) => (
      what: 'line $scene $steps',
      apply: (script) => setLineText(script, LinePath(scene, steps), text),
    );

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

/// The edits per story id.
final Map<String, List<SampleEdit>> samplePolish = {
  // The fairy tale's closing formula ("if they haven't died") came in the middle of the night.
  'sample-story-meadow-de': [
    _line('scene_2', [6],
        'Dann wurde es ganz still, und die Sterne hörten ihre Wünsche.'),
  ],
  'sample-story-meadow-en': [
    _names({
      'sonne': 'the big sun',
      'bigsister': 'the big sister',
      'bluechild': 'the child in blue',
      'braidgirl': 'the girl with the high ponytail',
      'littlesister': 'the little sister',
      'tinysister': 'the tiny sister',
    }),
  ],
  // Two lines where the rhyme broke.
  'sample-story-cat-de': [
    _line('scene_2', [8], 'ganz leise, sanft und rundherum.'),
    _line('scene_3', [11], 'die Herzen ruhn, und alles schlief.'),
  ],
  'sample-story-room-de': [
    _line('scene_1', [14],
        'Sonne lacht am Fenster hell, und die Wolken ziehn ganz schnell.'),
  ],
  'sample-story-cat-en': [
    _names({
      'katze': 'the little cat',
      'herzoben': 'the little heart',
      'herzlinks': 'the little heart',
      'herzrechts': 'the little heart',
    }),
  ],
  'sample-story-owl-en': [
    _names({
      'owl': 'the owl',
      'red': 'the red leaf',
      'pink': 'the pink leaf',
      'small': 'the little leaf',
      'heart': 'the heart leaf',
    }),
  ],
  'sample-story-princesses-en': [
    _names({
      'klein': 'the tiny magician',
      'prinzessin': 'the princess with the bag',
      'maedchen': 'the girl with the braid',
      'pony': 'the girl with the ponytail',
      'herz': 'the big heart',
    }),
  ],
  'sample-story-magic-en': [
    _names({
      'klein': 'the tiny sorceress',
      'princess': 'the princess with the bag',
      'gross': 'the big one on the right',
      'zopf': 'the girl with the braid',
      'pferd': 'the girl with the ponytail',
    }),
  ],
  'sample-story-animals-en': [
    _names({'rotkaeppchen': 'Redcap'}),
  ],
  'sample-story-own-lines-en': [
    _names({'kiste': 'the pink box', 'rotkaeppchen': 'Redcap'}),
  ],
  'sample-story-journey-en': [
    _names({'schwester': 'the big sister'}),
  ],
  'sample-story-room-en': [
    _names({'girl': 'the girl', 'kiste': 'the little box'}),
  ],
};

/// A title the family gives instead of the writer's, per story id.
const Map<String, String> sampleTitles = {};
