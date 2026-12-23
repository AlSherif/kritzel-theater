// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'story_inputs.dart';

import '../support/test_photos.dart' show recordsDir;

// The story spike's records, read as they were written (plan script-author, review B8): the
// spike's answers (`docs/evaluations/story-generation/`, `…/story-modifiers/`) are in the
// prototype's answer shape (`withPrevious`, places `s1`/`b1`, figures `<photo>/<finding>`,
// curtains). This frozen reader and mapping keep the developer player's bundle, the effects
// inventory and the modifiers' signals reproducible. The app's writer has its own format in
// `lib/features/stories/writing/data/llm/`; new runs (`story_eval.dart`) go through it. Not
// changed any more except to follow the script model.

/// Where the story spike's records are committed.
final storyOut = recordsDir('docs/evaluations/story-generation');

/// The moods the prototype asked for.
const moods = ['calm', 'cheerful', 'exciting', 'spookyButKind'];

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
  DraftStory(this.title, this.outline, this.cast, this.scenes, this.extras,
      {this.mood});

  final String title;

  /// The mood as written; null when the answer has none (answers from before format v2).
  final String? mood;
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
  final mood = json.containsKey('mood') ? _word(r, 'mood') : null;
  return DraftStory(
    mood: mood,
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
// Mapping to the script (Decision 7; format v2 since plan script-format-change, v3 entrances
// since plan script-format-v3).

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

  /// Format needs (question 10): what the answer asked for that the format can't hold, played
  /// the nearest valid way. Keys like `more than 6 roles`, values: how often.
  final Map<String, int> needs;

  /// The answer's own mistakes beyond the script's rules (an unknown figure or place): blocking.
  final List<String> problems;
}

/// [story] as a script of format v3 for [input] (Decision 7; re-mapped in plans
/// script-format-change and script-format-v3): a role keeps one cast member and plays another
/// figure in a scene as its placement's figure; start sizes are placement scales, a role enters
/// at its size and up or down where the answer says so; transformations, stage effects and
/// figure effects are steps; a journey's travellers are the roles that start the scene; the
/// stage wish is kept. What format v3 can't hold is still played the nearest valid way and
/// recorded as a format need.
MappedStory mapStory(DraftStory story, StoryInput input) {
  final needs = <String, int>{};
  final problems = <String>[];
  void need(String what) => needs[what] = (needs[what] ?? 0) + 1;

  String roleId(String role) {
    final id = role.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
    return id.isEmpty ? 'role' : id;
  }

  // Roles: the cast's figure (the first one given).
  final castFigure = <String, String>{};
  final names = <String, String>{};
  final voiceOf = <String, String?>{};
  for (final c in story.cast) {
    final id = roleId(c.role);
    castFigure.putIfAbsent(id, () => c.figure);
    names.putIfAbsent(id, () => c.name.isEmpty ? c.role : c.name);
    voiceOf.putIfAbsent(id, () => c.voice);
  }
  // Usage counts decide which roles stay within the cap.
  final roles = <String>[];
  final usage = <String, int>{};
  void use(String role) {
    if (!roles.contains(role)) roles.add(role);
    usage[role] = (usage[role] ?? 0) + 1;
  }

  for (final scene in story.scenes) {
    for (final start in scene.start) {
      final role = roleId(start.role);
      castFigure.putIfAbsent(role, () => start.figure);
      use(role);
    }
    for (final step in scene.steps) {
      if (step.who == 'narrator' || step.who == 'stage') continue;
      final role = roleId(step.who);
      // A role neither cast nor placed stays unknown (validation reports it).
      if (!castFigure.containsKey(role)) continue;
      use(role);
    }
  }
  if (roles.length > ScriptLimits.maxCharacters) need('more than 6 roles');
  final kept = ([...roles]..sort((a, b) => usage[b]!.compareTo(usage[a]!)))
      .take(ScriptLimits.maxCharacters)
      .toSet();

  InputFigure? figureOf(String id) {
    final f = input.figure(id);
    if (f == null && id.isNotEmpty) problems.add('unknown figure "$id"');
    return f;
  }

  final cast = <CastMember>[
    for (final role in roles.where(kept.contains))
      CastMember(
        id: RoleId(role),
        name: names[role] ?? role,
        figure: FigureRef(castFigure[role]!),
        voice: switch (voiceOf[role]) {
          'deep' => const Voice(pitch: 0.8),
          'high' => const Voice(pitch: 1.25),
          _ => Voice.standard,
        },
      ),
  ];
  for (final role in roles) {
    figureOf(castFigure[role]!);
  }

  final scenes = <Scene>[];
  for (final (s, draft) in story.scenes.indexed) {
    final place = input.place(draft.place);
    if (place == null) {
      problems.add('scene ${s + 1}: unknown place "${draft.place}"');
    }
    RoleId? idOf(String who) {
      final role = roleId(who);
      if (kept.contains(role)) return RoleId(role);
      return castFigure.containsKey(role) ? null : RoleId(role);
    }

    // The figure each role plays in this scene: its start figure, else its cast figure.
    final sceneFigure = <String, String>{
      for (final start in draft.start)
        if (start.figure.isNotEmpty) roleId(start.role): start.figure,
    };
    String figureIn(String role) => sceneFigure[role] ?? castFigure[role] ?? '';

    // The base size of each role: its figure's size in its own picture.
    double baseScale(String role) => input.figure(figureIn(role))?.scale ?? 1.0;

    double clampScale(double v, String what) {
      if (v < ScriptLimits.minScale || v > ScriptLimits.maxScale) {
        need('a size outside 0.1-3 ($what)');
      }
      return v.clamp(ScriptLimits.minScale, ScriptLimits.maxScale);
    }

    final onStage = <Placement>[];
    for (final start in draft.start) {
      final id = idOf(start.role);
      if (id == null) continue; // over the cap
      final role = roleId(start.role);
      final figure = figureIn(role);
      if (figure != castFigure[role]) figureOf(figure);
      onStage.add(Placement(
        role: id,
        at: StagePoint(start.x, start.y),
        facing: start.looks == 'left' ? Facing.left : Facing.right,
        scale: clampScale(
            (start.size <= 0 ? 1.0 : start.size) * baseScale(role), 'start'),
        figure: figure == castFigure[role] ? null : FigureRef(figure),
      ));
    }

    Duration secondsOr(double seconds, Duration fallback) => seconds <= 0
        ? fallback
        : Duration(milliseconds: (seconds * 1000).round());
    // Format v3 enters and exits up and down too.
    StageDirection sideOf(String? side) => switch (side) {
          'right' => StageDirection.right,
          'top' => StageDirection.up,
          'bottom' => StageDirection.down,
          _ => StageDirection.left,
        };

    // Plates: the cast's painted figures of this place's photo are painted out too.
    final removed = <int>{
      if (place != null)
        for (final role in {...kept.where(usedIn(draft, roleId))})
          if (input.figure(figureIn(role)) case final f?
              when f.photo == place.photo.name && !f.takenOut)
            f.finding,
    };
    final plate = place == null
        ? Backdrop.paper
        : ImageBackdrop(DrawingRef(plateRef(place.photo.name, removed)));

    final wishes = <String>[
      if (draft.stageWish.trim().isNotEmpty) draft.stageWish.trim(),
    ];
    final steps = <TimelineStep>[];
    final groups = <List<TimelineStep>>[];
    for (final step in draft.steps) {
      final mapped = <TimelineStep>[];
      final who = step.who;
      final isNarrator = who == 'narrator' || who.isEmpty;
      final id = isNarrator || who == 'stage' ? null : idOf(who);
      final dropped = !isNarrator && who != 'stage' && id == null;
      switch (step.action) {
        case 'say':
          if (dropped) {
            mapped.add(SayStep(const Narrator(),
                '${names[roleId(who)] ?? who}: ${step.text}'));
          } else {
            mapped.add(SayStep(
                isNarrator || who == 'stage'
                    ? const Narrator()
                    : RoleSpeaker(id!),
                step.text));
          }
        case 'enter' when id != null:
          // Format v3: the role enters at its size (its figure's size in its picture).
          mapped.add(EnterStep(id, StagePoint(step.x, step.y),
              from: sideOf(step.side),
              scale: clampScale(baseScale(roleId(who)), 'enter'),
              duration: secondsOr(step.seconds, TimingDefaults.enter)));
        case 'exit' when id != null:
          mapped.add(ExitStep(id,
              toward: sideOf(step.side),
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
          final to = step.text.trim();
          if (input.figure(to) == null) {
            need('a transformation into an unknown figure');
            mapped.add(SpinStep(id, turns: 2));
          } else {
            mapped.add(TransformStep(id, FigureRef(to)));
          }
        case 'effect':
          final effect = step.text.toLowerCase();
          if (isNarrator || who == 'stage' || id == null) {
            // "rain stops, sun shines": the weather named ends, what the rest names starts.
            final (:ends, :rest) = stageEffectEndsOf(effect);
            mapped.addAll(ends);
            if (stageEffectOf(rest) case final kind?) {
              mapped.add(StageEffectStep(kind));
            } else if (rest.isNotEmpty) {
              need('a stage effect (${_effectKind(effect)})');
              wishes.add(step.text.trim());
            }
          } else if (figureEffectOf(effect) case final kind?) {
            mapped.add(FigureEffectStep(id, kind));
          } else if (stageEffectOf(effect) == StageEffectKind.sparkle) {
            mapped.add(StageEffectStep(StageEffectKind.sparkle, target: id));
          } else {
            need('an action effect on a figure (other)');
            mapped.add(WiggleStep(id));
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

    final transition = switch (draft.transition) {
      'fade' => const Change(colour: ChangeColour.paper),
      'cut' => const Cut(),
      'pan' => Pan(
            toward: switch (place?.way) {
          'left' => StageDirection.left,
          'up' => StageDirection.up,
          'down' => StageDirection.down,
          _ => StageDirection.right,
        }),
      _ => Change.between,
    };
    Travel? travel;
    if (draft.journey) {
      travel = Travel(tile: plate, screens: 2, travellers: [
        for (final placement in onStage) placement.role,
      ]);
    }
    scenes.add(Scene(
      id: 'scene_${s + 1}',
      transition: transition,
      backdrop: plate,
      onStage: onStage,
      travel: travel,
      timeline: steps,
      stageWish: wishes.isEmpty ? null : wishes.join(' '),
    ));
  }
  final mood = StoryMood.values.where((m) => m.name == story.mood).firstOrNull;
  if (story.mood != null && mood == null) need('an unknown mood');
  return MappedStory(
      StoryScript(cast: cast, scenes: scenes, mood: mood ?? StoryMood.cheerful),
      needs,
      problems);
}

/// The roles (by [roleId]) a draft scene places or lets act.
bool Function(String role) usedIn(
    DraftScene scene, String Function(String) roleId) {
  final used = {
    for (final start in scene.start) roleId(start.role),
    for (final step in scene.steps)
      if (step.who != 'narrator' && step.who != 'stage') roleId(step.who),
  };
  return used.contains;
}

/// The stage effect a free-text effect names (English or German); null for one format v2 has
/// no kind for (thunder, a rainbow, a shaking stage stay free text).
StageEffectKind? stageEffectOf(String effect) => switch (effect) {
      _
          when RegExp(
                  r'thunder|lightning|gewitter|blitz|donner|rainbow|regenbogen|shak|wackel|beb')
              .hasMatch(effect) =>
        null,
      _
          when RegExp(r'night|dark|nacht|dunkel|evening|abend')
              .hasMatch(effect) =>
        StageEffectKind.night,
      _
          when RegExp(r'\bday\b|morning|sunrise|tag\b|morgen|sonne|sun')
              .hasMatch(effect) =>
        StageEffectKind.day,
      _ when RegExp(r'rain|regen').hasMatch(effect) => StageEffectKind.rain,
      _ when RegExp(r'snow|schnee').hasMatch(effect) => StageEffectKind.snow,
      _ when RegExp(r'wind|storm|sturm|breeze').hasMatch(effect) =>
        StageEffectKind.wind,
      _ when RegExp(r'cloud|wolke|fog|nebel').hasMatch(effect) =>
        StageEffectKind.clouds,
      _ when RegExp(r'spotlight|light|licht|glow|leucht').hasMatch(effect) =>
        StageEffectKind.light,
      _
          when RegExp(r'sparkle|glitter|glitz|magic|zauber|funkel|star|stern')
              .hasMatch(effect) =>
        StageEffectKind.sparkle,
      _ => null,
    };

/// The end steps of a free-text stage effect that ends lasting weather ("rain stops", "der Regen
/// hört auf"), one per weather kind named in a clause that says it ends, and the [rest]: the
/// other clauses, which may start something ("rain stops, sun shines": the sun). Without such a
/// clause no ends, and the whole effect as the rest.
({List<StageEffectEnd> ends, String rest}) stageEffectEndsOf(String effect) {
  final ending = RegExp(
      r"\bstop|\bends\b|\bendet\b|\b(is|are|'s) (over|gone)\b|"
      r'\bgoes away\b|\bgo away\b|\bclears?\b|hört\s+(\w+\s+)?auf\b|aufhör|vorbei|'
      r'\b(zieht|ziehen|ist|sind)\s+(\w+\s+)?weg\b');
  final ends = <StageEffectEnd>[];
  final rest = <String>[];
  for (final clause in effect
      .toLowerCase()
      .split(RegExp(r'[,;.]|\band\b|\bund\b|\bthen\b|\bdann\b'))) {
    if (!ending.hasMatch(clause)) {
      if (clause.trim().isNotEmpty) rest.add(clause.trim());
      continue;
    }
    for (final (kind, words) in [
      (StageEffectKind.rain, r'\brain(?!bow)|\bregen(?!bogen)|\bregn'),
      (StageEffectKind.snow, r'\bsnow|schnee'),
      (StageEffectKind.wind, r'\bwind(?!ow)|\bstorm|\bsturm|\bbreeze'),
      (StageEffectKind.clouds, r'\bcloud|wolke|\bfog\b|nebel'),
    ]) {
      if (RegExp(words).hasMatch(clause) && !ends.any((e) => e.kind == kind)) {
        ends.add(StageEffectEnd(kind));
      }
    }
  }
  return ends.isEmpty
      ? (ends: const [], rest: effect)
      : (ends: ends, rest: rest.join(', '));
}

/// The figure effect a free-text effect on a role names (English or German); null for others.
FigureEffectKind? figureEffectOf(String effect) => switch (effect) {
      _
          when RegExp(r'\brest\b|ruhe|steht wieder|stands up|gets up')
              .hasMatch(effect) =>
        FigureEffectKind.rest,
      _ when RegExp(r'bow|verbeug').hasMatch(effect) => FigureEffectKind.bow,
      _ when RegExp(r'fall|fäll|umkipp|tumble|stolper').hasMatch(effect) =>
        FigureEffectKind.fallOver,
      _ when RegExp(r'stretch|streck|reck').hasMatch(effect) =>
        FigureEffectKind.stretch,
      _ when RegExp(r'squash|squish|duck|zusammen|quetsch').hasMatch(effect) =>
        FigureEffectKind.squash,
      _ when RegExp(r'tilt|lean|neig|kipp').hasMatch(effect) =>
        FigureEffectKind.tilt,
      _ when RegExp(r'shake|shiver|trembl|zitter|schüttel').hasMatch(effect) =>
        FigureEffectKind.shake,
      _ when RegExp(r'wobble|wackel|wobbel').hasMatch(effect) =>
        FigureEffectKind.wobble,
      _ when RegExp(r'hop|jump|spring|hüpf').hasMatch(effect) =>
        FigureEffectKind.hop,
      _ when RegExp(r'shrink|small|klein|schrumpf').hasMatch(effect) =>
        FigureEffectKind.shrink,
      _ when RegExp(r'grow|big|groß|wächst|wachs').hasMatch(effect) =>
        FigureEffectKind.grow,
      _ => null,
    };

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
