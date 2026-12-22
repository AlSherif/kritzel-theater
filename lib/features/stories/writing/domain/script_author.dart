// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart';
import 'own_lines.dart';
import 'story_request.dart';

/// Writes a story script from a [StoryRequest] and changes it in a round (plan script-author,
/// Decision 1; flow c with a change round, decided 2026-12-18). Implemented in `writing/data`
/// over `ai_access`'s gateway (ADR-0005: the port in the consumer). Every method throws an
/// [AuthorProblem]; nothing is sent without the family's tap (the caller asks `ensureAiSend`
/// with [estimateCostUsd] first).
abstract interface class ScriptAuthor {
  /// Writes the whole story: one answer, one retry when the answer is cut off or unreadable, and
  /// one repair round when it breaks the stage's rules or loses an own line.
  Future<AuthoredStory> write(StoryRequest request);

  /// Changes [current] (titled [title]) as the family asks in [changes]: the answer holds the
  /// changed and new scenes and the new outline; every scene it doesn't change stays exactly as
  /// it is (Decision 7). Retry and repair as [write]. The merged story is checked against
  /// [request]'s own lines: a change the family asks for in one of their own lines changes the
  /// brief's own lines first (the prompt screen's job), so the request holds the new wording.
  Future<AuthoredStory> change(
      StoryRequest request, StoryScript current, List<ChangeRequest> changes,
      {String? title});

  /// What one tap on [write] (or, with [changing], on [change]) may cost at most in USD: every
  /// send it can cause, the first, the retry and the repair (review B7); null when the price is
  /// unknown (offline, not connected, no consent yet).
  Future<double?> estimateCostUsd(StoryRequest request,
      {StoryScript? changing, List<ChangeRequest> changes = const []});

  /// What one [write] in [language] may cost at most in USD for the largest request the writer
  /// takes ([maxStoryInputCharacters] of input; the first send, the retry and the repair): the
  /// bound the one-tap story asks the cost gate with before its figures and stage set exist
  /// (plan one-tap-story, Decision 5). Null when the price is unknown.
  Future<double?> maxCostUsd(String language);
}

/// One change the family asks for: for [scene] (a `Scene.id`), or the whole story (null).
final class ChangeRequest {
  const ChangeRequest(this.scene, this.text);

  final String? scene;
  final String text;
}

/// One outline entry of a written story: the scene's id and a short summary.
final class OutlineEntry {
  const OutlineEntry(this.scene, this.summary);

  final String scene;
  final String summary;
}

/// What the writer wrote: a valid [script] (format v3) with its [title], [language] and
/// [outline], the painted figures it casts ([takenFromBackground], Decision 8), the answer as
/// the model wrote it ([answer]: never cut or dropped, also what the script can't hold, e.g. a
/// mood other than the tone's or an unknown look), the format's gaps the mapping played the
/// nearest valid way ([needs]), who answered and what the sends cost.
final class AuthoredStory {
  AuthoredStory({
    required this.script,
    required this.title,
    required this.language,
    List<OutlineEntry> outline = const [],
    List<BackgroundFigure> takenFromBackground = const [],
    required this.answer,
    Map<String, int> needs = const {},
    this.model,
    this.costUsd,
    this.sends = 1,
  })  : outline = List.unmodifiable(outline),
        takenFromBackground = List.unmodifiable(takenFromBackground),
        needs = Map.unmodifiable(needs);

  final StoryScript script;
  final String title;
  final String language;
  final List<OutlineEntry> outline;
  final List<BackgroundFigure> takenFromBackground;
  final Map<String, Object?> answer;
  final Map<String, int> needs;
  final String? model;

  /// What the sends cost as the provider reported it; null when it didn't say.
  final double? costUsd;

  /// How many requests were sent (1 to 3).
  final int sends;
}

/// Why writing failed.
sealed class AuthorProblem implements Exception {
  const AuthorProblem({this.answer, this.costUsd, this.sends = 0});

  /// The last answer that came back before the problem (already paid for, kept so a caller
  /// can show or keep it; never cut or dropped), or null when none came back.
  final Map<String, Object?>? answer;

  /// What the sends so far cost, as far as known.
  final double? costUsd;

  /// How many requests were sent (0 when nothing went out).
  final int sends;
}

/// The AI request failed ([problem], one to one with `ai_access`'s `AiProblem`).
final class AuthorAiFailed extends AuthorProblem {
  const AuthorAiFailed(this.problem,
      {this.dailyLimitResetsAt, super.answer, super.costUsd, super.sends});

  final AuthorAiProblem problem;

  /// When a free model's daily limit resets (UTC), for [AuthorAiProblem.rateLimited].
  final DateTime? dailyLimitResetsAt;

  @override
  String toString() => 'AuthorAiFailed(${problem.name})';
}

/// The answer still breaks the stage's rules after the repair round: the script's [issues] and
/// the mapping's own [problems] (an unknown place or figure, a new scene the outline names but
/// the answer doesn't write).
final class AuthorInvalid extends AuthorProblem {
  AuthorInvalid(List<ScriptIssue> issues, List<String> problems,
      {super.answer, super.costUsd, super.sends})
      : issues = List.unmodifiable(issues),
        problems = List.unmodifiable(problems);

  final List<ScriptIssue> issues;
  final List<String> problems;

  @override
  String toString() => 'AuthorInvalid(${issues.length} issues, $problems)';
}

/// The family's own [lost] lines are not in the story word for word after the repair round;
/// [story] is the valid story without them (the caller may offer to keep it).
final class AuthorOwnLinesLost extends AuthorProblem {
  AuthorOwnLinesLost(List<OwnLine> lost, {this.story})
      : lost = List.unmodifiable(lost),
        super(
            answer: story?.answer,
            costUsd: story?.costUsd,
            sends: story?.sends ?? 0);

  final List<OwnLine> lost;
  final AuthoredStory? story;

  @override
  String toString() => 'AuthorOwnLinesLost($lost)';
}

/// What went wrong with the AI request: `ai_access`'s problems, one to one (the domain imports
/// no other module; the presentation maps them to `AiProblem` for the message).
enum AuthorAiProblem {
  notConnected,
  noConsent,
  invalidKey,
  noCredit,
  rateLimited,
  offline,
  providerUnavailable,
  modelUnsupported,
  invalidOutput,
}

/// One entry of a changed story's order: an existing scene by [id] (kept, or replaced by the
/// answer's scene with that id) or a [written] new scene.
final class SceneEntry {
  const SceneEntry.existing(String this.id) : written = null;
  const SceneEntry.written(Scene this.written) : id = null;

  final String? id;
  final Scene? written;
}

/// [current] after a change round (Decision 7): the scenes in [order]; an existing scene that
/// [changed] holds is replaced, every other one kept as it is (the same object); a written one
/// is inserted; a scene the order doesn't name is dropped. The cast: [cast]'s members replace
/// those with their id, the others stay; then the members no scene uses are dropped. [mood] and
/// [style] are the answer's. A name in [order] that [current] doesn't have is left out (the
/// mapping reports it before).
StoryScript mergeChangedScenes(
  StoryScript current, {
  required List<SceneEntry> order,
  required Map<String, Scene> changed,
  required List<CastMember> cast,
  required StoryMood mood,
  required StoryStyle style,
}) {
  final byId = {for (final s in current.scenes) s.id: s};
  final scenes = <Scene>[
    for (final entry in order)
      if (entry.written case final written?)
        written
      else if (changed[entry.id] case final replaced?)
        switch (byId[entry.id]) {
          final old? => keptThroughChange(old, replaced),
          null => replaced,
        }
      else if (byId[entry.id] case final kept?)
        kept,
  ];
  final members = <RoleId, CastMember>{
    for (final c in current.cast) c.id: c,
    for (final c in cast) c.id: c,
  };
  final used = {for (final scene in scenes) ...rolesOf(scene)};
  return current.copyWith(
    cast: [
      for (final c in members.values)
        if (used.contains(c.id)) c
    ],
    scenes: scenes,
    mood: mood,
    style: style,
  );
}

/// Whether a change round sends [step] to the writer: not a step this app can't show
/// ([OpaqueStep], ADR-0026), nor what the writer can't stage before plan writer-looks (format
/// v5): the lighting steps, thunder and the rainbow (and their ends); a together only if one of
/// its parts is sent.
bool sentToWriter(TimelineStep step) => switch (step) {
      OpaqueStep() ||
      LookStep() ||
      GlowStep() ||
      FocusStep() ||
      LightStep() ||
      ParticlesStep() ||
      WashStep() ||
      LightingEnd() ||
      StageEffectStep(
        kind: StageEffectKind.thunder || StageEffectKind.rainbow
      ) ||
      StageEffectEnd(
        kind: StageEffectKind.thunder || StageEffectKind.rainbow
      ) =>
        false,
      TogetherStep(:final steps) => steps.any(sentToWriter),
      _ => true,
    };

/// What a change round sends of [step]: the step, a together without the parts it doesn't send
/// (its one part alone when only one is left, so the answer never holds a together of one), or
/// null.
TimelineStep? sentPart(TimelineStep step) => switch (step) {
      _ when !sentToWriter(step) => null,
      TogetherStep(:final steps) => switch ([
          for (final s in steps)
            if (sentToWriter(s)) s,
        ]) {
          [final one] => one,
          final parts when parts.length == steps.length => step,
          final parts => TogetherStep(parts),
        },
      _ => step,
    };

/// [replaced], the writer's answer for the changed scene [old], with what the writer can't
/// stage yet (format v5, until plan writer-looks) taken over from [old]: its look, its scene
/// change (the answer only says "fade"), the steps it wasn't sent ([sentToWriter]), put back
/// where they stood among the sent steps, and its stage effects' variants (by kind, in order).
/// [replaced] itself when nothing is taken over.
Scene keptThroughChange(Scene old, Scene replaced) {
  final look = replaced.look == SceneLook.plain ? old.look : replaced.look;
  final transition = switch ((old.transition, replaced.transition)) {
    (final Change kept, Change()) => kept,
    (_, final answer) => answer,
  };
  final oldDuring = old.travel?.during ?? const <TimelineStep>[];
  final travel = replaced.travel;
  // Without a travel in the answer, the old travel's held steps start the timeline.
  final heldDuring = _held(oldDuring);
  final during = travel == null ? null : _putBack(travel.during, heldDuring);
  var timeline = _putBack(replaced.timeline, _held(old.timeline));
  if (travel == null && heldDuring.isNotEmpty) {
    timeline = [
      for (final at in heldDuring.keys) ...heldDuring[at]!,
      ...timeline
    ];
  }
  final variants = _variants([...oldDuring, ...old.timeline]);
  final seen = <StageEffectKind, int>{};
  List<TimelineStep> withVariants(List<TimelineStep> steps) =>
      variants.isEmpty ? steps : _withVariants(steps, variants, seen);
  final newDuring = during == null ? null : withVariants(during);
  final newTimeline = withVariants(timeline);
  if (identical(look, replaced.look) &&
      identical(transition, replaced.transition) &&
      identical(newDuring, travel?.during) &&
      identical(newTimeline, replaced.timeline)) {
    return replaced;
  }
  return replaced.copyWith(
    look: look,
    transition: transition,
    travel: () => switch (travel) {
      final travel? when !identical(newDuring, travel.during) => Travel(
          tile: travel.tile,
          screens: travel.screens,
          toward: travel.toward,
          duration: travel.duration,
          during: newDuring!,
          travellers: travel.travellers,
          extras: travel.extras,
        ),
      final travel => travel,
    },
    timeline: newTimeline,
  );
}

/// The steps of [old] a change round didn't send ([sentToWriter]; a together's parts it didn't
/// send), keyed by how many sent steps stood before them.
Map<int, List<TimelineStep>> _held(List<TimelineStep> old) {
  final held = <int, List<TimelineStep>>{};
  var sent = 0;
  for (final step in old) {
    if (!sentToWriter(step)) {
      held.putIfAbsent(sent, () => []).add(step);
      continue;
    }
    if (step case TogetherStep(:final steps)) {
      final parts = [
        for (final s in steps)
          if (!sentToWriter(s)) s
      ];
      if (parts.isNotEmpty) held.putIfAbsent(sent, () => []).addAll(parts);
    }
    sent++;
  }
  return held;
}

/// [answer] with the [held] steps put back, each group before the answer's step at its key (a
/// together's held parts before the together), the rest at the end; [answer] itself when none
/// is held.
List<TimelineStep> _putBack(
    List<TimelineStep> answer, Map<int, List<TimelineStep>> held) {
  if (held.isEmpty) return answer;
  return [
    for (final (i, step) in answer.indexed) ...[...?held[i], step],
    for (final at in held.keys.toList()..sort())
      if (at >= answer.length) ...held[at]!,
  ];
}

/// The variants of the stage effects in [steps] (nested ones included), per kind in order.
Map<StageEffectKind, List<LookId?>> _variants(List<TimelineStep> steps) {
  final variants = <StageEffectKind, List<LookId?>>{};
  void walk(TimelineStep step) {
    switch (step) {
      case StageEffectStep(:final kind, :final variant):
        variants.putIfAbsent(kind, () => []).add(variant);
      case TogetherStep(:final steps):
        steps.forEach(walk);
      default:
    }
  }

  steps.forEach(walk);
  variants.removeWhere((_, list) => list.every((v) => v == null));
  return variants;
}

/// [steps] with each stage effect of a kind in [variants] given the variant of the effect of
/// that kind at the same place in order (the writer's answer carries none); [seen] counts the
/// effects of each kind across calls (a travel's steps, then the timeline).
List<TimelineStep> _withVariants(
    List<TimelineStep> steps,
    Map<StageEffectKind, List<LookId?>> variants,
    Map<StageEffectKind, int> seen) {
  TimelineStep give(TimelineStep step) => switch (step) {
        StageEffectStep(:final kind, variant: null)
            when variants.containsKey(kind) =>
          switch (variants[kind]!.elementAtOrNull(
              seen.update(kind, (n) => n + 1, ifAbsent: () => 0))) {
            final variant? => StageEffectStep(
                step.kind,
                target: step.target,
                intensity: step.intensity,
                colour: step.colour,
                at: step.at,
                direction: step.direction,
                duration: step.duration,
                variant: variant,
                extras: step.extras,
              ),
            null => step,
          },
        TogetherStep(:final steps, :final extras) =>
          TogetherStep([for (final s in steps) give(s)], extras: extras),
        _ => step,
      };
  return [for (final step in steps) give(step)];
}

/// Every role [scene] places, lets travel or names in a step. A step this version can't read
/// ([OpaqueStep]) may name any role: every string in it counts, so a change round never drops a
/// cast member such a step needs (ADR-0026).
Set<RoleId> rolesOf(Scene scene) {
  final roles = <RoleId>{
    for (final p in scene.onStage) p.role,
    ...?scene.travel?.travellers,
    if (scene.look.lightOn case final role?) role,
  };
  void visit(TimelineStep step) {
    switch (step) {
      case TogetherStep(:final steps):
        steps.forEach(visit);
      case SayStep(speaker: RoleSpeaker(:final role)):
      case EnterStep(:final role):
      case ExitStep(:final role):
      case MoveStep(:final role):
      case GestureStep(:final role):
        roles.add(role);
      case StageEffectStep(target: final role?):
        roles.add(role);
      case GlowStep(target: RoleTarget(:final role)) ||
            FocusStep(target: RoleTarget(:final role)) ||
            LightingEnd(target: RoleTarget(:final role)):
        roles.add(role);
      case LightStep(:final from, :final to):
        roles.addAll([from, to].whereType<RoleTarget>().map((t) => t.role));
      case ParticlesStep(:final from, :final to):
        roles.addAll([from, to].whereType<RoleTarget>().map((t) => t.role));
      case WashStep(spec: WashSpec(target: RoleTarget(:final role))):
        roles.add(role);
      case OpaqueStep(:final json):
        roles.addAll(_stringsIn(json.values).map(RoleId.new));
      default:
        break;
    }
  }

  [...?scene.travel?.during, ...scene.timeline].forEach(visit);
  return roles;
}

/// Every string anywhere in [value] (a JSON value).
Iterable<String> _stringsIn(Object? value) sync* {
  switch (value) {
    case String():
      yield value;
    case Map<String, Object?>():
      for (final v in value.values) {
        yield* _stringsIn(v);
      }
    case List<Object?>():
      for (final v in value) {
        yield* _stringsIn(v);
      }
  }
}
