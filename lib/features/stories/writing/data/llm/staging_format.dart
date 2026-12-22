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

/// How a scene opens, or how the show opens and ends.
final transitionSchema = PortableSchema.object({
  'kind': PortableSchema.choice(transitionKinds),
  'pace': PortableSchema.choice(transitionPaces),
  'colour': PortableSchema.choice(transitionColours),
  'edge': PortableSchema.choice(transitionEdges),
  'toward': PortableSchema.choice(transitionSides),
});

const timeStrengths = ['soft', 'normal', 'strong'];

/// A scene's look (format v5's `SceneLook`).
final sceneLookSchema = PortableSchema.object({
  'weather': PortableSchema.text,
  'time': PortableSchema.text,
  'timeStrength': PortableSchema.choice(timeStrengths),
  'mood': PortableSchema.text,
  'season': PortableSchema.text,
  'lightOn': PortableSchema.text,
  'lightSources': PortableSchema.choice(['auto', 'off']),
  'skyBodies': PortableSchema.choice(['auto', 'asDrawn']),
  'variants': PortableSchema.list(PortableSchema.text),
});

/// A colour wash of the toolkit, named for the scene's `wash` steps.
final washSchema = PortableSchema.object({
  'name': PortableSchema.text,
  'preset': PortableSchema.text,
  'colours': PortableSchema.list(PortableSchema.text),
  'region': PortableSchema.choice([for (final r in WashRegion.values) r.name]),
  'motion': PortableSchema.choice([for (final m in WashMotion.values) m.name]),
  'blend': PortableSchema.choice([for (final b in WashBlend.values) b.name]),
  'speed': PortableSchema.number,
  'angleDeg': PortableSchema.number,
});

/// Custom particles of the toolkit, named for the scene's `particles` steps.
final particlesSchema = PortableSchema.object({
  'name': PortableSchema.text,
  'preset': PortableSchema.text,
  'shape':
      PortableSchema.choice([for (final s in ParticleShape.values) s.name]),
  'colours': PortableSchema.list(PortableSchema.text),
  'source':
      PortableSchema.choice([for (final s in ParticleSource.values) s.name]),
  'speed': PortableSchema.number,
  'directionDeg': PortableSchema.number,
  'rate': PortableSchema.number,
  'reach': PortableSchema.number,
  'lifetime': PortableSchema.number,
  'spread': PortableSchema.number,
  'gravity': PortableSchema.number,
  'size': PortableSchema.number,
  'spin': PortableSchema.number,
  'burst': PortableSchema.boolean,
  'seconds': PortableSchema.number,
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
      'washes': PortableSchema.list(washSchema),
      'particles': PortableSchema.list(particlesSchema),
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
const stagingInstructions = '''
Looks and lights (ids only from the input's "Looks"; start from the tone's looks, then the story is king: choose per scene what fits, switch looks or lights off where that serves the story):
- Story: "moodLook" (the tone's, else the mood's: calm calm, cheerful cheerful, exciting exciting, spookyButKind spooky), "season" (none unless the story names one or a scene shows it), "opening" and "closing" (from and into dark).
- A transition: kind fade, paperDissolve, iris, paperWipe, crossFade (between scenes only), cut, or pan (only onto the next screen of a stage set; never the first scene); pace quick, normal or slow; colour black, night or paper; edge crisp, soft or dreamy; toward: a wipe's side, else "none".
- A scene's "look": weather, time (timeStrength soft, normal or strong counts at night), "mood" and "season" ("" = the story's), "lightOn" (the role the moonlight or low sun falls on, or ""), lightSources (auto, or off: none glows unless a glow lights it), skyBodies (auto: a drawn sun hides at night; asDrawn), "variants" (only when the text asks for one).
- "neutral" weather switches every look off, the mood's colours too: only with a reason (fair weather or indoors: "clear"). Thunder is "stormy", rain without it "rainy". Don't repeat a look with the toolkit (sunset already colours the sky, a season the stage, a glow its role).
- A light of a place or figure glows by itself; an optional one only with a glow step. A glow in a colour or "changing" makes a thing or character magical, when the story makes it magic. At a moonlit night a light from "moon" onto the scene's focus may help.
- Lighting steps. A target: a role id, a figure id, a place's light by name ("lamp", "window 2"), "sun", "moon", or "point" at x, y; "to" is a second target; strength soft, normal, strong ("off" puts a glow out):
  look: the look changes from here: text = the ids that change ("night rainy", "lightsOff", "lightsOn"), strength = the night's, seconds = how long. glow: who glows; text = a colour ("" = its own). focus: draws the eye to who for the next line; text glow, spotlight, shimmer or pointer. light: a directed light from who onto "to"; text = a colour. particles: from who; text magic (to "to"), impact, smoke, a particle preset or a scene's "particles" name. wash: text = a wash preset or a scene's "washes" name; who = the role it surrounds, or ""; amount = strength 0.1-0.6.
  effect also plays thunder and a rainbow, and a variant id as text ("lightning.forked") plays that variant. end also stops glow, focus, wash, particles or "directed light" on who, or "lighting" (all). Glows, lights and washes last until their end, a new one on the target or the scene's end.
- Toolkit, sparingly (at most two uses a scene, most scenes none): "washes" (name, preset or "", 2-5 colours "#RRGGBB", region, motion, blend, speed 0-12 a minute, angleDeg) and "particles" (name, preset or "", shape (sprite: copies of the figure "from"), 0-5 colours, source, speed 10-900 (stage 1600 wide), directionDeg (0 right, 90 down, 270 up; -1: toward "to"), rate 1-60, reach 40-2400, lifetime 0 or 0.4-10, spread 0-360, gravity -600 to 1200 (negative rises), size 10-140, spin 0-8, burst, seconds 0 or 0.5-60). Start from a preset and change it, or set every value.''';
