// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../domain/story_request.dart' show paperPlace;
import 'staging_format.dart';
import '../../../script/script.dart' show ScriptLimits;
import 'story_llm_format.dart' show askedLimits;

// The writer's instructions (English, like every model instruction; the gateway puts the
// preamble of the audience a parent chose before them, so they name no audience themselves:
// plan audience-setting, live check). The task differs per request: write, change, repair.

/// The task of a first request: the whole story.
const writeTask = 'Write the whole story: a title, the mood, the look, the '
    'mood look, season, opening and closing, an outline (one entry per scene), '
    'the cast and all scenes with their looks and lights. Every "id" is "" '
    '(the app numbers the scenes).';

/// The task of a change round (Decision 7): the new outline and only what changes.
const changeTask = 'The family reviewed the story below and asks for the '
    'changes listed after it. Change only what the requests need. Answer with '
    'the title (keep it unless asked), the mood, the look, the mood look, '
    'season, opening and closing (keep them unless asked), the cast (every role '
    'of the story, with the same role ids), the new outline (every scene of the '
    'story in order: an existing scene keeps its "id"; a new scene has id "") '
    'and in "scenes" only the scenes you change or add: a changed scene with its '
    '"id", a new one with id "" and its number in the outline. Every scene you '
    'leave out of "scenes" stays exactly as it is; a scene you leave out of the '
    'outline is removed.';

/// The task of a repair round after a first answer.
const repairTask = 'The story below (fields at their unused value left out) '
    'breaks some rules of the stage. Fix exactly the problems listed after it '
    'and keep everything else; answer with the whole story in the same shape.';

/// The task of a repair round after a change round's answer.
const repairChangeTask = 'Your answer below (fields at their unused value '
    'left out), a change of the story, breaks '
    'some rules of the stage. Fix exactly the problems listed after it and keep '
    'everything else; answer again in the same shape: the title, mood, look, '
    'mood look, season, opening, closing, cast, the whole outline and only the '
    'changed or new scenes.';

/// The task of the stage step (LLM format 4, ADR-0038 decision 4; plan writer-pipeline): the
/// finished play becomes the script. What the stage shows follows the story (round 1b of the
/// story-quality evaluation: stage business that doesn't show the story was the most common
/// weakness).
const stageTask = 'Stage the play below: mood, look, mood look, season, '
    'opening and closing, an outline (one entry per scene), the cast and all '
    'scenes with their looks and lights. Every "id" is "" (the app numbers the '
    'scenes). Name each spoken line once, in the play\'s order; add no line '
    'and leave none out. A line "---" in the play starts a new scene. Square '
    'brackets say what the stage shows: turn each into steps, looks, lights '
    'and effects where it stands, between the lines around it; one that opens '
    'a scene with a time of day, weather or light is that scene\'s look and '
    'lights.\n'
    'The stage shows the story: what a line or a bracket says happens (someone '
    'comes, leaves, hides, falls, grows, hands something over; a light goes on '
    'or out; the weather turns) is a step right before or together with that '
    'line. A figure the story hasn\'t brought in yet is not in "start"; it '
    'enters when the story says so. Whoever speaks is on stage. No movement, '
    'light or effect the play gives no reason for.';

/// What a change round that only restages adds to [stageTask] (plan writer-pipeline, Decision
/// 6: a staging change reruns the stage step): what the stage shows changes, never what is
/// said.
const stageChangeTask = 'The family watched this play as it is outlined under '
    '"The staging so far" (without its steps) and asks for the changes to the '
    'staging listed after it. Stage the play again in full; keep the cast '
    'with its role ids and voices, the places, the looks and where the '
    'figures stand as they were, except where a request asks for something '
    'else.';

/// The task of a repair round after the stage step's answer.
const repairStageTask = 'The staging below (fields at their unused value left '
    'out) has the problems listed after it. Fix exactly those and keep '
    'everything else; answer with the whole staging in the same shape. A "say" '
    'step\'s text stays the number of its line.';

/// The writer's instructions with [task]: the single call that writes plot, lines and staging
/// at once (the fallback since the pipeline; plan writer-pipeline, Decision 10).
String storyInstructions({required String task}) => _instructions(
      intro: 'You write short puppet-theater stories for a family. The stage '
          'shows paper cut-out figures from the family\'s drawings in front of '
          'painted backgrounds. Keep the family\'s own lines word for word.',
      task: task,
      castName: 'the name shown in captions (at most ${askedLimits['name']} '
          'characters; in the story\'s language: a figure\'s name that is a '
          'word in another language becomes that word in the story\'s '
          'language, e.g. the figure "Igel" plays "Hedgehog" in an English '
          'story; a given name stays)',
      say: 'say: who speaks (a role id or "narrator"), text = one line, at '
          'most ${askedLimits['dialogue']} characters for a role, '
          '${askedLimits['narration']} for the narrator.',
      length: '- Length: 1 to 6 scenes; the whole story takes 30 to 90 seconds '
          'when played (about 150 spoken words per minute plus the '
          'movements), so keep it short: about 8 to 20 lines in all.',
      title: 'Title: at most ${askedLimits['title']} characters.',
      ids: 'Figures and stage sets marked optional come from the family\'s '
          'library: use only those that fit the family\'s wish (often a few, '
          'never all just because they are there) and leave the rest out; the '
          'family\'s own figures and places (not marked optional) stay at the '
          'heart of the story.',
    );

/// The stager's instructions with [task] (LLM format 4): the same stage, with every spoken
/// line named by its number instead of typed, and nothing about writing a story.
String stageInstructions({required String task}) => _instructions(
      intro: 'You stage short puppet-theater plays for a family: you turn a '
          'finished play into the script the stage plays. The stage shows '
          'paper cut-out figures from the family\'s drawings in front of '
          'painted backgrounds. The play\'s spoken lines are numbered (L1, L2, '
          '...); you never write or change a spoken word.',
      task: task,
      castName: 'the name shown in captions (the name the play gives the '
          'figure before its lines; the play may call a figure by a word of '
          'the story\'s language, e.g. the figure "Igel" as "Hedgehog": cast '
          'the figure it means)',
      say: 'say: who = the role of the figure named before the line\'s colon '
          '("Narrator": who "narrator"), text = the line\'s number and nothing '
          'else, e.g. "L4" (the app fills in the words). All lines of one '
          'figure are said by the same role.',
      length: '- Length: 1 to 6 scenes, as the play divides them. The lines '
          'take their time (about 150 spoken words per minute), the movements '
          'and pauses come on top: keep them brisk, the whole show stays '
          'under ${ScriptLimits.maxLength.inSeconds} seconds.',
      title: 'Title: the play\'s title, as it is written.',
      ids: 'Cast the figures the play brings in, each under the name the play '
          'gives it; a figure or stage set marked optional (from the family\'s '
          'library) only when the play uses it.',
    );

String _instructions(
        {required String intro,
        required String task,
        required String castName,
        required String say,
        required String length,
        required String title,
        required String ids}) =>
    '''
$intro

$task

The stage:
- A scene plays on one place: a screen id from the list below (e.g. "p1") or "$paperPlace" (an empty paper stage). Figures painted into a screen's picture never move or speak unless you cast them; figures standing on a screen are on stage only when you cast them and put them in "start".
- Cast: one entry per role: a short lowercase role id (letters only, e.g. "hoppel"), $castName, the figure id that plays it (e.g. "f2"), a voice (deep, normal, high). At most 6 roles. A figure plays only one role. The narrator is not a role (who "narrator").
- Positions: x from 0 (left edge) to 1 (right edge) is the figure's centre; y from 0 (top) to 1 (bottom) is where its feet are; the ground is usually at y 0.7 to 0.95. "size" 1 is a figure's usual size (as it stands in the stage set), 2 twice that.
- A scene: "start" lists the roles standing on stage when it begins (with the figure that plays the role in this scene, usually the cast figure, and where it looks: left or right). "steps" play one after the other. Every role that acts must be on stage (in "start" or after "enter") and must not enter twice. "transition" is how the scene opens. "journey" true: the background scrolls by at the scene's start (a walk or ride). "stageWish": one short sentence (at most ${askedLimits['stageWish']} characters) on what the stage should show that the steps can't (a figure that should look different, a shaking stage, ...), or "".
- Steps (unused fields: who "", to "", text "", x 0, y 0, side "none", seconds 0, amount 0, strength "normal", parts []):
  $say
  enter: who comes in from side (left, right, top or bottom) to x, y; amount = its size (0 = usual). exit: who leaves toward side. move: who walks to x, y (text "arc": in a bow, "roll": rolling over).
  wait: a pause of seconds. bounce: who jumps amount times (1-5). wiggle. spin: who spins amount turns (1-3). turn: who turns to look the other way. grow: who changes to amount times its size (0.3-3).
  transform: who turns into another figure (text = the new figure's id).
  effect: who (a role, or "stage") shows the effect named in text: an id from the input's "Effects", then plain words: its settings, soft or strong, slowly or quickly, a place (left, middle, ...); e.g. "weather:storm:rain strong", "light:lamp warm from left lightsource:lamp". Unknown words are kept. Light has a source and a side; name them: every light gets a tint (moonlight cold), a source ("lightsource:window 2", a role, scene for indirect light on everything, or sky) and its side (from left, right or above). A light never darkens: darkness is the night, dark:room or a change to them; dark:pitch-black only when the story needs total darkness. Figures cast shadows by themselves from a light with a lightsource or role (not scene, sky). shadow:looming is a role's big shadow on the wall (who is the role, even before it enters), shadow:passing one sweeping by, shadow:area a dark patch, shadow:none no shadow. No shadows in stageWish.
  States and changes: a scene "in the evening" (candlelight too), "at night" or "in a dark cellar" has that state (time:evening, time:night, dark:room) before its first line. A change of light while the story goes on ("night falls", "the sun rises", "the sun sets", "the lights go out") is one transition (transition:day-to-night, transition:sunrise, transition:sunset, transition:lights-out) inside the scene at the line where it happens, not a new scene with the other time. Weather, lights, states and shadows last until an "end" step, a new one of their kind or the scene's end; fall over, tilt, grow and shrink until figure:rest. Anything else goes into the stageWish.
  end: (who "stage") stops the lasting effect named in text: its id or a category ("weather", "light"). When a line says weather or a light stops mid-scene ("the rain stops", "der Regen hört auf"), write an "end" for it right there: a new light does not stop the weather.
  together: the steps in "parts" start at the same time (each by a different role, at most one "say" among them); the group ends when all of them have ended. Only here "parts" is not empty; parts have no "to" or "strength" (such steps stand alone).
  seconds: how long a move, enter, exit, wait or look change takes (0 = the default, at most 10).
- A scene's weather and time of day are its "look"; a state effect before its first line sets it too, later states and weather effects change it.
$stagingInstructions
$length
- $title Mood: calm, cheerful, exciting or spookyButKind (the effects play in it; a mood given below is the story's). Look: how the effects are drawn: crayon when the drawings are drawn with crayons, pencils or felt pens, paper for paint, collage, mixed or unknown, unless the family asks otherwise. Outline: one entry per scene in order, with its place and a summary of at most ${askedLimits['summary']} characters.
- Use only the figure ids and place ids given below. $ids''';
