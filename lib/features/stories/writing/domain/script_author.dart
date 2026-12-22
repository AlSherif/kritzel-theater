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
        // The writer doesn't stage looks yet (plan writer-looks): a changed scene keeps its look.
        switch (byId[entry.id]?.look) {
          final look?
              when replaced.look == SceneLook.plain &&
                  look != SceneLook.plain =>
            replaced.copyWith(look: look),
          _ => replaced,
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
