// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import 'story_inputs.dart';

// The prototype story writer's LLM format (plan story-generation-spike, T2, question 10): the
// request texts and schemas of the three flows and the change round, built with `ai_access`'s
// shared helpers ([PortableSchema], [AnswerReader]; no own copies), and the mapping of an answer
// to today's `StoryScript` (Decision 7): what today's format can't hold is played the nearest
// valid way and recorded as a format need. Lives in test/eval/ only: no `ScriptAuthor` in lib/.

/// The longest text stored per answer field, in code points (question 9: measured, then set).
/// Far above what the instructions ask for ([askedLimits]); never cut (owner, 2026-12-15).
const storyFieldLimits = <String, int>{
  'title': 1000,
  'name': 1000,
  'summary': 2000,
  'text': 2000,
  'stageWish': 2000,
};

/// What the instructions ask for per field, in characters.
const askedLimits = <String, int>{
  'title': 40,
  'name': 30,
  'summary': 160,
  'narration': 160,
  'dialogue': 120,
  'stageWish': 160,
};

/// The answer's token cap: room for a whole story with the model's reasoning.
const storyMaxOutputTokens = 16000;

// ---------------------------------------------------------------------------------------------
// Schemas (portable subset; every field required, placeholders instead of null).

const actions = [
  'say',
  'enter',
  'exit',
  'move',
  'wait',
  'bounce',
  'wiggle',
  'spin',
  'turn',
  'grow',
  'transform',
  'effect',
];

const sides = ['left', 'right', 'top', 'bottom', 'none'];
const transitions = ['curtain', 'fade', 'cut', 'pan'];
const voices = ['deep', 'normal', 'high'];

final stepSchema = PortableSchema.object({
  'action': PortableSchema.choice(actions),
  'who': PortableSchema.text,
  'text': PortableSchema.text,
  'x': PortableSchema.number,
  'y': PortableSchema.number,
  'side': PortableSchema.choice(sides),
  'seconds': PortableSchema.number,
  'amount': PortableSchema.number,
  'withPrevious': PortableSchema.boolean,
});

final startSchema = PortableSchema.object({
  'role': PortableSchema.text,
  'figure': PortableSchema.text,
  'x': PortableSchema.number,
  'y': PortableSchema.number,
  'size': PortableSchema.number,
  'looks': PortableSchema.choice(['left', 'right']),
});

final sceneSchema = PortableSchema.object({
  'scene': PortableSchema.integer,
  'place': PortableSchema.text,
  'transition': PortableSchema.choice(transitions),
  'journey': PortableSchema.boolean,
  'start': PortableSchema.list(startSchema),
  'steps': PortableSchema.list(stepSchema),
  'stageWish': PortableSchema.text,
});

final castSchema = PortableSchema.object({
  'role': PortableSchema.text,
  'name': PortableSchema.text,
  'figure': PortableSchema.text,
  'voice': PortableSchema.choice(voices),
});

final outlineSchema = PortableSchema.object({
  'scene': PortableSchema.integer,
  'place': PortableSchema.text,
  'summary': PortableSchema.text,
});

/// Flow c and the change round: outline and all scenes in one answer.
final storySchema = PortableSchema.object({
  'title': PortableSchema.text,
  'outline': PortableSchema.list(outlineSchema),
  'cast': PortableSchema.list(castSchema),
  'scenes': PortableSchema.list(sceneSchema),
});

/// Flow b, step 1: the outline for the family's approval.
final planSchema = PortableSchema.object({
  'title': PortableSchema.text,
  'outline': PortableSchema.list(outlineSchema),
  'cast': PortableSchema.list(castSchema),
});

/// Flow b, step 2: the scenes of an approved outline.
final scenesSchema = PortableSchema.object({
  'scenes': PortableSchema.list(sceneSchema),
});

/// Flow a: one scene per call.
final nextSceneSchema = PortableSchema.object({
  'title': PortableSchema.text,
  'cast': PortableSchema.list(castSchema),
  'scene': sceneSchema,
  'isLast': PortableSchema.boolean,
});

// ---------------------------------------------------------------------------------------------
// Instructions and the input as text.

String _languageName(String language) =>
    language == 'de' ? 'German' : 'English';

/// The writer's instructions (English, like all model instructions; the kid-safe preamble comes
/// first from the gateway).
String storyInstructions(String language, {required String task}) => '''
You write short puppet-theater stories for a young child and their family. The stage shows paper cut-out figures from the child's drawings in front of painted backgrounds. Write in ${_languageName(language)} (titles, names, lines, outline). Keep the family's own lines word for word.

$task

The stage:
- A scene plays on one place (its id, e.g. "s1" or "b2"). Figures painted into a place's picture never move or speak unless you cast them.
- Cast: one entry per role: a short lowercase role id (letters only, e.g. "hoppel"), the name shown in captions, the figure id that plays it, a voice (deep, normal, high). At most 6 roles. A figure may play only one role. The narrator is not a role (who "narrator").
- Positions: x from 0 (left edge) to 1 (right edge) is the figure's centre; y from 0 (top) to 1 (bottom) is where its feet are. The ground is usually at y 0.7 to 0.95. "size" 1 is the size it is drawn in its picture.
- A scene: "start" lists the roles standing on stage when it begins (with the figure that plays the role in this scene, usually the cast figure). "steps" play one after the other. Every role that acts must be on stage (in "start" or after "enter") and must not enter twice. "transition" is how the scene opens: curtain, fade, cut, or pan (only when the scene moves on to the next screen of a stage set; never for the first scene). "journey" true: the background scrolls by at the scene's start (a walk or ride). "stageWish": one short sentence on what the stage should show that the steps can't (a change of light or weather, a figure that should look different, ...), or "".
- Steps (unused fields: text "", x 0, y 0, side "none", seconds 0, amount 0):
  say: who speaks (role id or "narrator"), text = one line, at most ${askedLimits['dialogue']} characters for a role, ${askedLimits['narration']} for the narrator.
  enter: who comes in from side (left, right, top or bottom) to x, y. exit: who leaves toward side. move: who walks to x, y.
  wait: a pause of seconds. bounce: who jumps amount times (1-5). wiggle. spin: who spins amount turns (1-3). turn: who turns to look the other way. grow: who changes to amount times its size (0.5-2).
  transform: who turns into another figure (text = the new figure's id). effect: who (a role, or "stage" for the whole stage) shows an effect named in text (e.g. shake, fall over, squash, sparkle, night falls, rain starts).
  seconds: how long a move, enter, exit or wait takes (0 = the default, at most 10). withPrevious true: starts together with the step before (never two lines together, never one role twice together).
- Length: 1 to 6 scenes; the whole story takes 30 to 90 seconds when played (about 150 spoken words per minute plus the movements), so keep it short: about 8 to 20 lines in all.
- Title: at most ${askedLimits['title']} characters. Outline: one entry per scene, a summary of at most ${askedLimits['summary']} characters.
- Use only the figure ids and place ids given below.''';

/// The figure and place ids [story] (an answer as written) uses: its cast's and scenes'
/// figures (transformations included) and its scenes' and outline's places.
({Set<String> figures, Set<String> places}) usedIds(
    Map<String, Object?> story) {
  final figures = <String>{}, places = <String>{};
  Iterable<Map<Object?, Object?>> maps(Object? list) =>
      list is List ? list.whereType<Map<Object?, Object?>>() : const [];
  for (final c in maps(story['cast'])) {
    if (c['figure'] case final String f) figures.add(f);
  }
  for (final o in maps(story['outline'])) {
    if (o['place'] case final String p) places.add(p);
  }
  for (final scene in [
    ...maps(story['scenes']),
    ...maps([story['scene']])
  ]) {
    if (scene['place'] case final String p) places.add(p);
    for (final s in maps(scene['start'])) {
      if (s['figure'] case final String f) figures.add(f);
    }
    for (final s in maps(scene['steps'])) {
      if (s['action'] == 'transform' && s['text'] is String) {
        figures.add(s['text']! as String);
      }
    }
  }
  return (figures: figures, places: places);
}

/// The input as the request's text: places, figures with their metadata, the family's prompt.
/// With [only] (a follow-up request on a story), just the places and figures the story uses,
/// so a large library still fits the gateway's text limit next to the story.
String describeInput(StoryInput input, StoryPrompt prompt,
    {({Set<String> figures, Set<String> places})? only}) {
  final out = StringBuffer();
  String num2(double v) => v.toStringAsFixed(2);
  String quote(String? s) => s == null || s.isEmpty ? '(none)' : '"$s"';
  switch (input.kind) {
    case InputKind.stageSet || InputKind.path:
      out.writeln('Stage set ${quote(input.title)}, setting: '
          '${quote(input.setting)}. Its screens are the places; a story plays '
          'them in order (it may use fewer or come back).');
    case InputKind.library:
      out.writeln('No stage set: choose places and figures from the family\'s '
          'library below.');
    case InputKind.photos:
      out.writeln('No stage set: the photos the family just scanned. Choose '
          'places and figures from them.');
  }
  out.writeln();
  out.writeln(only == null ? 'Places:' : 'Places (those the story uses):');
  for (final place in input.places) {
    if (only != null && !only.places.contains(place.id)) continue;
    final kind = place.id.startsWith('s')
        ? 'screen ${place.id.substring(1)} of the stage set'
            '${place.way == null ? '' : ', the way in goes ${place.way} from the screen before'}'
        : 'background';
    out.writeln('- ${place.id}: $kind, painted from the drawing '
        '${quote(place.photo.analysis.drawing.title)} (setting '
        '${quote(place.photo.setting)}).');
    final painted = place.painted;
    if (painted.isNotEmpty) {
      out.writeln('  Painted into the picture: '
          '${painted.map((f) => '${f.id} ${quote(f.name)} at x ${num2(f.x)}, y ${num2(f.y)}').join('; ')}.');
    }
    if (place.placed.isNotEmpty) {
      out.writeln('  Standing on it as drawn: '
          '${place.placed.map((f) => '${f.id} at x ${num2(f.x)}, y ${num2(f.y)}').join('; ')}.');
    }
  }
  out.writeln();
  out.writeln('${only == null ? 'Figures' : 'Figures (those the story uses)'} '
      '(id: name; what it is; role; voice; size; looks; description; tags):');
  final listed = <String>{};
  void figure(InputFigure f, {bool painted = false}) {
    if (only != null && !only.figures.contains(f.id)) return;
    if (!listed.add(f.id)) return;
    final d = f.data;
    out.writeln('- ${f.id}: ${quote(f.name)}; ${d.what ?? '?'}; '
        '${painted ? 'fixed, painted into its place (casting it makes it act)' : f.role.name}; '
        '${f.makesSounds ? 'speaks or makes sounds' : 'silent'}; '
        '${d.sizeClass?.name ?? '?'}; looks ${f.looks}; ${d.summary ?? ''}; '
        '${d.tags.prefixed.join(', ')}');
  }

  for (final f in input.figures) {
    figure(f,
        painted:
            input.kind == InputKind.stageSet || input.kind == InputKind.path
                ? !f.takenOut
                : false);
  }
  for (final place in input.places) {
    for (final f in place.painted) {
      figure(f, painted: true);
    }
  }
  for (final link in input.sameBeing) {
    out.writeln();
    out.writeln('The family marked these figures as the same being (one '
        'character drawn twice): ${link.map((f) => f.id).join(' and ')}.');
  }
  if (only != null) {
    // Narrowed for size, but every id stays choosable: a repair of an unknown id or a change
    // that brings in a new figure needs them.
    final otherPlaces = [
      for (final place in input.places)
        if (!only.places.contains(place.id))
          '${place.id} ${quote(place.photo.analysis.drawing.title)}',
    ];
    final otherFigures = <String>[];
    final seen = <String>{...listed};
    for (final f in [
      ...input.figures,
      for (final place in input.places) ...place.painted,
    ]) {
      if (seen.add(f.id)) otherFigures.add('${f.id} ${quote(f.name)}');
    }
    if (otherPlaces.isNotEmpty) {
      out.writeln();
      out.writeln('Other places it may use: ${otherPlaces.join('; ')}.');
    }
    if (otherFigures.isNotEmpty) {
      out.writeln();
      out.writeln('Other figures it may use: ${otherFigures.join('; ')}.');
    }
  }
  out.writeln();
  out.writeln('The family asks for (${_languageName(prompt.language)}): '
      '${prompt.text}');
  return out.toString();
}

/// A request through the gateway: text only, the story slot's schema and limits.
AiRequest storyRequest(String instructions, String text, String schemaName,
        Map<String, Object?> schema) =>
    AiRequest(
      // Only the vision slot exists today (ADR-0016 item 6); a text slot for stories is a
      // finding of this spike. The eval sets the model per run.
      slot: AiModelSlot.vision,
      instructions: instructions,
      parts: [AiText(text)],
      schemaName: schemaName,
      jsonSchema: schema,
      maxOutputTokens: storyMaxOutputTokens,
      fieldLimits: storyFieldLimits,
    );

/// Flow c: outline and all scenes in one call.
AiRequest oneCallRequest(StoryInput input, StoryPrompt prompt) => storyRequest(
    storyInstructions(prompt.language,
        task: 'Write the whole story: a title, an outline (one entry per '
            'scene), the cast and all scenes.'),
    describeInput(input, prompt),
    'story',
    storySchema);

/// Flow b, step 1.
AiRequest planRequest(StoryInput input, StoryPrompt prompt) => storyRequest(
    storyInstructions(prompt.language,
        task: 'Plan the story only: a title, an outline (one entry per scene, '
            'with its place) and the cast. The family approves the outline '
            'before the scenes are written.'),
    describeInput(input, prompt),
    'story_plan',
    planSchema);

/// Flow b, step 2: the scenes of the approved [plan] (the plan answer as written).
AiRequest scenesRequest(
        StoryInput input, StoryPrompt prompt, Map<String, Object?> plan) =>
    storyRequest(
        storyInstructions(prompt.language,
            task: 'Write all scenes of the approved outline below, one scene '
                'per outline entry, with its cast.'),
        '${describeInput(input, prompt, only: usedIds(plan))}\nApproved outline and cast:\n'
            '${jsonEncode(plan)}\n',
        'story_scenes',
        scenesSchema);

/// Flow a: the next scene after [sofar] (null for the first).
AiRequest nextSceneRequest(
        StoryInput input, StoryPrompt prompt, Map<String, Object?>? sofar) =>
    storyRequest(
        storyInstructions(prompt.language,
            task: sofar == null
                ? 'Write the story scene by scene. Now write its title, the '
                    'cast so far and the first scene only; isLast true if the '
                    'story ends with it.'
                : 'Write the story scene by scene. The story so far is below. '
                    'Write the next scene only; keep the title, and repeat the '
                    'cast (you may add roles). isLast true if the story ends '
                    'with this scene.'),
        '${describeInput(input, prompt)}'
            '${sofar == null ? '' : '\nThe story so far:\n${jsonEncode(sofar)}\n'}',
        'story_scene',
        nextSceneSchema);

/// The change round: the whole [story] (an answer as written) with the family's [requests]
/// by scene number; the answer is the whole story again.
AiRequest changeRequest(StoryInput input, StoryPrompt prompt,
        Map<String, Object?> story, Map<int, String> requests) =>
    storyRequest(
        storyInstructions(prompt.language,
            task: 'The family reviewed the story below and asks for changes. '
                'Change only the scenes named in the change requests (and only '
                'as much as they need); copy every other scene exactly as it '
                'is. Answer with the whole story.'),
        '${describeInput(input, prompt, only: usedIds(story))}\nThe story:\n${jsonEncode(story)}\n\n'
            'Change requests:\n'
            '${requests.entries.map((e) => '- Scene ${e.key}: ${e.value}').join('\n')}\n',
        'story',
        storySchema);

/// The repair round: [answer] (the whole story) failed the checks for [problems].
AiRequest repairRequest(StoryInput input, StoryPrompt prompt,
        Map<String, Object?> answer, List<String> problems) =>
    storyRequest(
        storyInstructions(prompt.language,
            task: 'The story below breaks some rules of the stage. Fix exactly '
                'these problems and keep everything else; answer with the '
                'whole story.'),
        '${describeInput(input, prompt, only: usedIds(answer))}\nThe story:\n${jsonEncode(answer)}\n\n'
            'Problems:\n${problems.map((p) => '- $p').join('\n')}\n',
        'story',
        storySchema);

// ---------------------------------------------------------------------------------------------
// Reading an answer.

final class DraftCast {
  DraftCast(this.role, this.name, this.figure, this.voice);

  final String role, name, figure;
  final String? voice;
}

final class DraftStart {
  DraftStart(this.role, this.figure, this.x, this.y, this.size, this.looks);

  final String role, figure;
  final double x, y, size;
  final String? looks;
}

final class DraftStep {
  DraftStep(this.action, this.who, this.text, this.x, this.y, this.side,
      this.seconds, this.amount, this.withPrevious);

  final String? action;
  final String who, text;
  final double x, y, seconds, amount;
  final String? side;
  final bool withPrevious;
}

final class DraftScene {
  DraftScene(this.number, this.place, this.transition, this.journey, this.start,
      this.steps, this.stageWish);

  final int number;
  final String place;
  final String? transition;
  final bool journey;
  final List<DraftStart> start;
  final List<DraftStep> steps;
  final String stageWish;
}

/// One answer read as written (nothing cut or dropped: what can't be read stays in [extras]).
final class DraftStory {
  DraftStory(this.title, this.outline, this.cast, this.scenes, this.extras);

  final String title;
  final List<({int scene, String place, String summary})> outline;
  final List<DraftCast> cast;
  final List<DraftScene> scenes;
  final Map<String, Object?> extras;
}

double _number(AnswerReader r, String key) {
  final value = r.take(key);
  if (value is num && value.isFinite) return value.toDouble();
  r.keep(key);
  return 0;
}

List<Map<Object?, Object?>> _objects(AnswerReader r, String key) {
  final value = r.take(key);
  if (value is! List) {
    r.keep(key);
    return const [];
  }
  return [
    for (final item in value)
      if (item is Map) item,
  ];
}

/// [key] as a word as written; any other value is kept as an extra (never a crash).
String? _word(AnswerReader r, String key) {
  final value = r.take(key);
  if (value is String) return value;
  r.keep(key);
  return null;
}

DraftScene readScene(Map<Object?, Object?> json) {
  final r = AnswerReader(json);
  return DraftScene(
    r.integer('scene') ?? 0,
    r.text('place') ?? '',
    _word(r, 'transition'),
    r.flag('journey') ?? false,
    [
      for (final s in _objects(r, 'start'))
        () {
          final sr = AnswerReader(s);
          return DraftStart(
              sr.text('role') ?? '',
              sr.text('figure') ?? '',
              _number(sr, 'x'),
              _number(sr, 'y'),
              _number(sr, 'size'),
              _word(sr, 'looks'));
        }(),
    ],
    [
      for (final s in _objects(r, 'steps'))
        () {
          final sr = AnswerReader(s);
          return DraftStep(
              _word(sr, 'action'),
              sr.text('who') ?? '',
              sr.text('text') ?? '',
              _number(sr, 'x'),
              _number(sr, 'y'),
              _word(sr, 'side'),
              _number(sr, 'seconds'),
              _number(sr, 'amount'),
              sr.flag('withPrevious') ?? false);
        }(),
    ],
    r.text('stageWish') ?? '',
  );
}

List<DraftCast> readCast(AnswerReader r) => [
      for (final c in _objects(r, 'cast'))
        () {
          final cr = AnswerReader(c);
          return DraftCast(cr.text('role') ?? '', cr.text('name') ?? '',
              cr.text('figure') ?? '', _word(cr, 'voice'));
        }(),
    ];

/// A whole-story answer (flow c, the change round, the repair round, or one assembled from
/// flows a and b).
DraftStory readStory(Map<String, Object?> json) {
  final r = AnswerReader(json);
  return DraftStory(
    r.text('title') ?? '',
    [
      for (final o in _objects(r, 'outline'))
        () {
          final or = AnswerReader(o);
          return (
            scene: or.integer('scene') ?? 0,
            place: or.text('place') ?? '',
            summary: or.text('summary') ?? '',
          );
        }(),
    ],
    readCast(r),
    [for (final s in _objects(r, 'scenes')) readScene(s)],
    r.extras,
  );
}

// ---------------------------------------------------------------------------------------------
// Mapping to today's script (Decision 7).

/// The id of the plate a scene stands on: the photo with its taken-out figures painted out, and
/// the painted figures the story casts ([removed], finding indexes) too.
String plateRef(String photo, Iterable<int> removed) {
  final sorted = removed.toSet().toList()..sort();
  return sorted.isEmpty ? 'plate:$photo' : 'plate:$photo:${sorted.join(',')}';
}

/// What the mapping made of an answer.
final class MappedStory {
  MappedStory(this.script, this.needs, this.problems);

  final StoryScript script;

  /// Format needs (question 10): what the answer asked for that today's format can't hold,
  /// played the nearest valid way. Keys like `cast over 4`, values: how often.
  final Map<String, int> needs;

  /// The answer's own mistakes beyond the script's rules (an unknown figure or place): blocking.
  final List<String> problems;
}

/// [story] as today's script for [input] (Decision 7).
MappedStory mapStory(DraftStory story, StoryInput input) {
  final needs = <String, int>{};
  final problems = <String>[];
  void need(String what) => needs[what] = (needs[what] ?? 0) + 1;

  String roleId(String role) {
    final id = role.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
    return id.isEmpty ? 'role' : id;
  }

  // Roles: the cast's figure, plus a second member for a role played by another figure in a
  // later scene (today one figure per role).
  final castFigure = <String, String>{};
  final names = <String, String>{};
  final voiceOf = <String, String?>{};
  for (final c in story.cast) {
    final id = roleId(c.role);
    castFigure.putIfAbsent(id, () => c.figure);
    names.putIfAbsent(id, () => c.name.isEmpty ? c.role : c.name);
    voiceOf.putIfAbsent(id, () => c.voice);
  }
  // Members by (role, figure); usage counts decide who stays within the cap.
  final members = <(String, String)>[];
  final usage = <(String, String), int>{};
  (String, String) member(String role, String figure) {
    final key = (role, figure.isEmpty ? castFigure[role] ?? '' : figure);
    if (!members.contains(key)) members.add(key);
    usage[key] = (usage[key] ?? 0) + 1;
    return key;
  }

  // Which member plays each role, per scene.
  final playing = <int, Map<String, (String, String)>>{};
  for (final (s, scene) in story.scenes.indexed) {
    final map = playing[s] = {};
    for (final start in scene.start) {
      final role = roleId(start.role);
      map[role] = member(role, start.figure);
    }
    for (final step in scene.steps) {
      if (step.who == 'narrator' || step.who == 'stage') continue;
      final role = roleId(step.who);
      // A role neither cast nor placed stays unknown (validation reports it).
      if (map[role] == null && !castFigure.containsKey(role)) continue;
      map[role] ??= member(role, castFigure[role]!);
      usage[map[role]!] = (usage[map[role]!] ?? 0) + 1;
    }
  }
  final byRole = <String, List<(String, String)>>{};
  for (final m in members) {
    (byRole[m.$1] ??= []).add(m);
  }
  if (byRole.values.any((ms) => ms.length > 1)) {
    need('a role played by another figure in a later scene');
  }
  if (byRole.length > ScriptLimits.maxCharacters) need('more than 4 roles');
  final kept = ([...members]..sort((a, b) => usage[b]!.compareTo(usage[a]!)))
      .take(ScriptLimits.maxCharacters)
      .toSet();
  if (members.length > ScriptLimits.maxCharacters &&
      byRole.length <= ScriptLimits.maxCharacters) {
    need('more than 4 cast members (with figure changes)');
  }
  final memberId = <(String, String), RoleId>{};
  final seenRoles = <String, int>{};
  for (final m in members.where(kept.contains)) {
    final n = seenRoles[m.$1] = (seenRoles[m.$1] ?? 0) + 1;
    memberId[m] = RoleId(n == 1 ? m.$1 : '${m.$1}_$n');
  }

  InputFigure? figureOf(String id) {
    final f = input.figure(id);
    if (f == null && id.isNotEmpty) problems.add('unknown figure "$id"');
    return f;
  }

  final cast = <CastMember>[
    for (final m in members.where(kept.contains))
      CastMember(
        id: memberId[m]!,
        name: names[m.$1] ?? m.$1,
        figure: FigureRef(m.$2),
        voice: switch (voiceOf[m.$1]) {
          'deep' => const Voice(pitch: 0.8),
          'high' => const Voice(pitch: 1.25),
          _ => Voice.standard,
        },
      ),
  ];
  for (final m in members) {
    figureOf(m.$2);
  }

  final scenes = <Scene>[];
  for (final (s, draft) in story.scenes.indexed) {
    final place = input.place(draft.place);
    if (place == null) {
      problems.add('scene ${s + 1}: unknown place "${draft.place}"');
    }
    final roles = playing[s]!;
    RoleId? idOf(String who) {
      final m = roles[roleId(who)];
      return m == null ? RoleId(roleId(who)) : memberId[m];
    }

    // The base size of each member: its size in its own picture.
    double baseScale(String role) {
      final m = roles[role];
      final f = m == null ? null : input.figure(m.$2);
      return f?.scale ?? 1.0;
    }

    double clampScale(double v, String what) {
      if (v < ScriptLimits.minScale || v > ScriptLimits.maxScale) {
        need('a size outside 0.5-2 ($what)');
      }
      return v.clamp(ScriptLimits.minScale, ScriptLimits.maxScale);
    }

    final onStage = <Placement>[];
    final resize = <TimelineStep>[];
    for (final start in draft.start) {
      final id = idOf(start.role);
      if (id == null) continue; // over the cap
      onStage.add(Placement(
          role: id,
          at: StagePoint(start.x, start.y),
          facing: start.looks == 'left' ? Facing.left : Facing.right));
      final size =
          (start.size <= 0 ? 1.0 : start.size) * baseScale(roleId(start.role));
      if ((size - 1).abs() > 0.05) {
        need('a starting size (placement scale)');
        resize.add(ScaleStep(id, clampScale(size, 'start'),
            duration: const Duration(milliseconds: 400)));
      }
    }

    Duration secondsOr(double seconds, Duration fallback) => seconds <= 0
        ? fallback
        : Duration(milliseconds: (seconds * 1000).round());
    StageSide sideOf(String? side, double x) {
      if (side == 'top' || side == 'bottom') {
        need('a way in or out up or down');
        return x < 0.5 ? StageSide.left : StageSide.right;
      }
      return side == 'right' ? StageSide.right : StageSide.left;
    }

    // Plates: the cast's painted figures of this place's photo are painted out too.
    final removed = <int>{
      if (place != null)
        for (final m in roles.values)
          if (input.figure(m.$2) case final f?
              when f.photo == place.photo.name && !f.takenOut)
            f.finding,
    };
    final plate = place == null
        ? Backdrop.paper
        : ImageBackdrop(DrawingRef(plateRef(place.photo.name, removed)));

    final steps = <TimelineStep>[];
    final groups = <List<TimelineStep>>[];
    for (final step in draft.steps) {
      final mapped = <TimelineStep>[];
      final who = step.who;
      final isNarrator = who == 'narrator' || who.isEmpty;
      final id = isNarrator ? null : idOf(who);
      final dropped = !isNarrator && who != 'stage' && id == null;
      switch (step.action) {
        case 'say':
          if (dropped) {
            mapped.add(SayStep(const Narrator(),
                '${names[roleId(who)] ?? who}: ${step.text}'));
          } else {
            mapped.add(SayStep(
                isNarrator ? const Narrator() : RoleSpeaker(id!), step.text));
          }
        case 'enter' when id != null:
          mapped.add(EnterStep(id, StagePoint(step.x, step.y),
              from: sideOf(step.side, step.x),
              duration: secondsOr(step.seconds, TimingDefaults.enter)));
          final size = baseScale(roleId(who));
          if ((size - 1).abs() > 0.05) {
            need('a size when entering (placement scale)');
            mapped.add(ScaleStep(id, clampScale(size, 'enter'),
                duration: const Duration(milliseconds: 400)));
          }
        case 'exit' when id != null:
          mapped.add(ExitStep(id,
              toward: sideOf(step.side, step.x),
              duration: secondsOr(step.seconds, TimingDefaults.exit)));
        case 'move' when id != null:
          mapped.add(MoveStep(id, StagePoint(step.x, step.y),
              duration: secondsOr(step.seconds, TimingDefaults.move)));
        case 'wait':
          mapped.add(
              WaitStep(secondsOr(step.seconds, const Duration(seconds: 1))));
        case 'bounce' when id != null:
          mapped.add(BounceStep(id,
              times: step.amount <= 0 ? 2 : step.amount.round()));
        case 'wiggle' when id != null:
          mapped.add(WiggleStep(id));
        case 'spin' when id != null:
          mapped.add(
              SpinStep(id, turns: step.amount <= 0 ? 1 : step.amount.round()));
        case 'turn' when id != null:
          mapped.add(FlipStep(id));
        case 'grow' when id != null:
          mapped.add(ScaleStep(
              id,
              clampScale(
                  (step.amount <= 0 ? 1.5 : step.amount) *
                      baseScale(roleId(who)),
                  'grow')));
        case 'transform' when id != null:
          need('a figure change within a scene (transformation)');
          mapped.add(SpinStep(id, turns: 2));
        case 'effect':
          final effect = step.text.toLowerCase();
          if (isNarrator || who == 'stage' || id == null) {
            need('a stage effect (${_effectKind(effect)})');
          } else {
            need('an action effect on a figure');
            mapped.add(switch (effect) {
              _ when effect.contains('hop') || effect.contains('jump') =>
                BounceStep(id),
              _ when effect.contains('spin') => SpinStep(id),
              _ when effect.contains('grow') => ScaleStep(
                  id, clampScale(1.5 * baseScale(roleId(who)), 'effect')),
              _ when effect.contains('shrink') => ScaleStep(
                  id, clampScale(0.7 * baseScale(roleId(who)), 'effect')),
              _ => WiggleStep(id),
            });
          }
        default:
          // A role over the cap, or an action this format doesn't know: nothing on stage.
          if (!dropped) need('an unknown action "${step.action}"');
      }
      // Only the step itself joins the step before; what the mapping adds after it (a size
      // after entering) follows on its own.
      for (final (i, mappedStep) in mapped.indexed) {
        if (i == 0 && step.withPrevious && groups.isNotEmpty) {
          groups.last.add(mappedStep);
        } else {
          groups.add([mappedStep]);
        }
      }
    }
    for (final group in groups) {
      steps.add(group.length == 1 ? group.single : TogetherStep(group));
    }
    if (draft.stageWish.trim().isNotEmpty) need('a stage wish');

    final transition = switch (draft.transition) {
      'fade' => const Fade(),
      'cut' => const Cut(),
      'pan' => Pan(
          toward: place?.way == 'left'
              ? StageDirection.left
              : StageDirection.right),
      _ => const Curtain(),
    };
    Travel? travel;
    if (draft.journey) {
      need('a journey (scrolling background)');
      travel = Travel(tile: plate, screens: 2);
    }
    scenes.add(Scene(
      id: 'scene_${s + 1}',
      transition: transition,
      backdrop: plate,
      onStage: onStage,
      travel: travel,
      timeline: [
        if (resize.length == 1) resize.single,
        if (resize.length > 1) TogetherStep(resize),
        ...steps,
      ],
    ));
  }
  return MappedStory(StoryScript(cast: cast, scenes: scenes), needs, problems);
}

String _effectKind(String effect) {
  if (RegExp(r'night|dark|nacht|dunkel|day|morning|tag|sun|sonne|light|licht')
      .hasMatch(effect)) {
    return 'light: day, night';
  }
  if (RegExp(
          r'rain|storm|thunder|lightning|snow|wind|regen|gewitter|blitz|donner|schnee|wolke|cloud')
      .hasMatch(effect)) {
    return 'weather';
  }
  if (RegExp(
          r'sparkle|glitter|glitz|magic|zauber|funkel|glow|leucht|rainbow|regenbogen')
      .hasMatch(effect)) {
    return 'sparkle, magic';
  }
  return 'other';
}

/// The repair round's problem list for an invalid [validation] and the mapping's [problems].
List<String> describeProblems(
    ScriptValidation validation, List<String> problems, StoryScript script) {
  final out = [...problems];
  if (validation case InvalidScript(:final issues)) {
    for (final issue in issues.where((i) => i.kind.blocking)) {
      final where = [
        if (issue.scene != null) 'scene ${issue.scene! + 1}',
        if (issue.part == ScenePart.timeline && issue.index != null)
          'step ${issue.index! + 1}',
        if (issue.part == ScenePart.onStage) 'start',
        if (issue.part == ScenePart.transition) 'transition',
        if (issue.role != null) 'role "${issue.role!.value}"',
      ].join(', ');
      out.add('${where.isEmpty ? '' : '$where: '}${_hint(issue.kind)}');
    }
  }
  return out;
}

String _hint(ScriptIssueKind kind) => switch (kind) {
      ScriptIssueKind.tooLong =>
        'the story is longer than 90 seconds: fewer or shorter lines, fewer steps',
      ScriptIssueKind.tooManyScenes => 'more than 6 scenes',
      ScriptIssueKind.tooManyCharacters => 'more than 4 roles',
      ScriptIssueKind.noScenes => 'no scene',
      ScriptIssueKind.emptyScene => 'a scene without steps',
      ScriptIssueKind.panWithoutPreviousScene =>
        'the first scene can\'t open with a pan',
      ScriptIssueKind.unknownRole => 'a role that is not in the cast',
      ScriptIssueKind.duplicatePlacement => 'a role placed twice in "start"',
      ScriptIssueKind.positionOutOfRange => 'x or y outside 0..1',
      ScriptIssueKind.roleAlreadyOnStage =>
        'the role enters but is already on stage',
      ScriptIssueKind.roleNotOnStage =>
        'the role acts but is not on stage (put it in "start" or let it enter first)',
      ScriptIssueKind.emptyLine => 'an empty line',
      ScriptIssueKind.durationOutOfRange => 'seconds outside 0..10',
      ScriptIssueKind.parameterOutOfRange =>
        'amount out of range (bounce 1-5, spin 1-3, grow 0.5-2)',
      ScriptIssueKind.togetherMultipleLines =>
        'two lines start together (withPrevious)',
      ScriptIssueKind.togetherRoleConflict =>
        'one role does two things together (withPrevious)',
      _ => kind.name,
    };

// ---------------------------------------------------------------------------------------------
// Measures.

/// Lengths per field in code points (question 9): title, outline summaries, narration, dialogue
/// lines, role names, stage wishes.
Map<String, List<int>> fieldLengths(DraftStory story) {
  final out = <String, List<int>>{};
  void add(String field, String text) {
    if (text.isEmpty) return;
    (out[field] ??= []).add(text.runes.length);
  }

  add('title', story.title);
  for (final o in story.outline) {
    add('outline summary', o.summary);
  }
  for (final c in story.cast) {
    add('role name', c.name);
  }
  for (final scene in story.scenes) {
    add('stage wish', scene.stageWish);
    for (final step in scene.steps) {
      if (step.action != 'say') continue;
      add(step.who == 'narrator' ? 'narration line' : 'dialogue line',
          step.text);
    }
  }
  return out;
}

/// Lines spoken by the narrator and by roles, and words, of [story].
({int narration, int dialogue, int words}) lineCounts(DraftStory story) {
  var narration = 0, dialogue = 0, words = 0;
  for (final scene in story.scenes) {
    for (final step in scene.steps) {
      if (step.action != 'say') continue;
      step.who == 'narrator' ? narration++ : dialogue++;
      words += step.text.trim().split(RegExp(r'\s+')).length;
    }
  }
  return (narration: narration, dialogue: dialogue, words: words);
}
