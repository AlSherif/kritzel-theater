// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../../script/script.dart';
import '../../domain/script_author.dart';
import '../../domain/story_request.dart';
import 'story_llm_answer.dart';
import 'story_llm_format.dart';

// Mapping an answer of the writer's LLM format to a script of format v3 (Decision 2), and a
// script back to the format for a change round. A role keeps one cast member and plays another
// figure in a scene as its placement's figure; start sizes are placement scales over the
// figure's usual size (its placement in the stage set, else its size class); a role enters at
// its size and up or down where the answer says so; together groups, effects, end steps and
// transformations are steps; a journey's travellers are the roles that start the scene; the
// stage wish is kept. What the format can't hold is played the nearest valid way and counted
// as a format need; what the answer gets wrong (an unknown place or figure) is a problem for
// the repair round.

/// What the mapping made of an answer.
final class MappedAnswer {
  MappedAnswer({
    required this.title,
    required this.cast,
    required this.scenes,
    required this.mood,
    required this.style,
    required this.outline,
    required this.needs,
    required this.problems,
  });

  final String title;

  /// The answer's cast as members (a role over the cast limit left out, Decision 2).
  final List<CastMember> cast;

  /// The answer's scenes, mapped, with their drafts (in answer order).
  final List<(DraftScene, Scene)> scenes;
  final StoryMood mood;
  final StoryStyle style;
  final List<OutlineEntry> outline;

  /// Format needs: what the answer asked for that the format can't hold, played the nearest
  /// valid way; how often.
  final Map<String, int> needs;

  /// The answer's own mistakes beyond the script's rules: blocking, for the repair round.
  final List<String> problems;
}

/// A role id as the script keeps it: lower case letters, digits and `_`.
String roleIdOf(String role) {
  final id = role.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
  return id.isEmpty ? 'role' : id;
}

/// The script of a first answer [story] for [request] (scene ids `scene_1` …).
({StoryScript script, MappedAnswer mapped}) mapWrittenStory(
    DraftStory story, StoryRequest request) {
  final mapped = mapAnswer(story, request);
  return (
    script: StoryScript(
      cast: mapped.cast,
      scenes: [for (final (_, scene) in mapped.scenes) scene],
      mood: mapped.mood,
      style: mapped.style,
    ),
    mapped: mapped,
  );
}

/// The script of a change round's answer [story] on [current] (Decision 7): the answer's
/// outline orders the scenes; a scene with a known id replaces it, a new one is placed by its
/// number in the outline; every scene the answer doesn't hold stays as it is.
({StoryScript script, MappedAnswer mapped}) mapChangedStory(
    DraftStory story, StoryRequest request, StoryScript current) {
  final mapped = mapAnswer(story, request, current: current);
  final existing = {for (final s in current.scenes) s.id};
  final changed = <String, Scene>{};
  // New scenes in the answer's order; two with the same number both stay.
  final written = <(int, Scene)>[];
  for (final (draft, scene) in mapped.scenes) {
    if (existing.contains(draft.id)) {
      changed[draft.id] = scene;
    } else {
      written.add((draft.number, scene));
    }
  }
  Scene? takeWritten(int number) {
    final i = written.indexWhere((w) => w.$1 == number);
    return i < 0 ? null : written.removeAt(i).$2;
  }

  final order = <SceneEntry>[];
  if (story.outline.isEmpty) {
    order.addAll([for (final id in existing) SceneEntry.existing(id)]);
  } else {
    for (final o in story.outline) {
      if (existing.contains(o.id)) {
        order.add(SceneEntry.existing(o.id));
      } else if (takeWritten(o.scene) case final scene?) {
        order.add(SceneEntry.written(scene));
      } else {
        mapped.problems.add('the outline names a new scene ${o.scene} that '
            '"scenes" doesn\'t hold');
      }
    }
  }
  // New scenes the outline doesn't place come last (never dropped).
  for (final (_, scene) in written) {
    order.add(SceneEntry.written(scene));
    mapped.needs['a new scene outside the outline'] =
        (mapped.needs['a new scene outside the outline'] ?? 0) + 1;
  }
  return (
    script: mergeChangedScenes(current,
        order: order,
        changed: changed,
        cast: mapped.cast,
        mood: mapped.mood,
        style: mapped.style),
    mapped: mapped,
  );
}

/// [story] mapped for [request]; with [current], as a change round on it (its roles known,
/// its scene ids kept, new ones numbered after them; no cast limit: the merged script's
/// validation checks it).
MappedAnswer mapAnswer(DraftStory story, StoryRequest request,
    {StoryScript? current}) {
  final needs = <String, int>{};
  final problems = <String>[];
  void need(String what) => needs[what] = (needs[what] ?? 0) + 1;

  FigureRef figureOfAlias(String alias) {
    final figure = request.figure(alias.trim());
    if (figure != null) return figure.ref;
    problems.add('unknown figure "$alias"');
    return FigureRef(alias);
  }

  // Roles: the cast's figure (the first one given); a change round knows the current roles.
  final castFigure = <String, FigureRef>{
    for (final c in current?.cast ?? const <CastMember>[]) c.id.value: c.figure,
  };
  final currentRoles = {...castFigure.keys};
  final names = <String, String>{
    for (final c in current?.cast ?? const <CastMember>[]) c.id.value: c.name,
  };
  final voices = <String, Voice>{
    for (final c in current?.cast ?? const <CastMember>[]) c.id.value: c.voice,
  };
  final answered = <String>[];
  for (final c in story.cast) {
    final id = roleIdOf(c.role);
    if (answered.contains(id)) continue;
    answered.add(id);
    castFigure[id] = figureOfAlias(c.figure);
    names[id] = c.name.isEmpty ? c.role : c.name;
    // A change round keeps a role's voice unless the answer names another voice word.
    final known = voices[id];
    if (known == null || voiceWordOf(known) != c.voice) {
      voices[id] = switch (c.voice) {
        'deep' => const Voice(pitch: 0.8),
        'high' => const Voice(pitch: 1.25),
        _ => Voice.standard,
      };
    }
  }

  // Usage counts decide which roles stay within the cap (a first answer only).
  final roles = <String>[...answered];
  final usage = <String, int>{};
  void use(String role) {
    if (!roles.contains(role)) roles.add(role);
    usage[role] = (usage[role] ?? 0) + 1;
  }

  void useSteps(Iterable<DraftStep> steps) {
    for (final step in steps) {
      useSteps(step.parts);
      if (step.who == 'narrator' || step.who == 'stage' || step.who.isEmpty) {
        continue;
      }
      final role = roleIdOf(step.who);
      if (castFigure.containsKey(role)) use(role);
    }
  }

  for (final scene in story.scenes) {
    for (final start in scene.start) {
      final role = roleIdOf(start.role);
      if (!castFigure.containsKey(role) && start.figure.isNotEmpty) {
        castFigure[role] = figureOfAlias(start.figure);
      }
      use(role);
    }
    useSteps(scene.steps);
  }
  final Set<String> kept;
  if (current == null) {
    if (roles.length > ScriptLimits.maxCharacters) need('more than 6 roles');
    kept = ([...roles]
          ..sort((a, b) => (usage[b] ?? 0).compareTo(usage[a] ?? 0)))
        .take(ScriptLimits.maxCharacters)
        .toSet();
  } else {
    kept = {...roles, ...currentRoles};
  }

  final cast = <CastMember>[
    for (final role in roles)
      if (kept.contains(role) && castFigure.containsKey(role))
        CastMember(
          id: RoleId(role),
          name: names[role] ?? role,
          figure: castFigure[role]!,
          voice: voices[role] ?? Voice.standard,
        ),
  ];

  // Scene ids: a first answer numbers them; a change round keeps the known ones.
  final existing = {for (final s in current?.scenes ?? const <Scene>[]) s.id};
  final used = {...existing};
  var next = existing.length;
  String freshId() {
    String id;
    do {
      next++;
      id = 'scene_$next';
    } while (used.contains(id));
    used.add(id);
    return id;
  }

  final scenes = <(DraftScene, Scene)>[];
  for (final (s, draft) in story.scenes.indexed) {
    final id = current == null
        ? 'scene_${s + 1}'
        : existing.contains(draft.id)
            ? draft.id
            : freshId();
    scenes.add((
      draft,
      _mapScene(draft, id, request,
          castFigure: castFigure,
          names: names,
          kept: kept,
          need: need,
          problems: problems,
          figureOfAlias: figureOfAlias)
    ));
  }

  // The outline by scene id: a first answer's entries in order, a change round's by id or by
  // the new scene's number.
  final newScenes = [
    for (final (d, s) in scenes)
      if (!existing.contains(d.id)) (d.number, s.id)
  ];
  String? idOfNumber(int number) {
    final i = newScenes.indexWhere((n) => n.$1 == number);
    return i < 0 ? null : newScenes.removeAt(i).$2;
  }

  final outline = <OutlineEntry>[
    for (final (i, o) in story.outline.indexed)
      OutlineEntry(
        current == null
            ? (i < scenes.length ? scenes[i].$2.id : 'scene_${i + 1}')
            : existing.contains(o.id)
                ? o.id
                : idOfNumber(o.scene) ?? 'scene_${o.scene}',
        o.summary,
      ),
  ];

  final answeredMood =
      StoryMood.values.where((m) => m.name == story.mood).firstOrNull;
  if (story.mood != null && answeredMood == null) need('an unknown mood');
  final look = StoryStyle.values.where((s) => s.name == story.look).firstOrNull;
  if (look == null) need('no look (paper played)');

  return MappedAnswer(
    title: story.title,
    cast: cast,
    scenes: scenes,
    mood: request.mood ?? answeredMood ?? current?.mood ?? StoryMood.cheerful,
    style: look ?? StoryStyle.paper,
    outline: outline,
    needs: needs,
    problems: problems,
  );
}

Scene _mapScene(
  DraftScene draft,
  String id,
  StoryRequest request, {
  required Map<String, FigureRef> castFigure,
  required Map<String, String> names,
  required Set<String> kept,
  required void Function(String) need,
  required List<String> problems,
  required FigureRef Function(String) figureOfAlias,
}) {
  final placeId = draft.place.trim();
  final place = request.place(placeId);
  if (place == null && placeId != paperPlace) {
    problems.add('scene ${draft.number}: unknown place "${draft.place}"');
  }
  final backdrop = place == null ? Backdrop.paper : ScreenBackdrop(place.ref);

  RoleId? idOf(String who) {
    final role = roleIdOf(who);
    if (kept.contains(role)) return RoleId(role);
    // A role over the cap is played by the narrator; an unknown one stays for validation.
    return castFigure.containsKey(role) ? null : RoleId(role);
  }

  // The figure each role plays in this scene: its start figure, else its cast figure.
  final sceneFigure = <String, FigureRef>{
    for (final start in draft.start)
      if (start.figure.trim().isNotEmpty)
        roleIdOf(start.role): figureOfAlias(start.figure),
  };
  FigureRef? figureIn(String role) => sceneFigure[role] ?? castFigure[role];
  double baseOf(String role) => switch (figureIn(role)) {
        final f? => usualScale(f, request, place),
        null => 1.0,
      };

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
    final role = roleIdOf(start.role);
    final figure = figureIn(role);
    onStage.add(Placement(
      role: id,
      at: StagePoint(start.x, start.y),
      facing: start.looks == 'left' ? Facing.left : Facing.right,
      scale: clampScale(
          (start.size <= 0 ? 1.0 : start.size) * baseOf(role), 'start'),
      figure: figure == castFigure[role] ? null : figure,
    ));
  }

  Duration secondsOr(double seconds, Duration fallback) => seconds <= 0
      ? fallback
      : Duration(milliseconds: (seconds * 1000).round());
  StageDirection sideOf(String? side) => switch (side) {
        'right' => StageDirection.right,
        'top' => StageDirection.up,
        'bottom' => StageDirection.down,
        _ => StageDirection.left,
      };

  final wishes = <String>[
    if (draft.stageWish.trim().isNotEmpty) draft.stageWish.trim(),
  ];

  List<TimelineStep> mapStep(DraftStep step) {
    final who = step.who.trim();
    final isNarrator = who == 'narrator' || who.isEmpty;
    final isStage = who == 'stage';
    final id = isNarrator || isStage ? null : idOf(who);
    final dropped = !isNarrator && !isStage && id == null;
    switch (step.action) {
      case 'say':
        if (dropped) {
          return [
            SayStep(const Narrator(),
                '${names[roleIdOf(who)] ?? who}: ${step.text}'),
          ];
        }
        return [
          SayStep(id == null ? const Narrator() : RoleSpeaker(id), step.text),
        ];
      case 'enter' when id != null:
        final role = roleIdOf(who);
        return [
          EnterStep(id, StagePoint(step.x, step.y),
              from: sideOf(step.side),
              scale: clampScale(
                  (step.amount <= 0 ? 1.0 : step.amount) * baseOf(role),
                  'enter'),
              duration: secondsOr(step.seconds, TimingDefaults.enter)),
        ];
      case 'exit' when id != null:
        return [
          ExitStep(id,
              toward: sideOf(step.side),
              duration: secondsOr(step.seconds, TimingDefaults.exit)),
        ];
      case 'move' when id != null:
        return [
          MoveStep(id, StagePoint(step.x, step.y),
              duration: secondsOr(step.seconds, TimingDefaults.move)),
        ];
      case 'wait':
        return [
          WaitStep(secondsOr(step.seconds, const Duration(seconds: 1))),
        ];
      case 'bounce' when id != null:
        return [
          BounceStep(id, times: step.amount <= 0 ? 2 : step.amount.round()),
        ];
      case 'wiggle' when id != null:
        return [WiggleStep(id)];
      case 'spin' when id != null:
        return [
          SpinStep(id, turns: step.amount <= 0 ? 1 : step.amount.round())
        ];
      case 'turn' when id != null:
        return [FlipStep(id)];
      case 'grow' when id != null:
        return [
          ScaleStep(
              id,
              clampScale(
                  (step.amount <= 0 ? 1.5 : step.amount) *
                      baseOf(roleIdOf(who)),
                  'grow')),
        ];
      case 'transform' when id != null:
        final to = step.text.trim();
        final figure = request.figure(to);
        if (figure == null) {
          need('a transformation into an unknown figure');
          return [SpinStep(id, turns: 2)];
        }
        return [TransformStep(id, figure.ref)];
      case 'end':
        final kinds = lastingEffectsIn(step.text);
        return kinds.isEmpty
            ? [const StageEffectEnd()]
            : [for (final kind in kinds) StageEffectEnd(kind)];
      case 'effect':
        final effect = step.text.trim().toLowerCase();
        if (isNarrator || isStage || id == null) {
          if (stageEffectWords.contains(effect)) {
            return [StageEffectStep(stageEffectOf(effect)!)];
          }
          // "rain stops, sun shines": the weather named ends, what the rest names starts.
          final (:ends, :rest) = stageEffectEndsOf(effect);
          final kind = stageEffectOf(rest);
          if (kind == null && rest.trim().isNotEmpty) {
            need('a stage effect the stage has no kind for');
            wishes.add(step.text.trim());
          }
          return [...ends, if (kind != null) StageEffectStep(kind)];
        }
        if (figureEffectOf(effect) case final kind?) {
          return [FigureEffectStep(id, kind)];
        }
        if (stageEffectOf(effect) == StageEffectKind.sparkle) {
          return [StageEffectStep(StageEffectKind.sparkle, target: id)];
        }
        need('an effect on a figure the stage has no kind for');
        wishes.add(step.text.trim());
        return [WiggleStep(id)];
      case 'together':
        final parts = [for (final p in step.parts) ...mapStep(p)];
        if (parts.length > 1) return [TogetherStep(parts)];
        return parts;
      default:
        // A role over the cap, or an action this format doesn't know: nothing on stage.
        if (!dropped) need('an unknown action "${step.action}"');
        return const [];
    }
  }

  final steps = [for (final step in draft.steps) ...mapStep(step)];

  final transition = switch (draft.transition) {
    'cut' => const Cut(),
    'pan' => Pan(toward: place?.wayIn ?? StageDirection.right),
    'fade' || null => writtenFade,
    'curtain' => writtenCurtain,
    _ => () {
        need('a transition "${draft.transition}" (a fade played)');
        return writtenFade;
      }(),
  };
  final travel = draft.journey
      ? Travel(
          tile: backdrop,
          screens: place?.travelScreens ?? 2,
          toward: place?.wayIn ?? StageDirection.right,
          travellers: [for (final p in onStage) p.role],
        )
      : null;
  return Scene(
    id: id,
    transition: transition,
    backdrop: backdrop,
    onStage: onStage,
    travel: travel,
    timeline: steps,
    stageWish: wishes.isEmpty ? null : wishes.join(' '),
  );
}

/// The usual size of [figure] in a scene on [place]: its placement there, else its first
/// placement in the request's stage sets, else its size class's start size, else 1.
/// The format's word for [voice]: `deep`, `normal` or `high`, by its pitch.
String voiceWordOf(Voice voice) => voice.pitch < 1
    ? 'deep'
    : voice.pitch > 1
        ? 'high'
        : 'normal';

double usualScale(FigureRef figure, StoryRequest request, StoryPlace? place) {
  final here = place?.screen.figures.where((p) => p.figure == figure);
  if (here != null && here.isNotEmpty) return here.first.scale;
  for (final p in request.places) {
    for (final placed in p.screen.figures) {
      if (placed.figure == figure) return placed.scale;
    }
  }
  final facts =
      request.figures.where((f) => f.ref == figure).firstOrNull?.facts;
  return facts?.startScale ?? 1.0;
}

// ---------------------------------------------------------------------------------------------
// A script back in the format (a change round sends the current story).

/// [script] in the answer's shape, compact (fields at their placeholder left out), for a
/// change round: scene ids, places and figures by the request's ids. A figure or screen the
/// request doesn't hold keeps its library id (the mapping then reports it if the answer uses
/// it).
Map<String, Object?> scriptAsAnswer(StoryScript script, StoryRequest request,
    {String? title}) {
  final castFigure = {for (final c in script.cast) c.id: c.figure};
  String aliasOf(FigureRef ref) => request.aliasOf(ref) ?? ref.id;
  String num(double v) => v.toStringAsFixed(2);
  Object n(double v) => double.parse(num(v));

  // Sizes go out over the usual size of the figure the role plays in the scene (its
  // placement's figure, else its cast figure), as the mapping reads them back.
  Map<String, Object?> stepOf(
      TimelineStep step, StoryPlace? place, Map<RoleId, FigureRef> figureIn) {
    String side(StageDirection d) => switch (d) {
          StageDirection.up => 'top',
          StageDirection.down => 'bottom',
          _ => d.name,
        };
    double seconds(Duration d) => d.inMilliseconds / 1000;
    double base(RoleId role) => switch (figureIn[role] ?? castFigure[role]) {
          final f? => usualScale(f, request, place),
          null => 1.0,
        };
    return switch (step) {
      SayStep(:final speaker, :final text) => {
          'action': 'say',
          'who': switch (speaker) {
            RoleSpeaker(:final role) => role.value,
            Narrator() => 'narrator',
          },
          'text': text,
        },
      EnterStep(:final role, :final to, :final from, :final scale) => {
          'action': 'enter',
          'who': role.value,
          'x': n(to.x),
          'y': n(to.y),
          'side': side(from),
          'amount': n(scale / base(role)),
        },
      ExitStep(:final role, :final toward) => {
          'action': 'exit',
          'who': role.value,
          'side': side(toward),
        },
      MoveStep(:final role, :final to, :final duration) => {
          'action': 'move',
          'who': role.value,
          'x': n(to.x),
          'y': n(to.y),
          'seconds': seconds(duration),
        },
      WaitStep(:final duration) => {
          'action': 'wait',
          'seconds': seconds(duration),
        },
      BounceStep(:final role, :final times) => {
          'action': 'bounce',
          'who': role.value,
          'amount': times,
        },
      WiggleStep(:final role) => {'action': 'wiggle', 'who': role.value},
      SpinStep(:final role, :final turns) => {
          'action': 'spin',
          'who': role.value,
          'amount': turns,
        },
      FlipStep(:final role) => {'action': 'turn', 'who': role.value},
      ScaleStep(:final role, :final factor) => {
          'action': 'grow',
          'who': role.value,
          'amount': n(factor / base(role)),
        },
      TransformStep(:final role, :final to) => {
          'action': 'transform',
          'who': role.value,
          'text': aliasOf(to),
        },
      FigureEffectStep(:final role, :final kind) => {
          'action': 'effect',
          'who': role.value,
          'text': figureEffectWord(kind),
        },
      StageEffectStep(:final kind, :final target) => {
          'action': 'effect',
          'who': target?.value ?? 'stage',
          'text': kind.name,
        },
      StageEffectEnd(:final kind) => {
          'action': 'end',
          'who': 'stage',
          'text': kind?.name ?? 'all',
        },
      OpaqueStep() ||
      LookStep() ||
      GlowStep() ||
      FocusStep() ||
      LightStep() ||
      ParticlesStep() ||
      WashStep() ||
      LightingEnd() =>
        throw ArgumentError.value(step, 'step', 'not sent'),
      TogetherStep(:final steps) => {
          'action': togetherAction,
          'parts': [
            for (final s in steps)
              if (sentToWriter(s)) stepOf(s, place, figureIn),
          ],
        },
    };
  }

  return {
    if (title != null) 'title': title,
    'mood': script.mood.name,
    'look': script.style.name,
    'cast': [
      for (final c in script.cast)
        {
          'role': c.id.value,
          'name': c.name,
          'figure': aliasOf(c.figure),
          'voice': voiceWordOf(c.voice),
        },
    ],
    'scenes': [
      for (final (i, scene) in script.scenes.indexed)
        () {
          final place = switch (scene.backdrop) {
            ScreenBackdrop(:final screen) => request.placeOf(screen),
            _ => null,
          };
          FigureRef? figureOf(Placement p) => p.figure ?? castFigure[p.role];
          final figureIn = {
            for (final p in scene.onStage)
              if (p.figure case final f?) p.role: f,
          };
          return {
            'scene': i + 1,
            'id': scene.id,
            'place': place?.alias ??
                switch (scene.backdrop) {
                  ScreenBackdrop(:final screen) => screen.id,
                  _ => paperPlace,
                },
            'transition': switch (scene.transition) {
              Cut() => 'cut',
              Pan() => 'pan',
              _ => 'fade',
            },
            if (scene.travel != null) 'journey': true,
            'start': [
              for (final p in scene.onStage)
                {
                  'role': p.role.value,
                  'figure': switch (figureOf(p)) {
                    final f? => aliasOf(f),
                    null => '',
                  },
                  'x': n(p.at.x),
                  'y': n(p.at.y),
                  'size': n(p.scale /
                      switch (figureOf(p)) {
                        final f? => usualScale(f, request, place),
                        null => 1.0,
                      }),
                  'looks': p.facing == Facing.left ? 'left' : 'right',
                },
            ],
            'steps': [
              // A step this app can't show isn't sent (ADR-0026), nor a lighting step
              // (format v5; the writer stages them from plan writer-looks on); an unchanged
              // scene keeps them (mergeChangedScenes).
              for (final s in [...?scene.travel?.during, ...scene.timeline])
                if (sentToWriter(s)) stepOf(s, place, figureIn),
            ],
            if (scene.stageWish case final wish?) 'stageWish': wish,
          };
        }(),
    ],
  };
}

/// Whether a change round sends [step] to the writer: not a step this app can't show
/// ([OpaqueStep], ADR-0026), nor a lighting step of format v5 (the writer doesn't stage them
/// before plan writer-looks).
bool sentToWriter(TimelineStep step) => switch (step) {
      OpaqueStep() ||
      LookStep() ||
      GlowStep() ||
      FocusStep() ||
      LightStep() ||
      ParticlesStep() ||
      WashStep() ||
      LightingEnd() =>
        false,
      _ => true,
    };
