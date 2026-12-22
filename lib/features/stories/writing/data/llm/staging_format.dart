// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../../script/script.dart';

// The staging part of the writer's LLM format (plan writer-looks, Decisions 2 and 8): the
// story's mood look, season, opening and closing; each scene's look, transition and toolkit
// uses (colour washes and custom particles); the lighting steps' actions, targets and
// strengths; and the instruction text for them. Look ids are text, checked against the
// request's vocabulary after mapping (`unknownLookIds`), not enums in the schema: a new
// definition reaches the writer without a schema change (ADR-0028).

/// The lighting step actions (format v5's steps).
const lightingActions = ['look', 'glow', 'focus', 'light', 'particles', 'wash'];

/// A step's strength: `normal` is the placeholder; `off` only puts a glow out.
const stepStrengths = ['normal', 'soft', 'strong', 'off'];

/// What a transition object's `kind` may be: the changes, a cut and a pan.
final transitionKinds = [
  for (final k in ChangeKind.values) k.name,
  'cut',
  'pan',
];
final transitionPaces = [for (final p in ChangePace.values) p.name];
final transitionColours = [for (final c in ChangeColour.values) c.name];
final transitionEdges = [for (final e in ChangeEdge.values) e.name];
const transitionSides = ['left', 'right', 'top', 'bottom', 'none'];

/// How a scene opens, or how the show opens and ends: words, the kind first ("iris slow
/// night dreamy"). Text, not an object: Anthropic's structured outputs refuse the answer's
/// grammar once it holds three more objects of five choices each (plan writer-looks, T3).
final transitionSchema = PortableSchema.text;

const timeStrengths = ['soft', 'normal', 'strong'];

/// A scene's look (format v5's `SceneLook`) as words: "clear moonlitNight soft lightOn:mimi".
/// Text, not an object: see [transitionSchema].
final sceneLookSchema = PortableSchema.text;

/// A toolkit entry of a scene, named for its steps: a preset id and its settings as text
/// ("colours #FFD1F0 #C9B8FF; motion cycle; speed 2"), read by `settingsOf`. Text, not one
/// field per setting: the answer's grammar stays small enough for every provider (T3).
final toolkitSchema = PortableSchema.object({
  'name': PortableSchema.text,
  'preset': PortableSchema.text,
  'settings': PortableSchema.text,
});

/// The staging fields of every step: the second target and the strength.
Map<String, Map<String, Object?>> stagingStepFields() => {
      'to': PortableSchema.text,
      'strength': PortableSchema.choice(stepStrengths),
    };

/// The staging fields of a scene.
Map<String, Map<String, Object?>> stagingSceneFields() => {
      'transition': transitionSchema,
      'look': sceneLookSchema,
      'washes': PortableSchema.list(toolkitSchema),
      'particles': PortableSchema.list(toolkitSchema),
    };

/// The staging fields of the story.
Map<String, Map<String, Object?>> stagingStoryFields() => {
      'moodLook': PortableSchema.text,
      'season': PortableSchema.text,
      'opening': transitionSchema,
      'closing': transitionSchema,
    };

/// The light words a target may name besides a place's own lights (the theater's light
/// kinds; `sun` and `moon` also the sky's own).
const lightKindWords = {
  'sun',
  'moon',
  'star',
  'lamp',
  'candle',
  'fire',
  'window',
  'rainbow',
  'magic',
  'otherLight',
};

/// The words a `focus` step's text may be.
final focusWords = [for (final f in FocusKind.values) f.name];

/// The built-in particles a `particles` step's text may name.
const builtInParticles = ['magic', 'impact', 'smoke'];

/// The staging part of the writer's instructions (Decision 3; the looks spike's toolkit check,
/// round 2's rules).
final stagingInstructions = '''
Looks and lights (ids only from the input's "Looks"; start from the tone's looks, then the story is king: choose per scene what fits, switch looks or lights off where that serves the story):
- Story: "moodLook" (the tone's, else the mood's; spookyButKind: spooky), "season" (none unless the story names or shows one), "opening" and "closing": the transitions from and into the dark, in transition words (no story text), e.g. "paperDissolve slow night soft".
- A transition is words, the kind first: fade, paperDissolve, iris, paperWipe, crossFade (between scenes only), cut, or pan (only onto a stage set's next screen; never the first scene); then pace quick/normal/slow, colour black/night/paper, edge crisp/soft/dreamy, a wipe's side. E.g. "iris slow night dreamy".
- A scene's "look" is words: its weather and time ids first, then only what differs: soft or strong (the night's strength), mood:<id> and season:<id> (else the story's), lightOn:<role> (the moonlight or low sun falls on it), lightsOff (nothing glows without a glow step), asDrawn (a drawn sun stays at night), variant ids (only when the text asks for one). E.g. "clear moonlitNight soft lightOn:mimi".
- "neutral" weather switches every look off, the mood's colours too: only with a reason (fair weather or indoors: "clear"). Thunder is "stormy", rain without it "rainy". Don't repeat a look with the toolkit (sunset already colours the sky, a season the stage, a glow its role).
- A light of a place or figure glows by itself; an optional one only with a glow step. A glow in a colour or "changing" makes a thing or character magical, when the story makes it magic. At a moonlit night a light from "moon" onto the scene's focus may help.
- Lighting steps. A target: a role id, a figure id, a place's light by name ("lamp", "window 2"), "sun", "moon", or "point" at x, y; "to" is a second target; strength soft, normal, strong ("off" puts a glow out):
  look: the look changes from here: text = the ids that change ("night rainy", "lightsOff", "lightsOn"), strength = the night's, seconds = how long. glow: who glows; text = a colour ("" = its own). focus: draws the eye to who for the next line; text glow, spotlight, shimmer or pointer. light: a directed light from who onto "to"; text = a colour. particles: from who; text magic (to "to"), impact, smoke, a particle preset or a scene's "particles" name. wash: text = a wash preset or a scene's "washes" name; who = the role it surrounds, or ""; amount = strength 0.1-0.6.
  effect also plays thunder, a rainbow, or a variant id ("lightning.forked"). end also stops glow, focus, wash, particles or "directed light" on who, or "lighting" (all). Glows, lights and washes last until their end, a new one on the target or the scene's end.
- Toolkit, sparingly (at most two uses a scene, most scenes none): a scene's "washes" and "particles" entries have a name (for the steps), a preset id or "", and "settings" ("key value; key value": what differs from the preset, or all without one). Wash: colours (2-5 "#RRGGBB"), region ${_names(WashRegion.values)}, motion ${_names(WashMotion.values)}, blend ${_names(WashBlend.values)}, speed 0-12 a minute, angle. Particles: shape ${_names(ParticleShape.values)} (sprite: copies of the figure "from"), colours (0-5), source ${_names(ParticleSource.values)}, speed 10-900 (stage 1600 wide), direction (0 right, 90 down, 270 up; -1: toward "to"), rate 1-60, reach 40-2400, lifetime 0 or 0.4-10, spread 0-360, gravity -600 to 1200 (negative rises), size 10-140, spin 0-8, burst yes/no, seconds 0 or 0.5-60.''';

String _names(List<Enum> values) => values.map((v) => v.name).join('/');
