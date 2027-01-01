// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../ai_wishes/ai_wishes_model.dart' show AiWish;
import '../../library/library_model.dart' show StoryAudience;
import '../../playwright/playwright_model.dart'
    show Play, PlayLength, StepReceipt, isStagingRequest;
import '../../script/script.dart';
import '../../library/library_model.dart' show OwnLine;
import 'sent_texts.dart';
import 'story_request.dart';

/// Writes a story script from a [StoryRequest] and changes it in a round (plan script-author,
/// Decision 1; flow c with a change round, decided 2026-12-18). Implemented in `writing/data`
/// over `ai_access`'s gateway (ADR-0005: the port in the consumer). Every method throws an
/// [AuthorProblem]; nothing is sent without the family's tap (the caller asks `ensureAiSend`
/// with [estimateCostUsd] first).
abstract interface class ScriptAuthor {
  /// Writes the whole story: one answer, the AI gateway's one repair when the answer is cut off,
  /// unreadable or breaks the stage's rules (plan provider-port), and one more send of its own
  /// when an own line is still lost.
  Future<AuthoredStory> write(StoryRequest request);

  /// Changes [current] (titled [title]) as the family asks in [changes]: the answer holds the
  /// changed and new scenes and the new outline; every scene it doesn't change stays exactly as
  /// it is (Decision 7). Repair as [write]. The merged story is checked against
  /// [request]'s own lines: a change the family asks for in one of their own lines changes the
  /// brief's own lines first (the prompt screen's job), so the request holds the new wording.
  ///
  /// With [play] (the story's own lines, `playOf`) the round only restages (LLM format 4): the
  /// lines go out as numbers and come back as numbers, no spoken word, line order or scene can
  /// change, and the own lines are not asked again.
  Future<AuthoredStory> change(
      StoryRequest request, StoryScript current, List<ChangeRequest> changes,
      {String? title, Play? play});

  /// Stages [play] (ADR-0038, decision 4; LLM format 4): the script that plays its lines, each
  /// named by its number and filled in from the play, so no spoken word changes. One answer and
  /// the gateway's one repair; a line the stager leaves out, names twice or misplaces is then
  /// put right and counted in the story's needs, never dropped. The story's title is the
  /// play's.
  Future<AuthoredStory> stage(StoryRequest request, Play play);

  /// Whether [request]'s material leaves room for a play of [length] in the stager's request:
  /// asked before a play is paid for.
  bool canStage(StoryRequest request, PlayLength length);

  /// What one [stage] of a play of [length] for [request] may cost at most in USD (the send and
  /// its repair); null when the price is unknown. With [changing], of the restaging of that
  /// story with [changes] ([change] with a play), whose request also carries the staging so far.
  Future<double?> estimateStageUsd(StoryRequest request, PlayLength length,
      {StoryScript? changing, List<ChangeRequest> changes = const []});

  /// What one [stage] in [language] may cost at most for the largest request the stager takes;
  /// null when the price is unknown.
  Future<double?> maxStageUsd(String language);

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

/// Whether a change round of [changes] reruns the stage step only (plan writer-pipeline,
/// Decision 6): every change is a staging request ([isStagingRequest]).
bool isStagingChange(List<ChangeRequest> changes) =>
    changes.isNotEmpty && changes.every((c) => isStagingRequest(c.text));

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
/// nearest valid way ([needs]), what the AI asked for that the app lacks ([asked], filtered:
/// plan ai-wishes-and-test-stories), who answered and what the sends cost, and the [audience]
/// whose rules the kept answer was written under, with [extraRules] when the parent's extra rules
/// were in force (plan audience-setting: the gateway says so in its result).
final class AuthoredStory {
  AuthoredStory({
    required this.script,
    required this.title,
    required this.language,
    List<OutlineEntry> outline = const [],
    List<BackgroundFigure> takenFromBackground = const [],
    required this.answer,
    Map<String, int> needs = const {},
    List<AiWish> asked = const [],
    this.model,
    this.costUsd,
    this.sends = 1,
    this.audience = StoryAudience.child,
    this.extraRules = false,
  })  : outline = List.unmodifiable(outline),
        takenFromBackground = List.unmodifiable(takenFromBackground),
        needs = Map.unmodifiable(needs),
        asked = List.unmodifiable(asked);

  final StoryScript script;
  final String title;
  final String language;
  final List<OutlineEntry> outline;
  final List<BackgroundFigure> takenFromBackground;
  final Map<String, Object?> answer;
  final Map<String, int> needs;

  /// What the AI asked for that the app doesn't have, each distinct, from the first answer and
  /// the one kept together; a word only where the privacy filter (`wishOf`) lets it through.
  /// What `WriteStory` counts on the device.
  final List<AiWish> asked;
  final String? model;

  /// What the sends cost as the provider reported it; null when it didn't say.
  final double? costUsd;

  /// How many requests were sent (1 to 3).
  final int sends;

  /// The audience whose rules the kept answer was written under.
  final StoryAudience audience;

  /// Whether the parent's extra rules were added after the fixed rules.
  final bool extraRules;

  /// This story, staged after the play steps [play] paid for (plan writer-pipeline): their
  /// sends and costs join its own, their extra rules count, [needs] join its needs.
  AuthoredStory after(StepReceipt play, {Map<String, int> needs = const {}}) =>
      AuthoredStory(
        script: script,
        title: title,
        language: language,
        outline: outline,
        takenFromBackground: takenFromBackground,
        answer: answer,
        needs: {...this.needs, ...needs},
        asked: asked,
        model: model,
        costUsd: costUsd == null && play.costUsd == null
            ? null
            : (costUsd ?? 0) + (play.costUsd ?? 0),
        sends: sends + play.sends,
        audience: audience,
        extraRules: extraRules || play.extraRules,
      );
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

/// The family's own [lost] lines are not in the story word for word after the repair round, or
/// its [misgiven] ones are said by somebody they were not given to (ADR-0044); [story] is the
/// valid story as it is (the caller may offer to keep it).
final class AuthorOwnLinesLost extends AuthorProblem {
  AuthorOwnLinesLost(List<OwnLine> lost,
      {List<OwnLine> misgiven = const [], this.story})
      : lost = List.unmodifiable(lost),
        misgiven = List.unmodifiable(misgiven),
        super(
            answer: story?.answer,
            costUsd: story?.costUsd,
            sends: story?.sends ?? 0);

  final List<OwnLine> lost;
  final List<OwnLine> misgiven;
  final AuthoredStory? story;

  @override
  String toString() => 'AuthorOwnLinesLost($lost, misgiven: $misgiven)';
}

/// The request held words not suitable for the [audience] (an audience id: `child`, `teen`;
/// plan language-check): nothing was sent or spent. [findings] name each place and its words.
final class AuthorUnsuitableRequest extends AuthorProblem {
  AuthorUnsuitableRequest(List<FlaggedText> findings, {required this.audience})
      : findings = List.unmodifiable(findings);

  final List<FlaggedText> findings;
  final String audience;

  @override
  String toString() => 'AuthorUnsuitableRequest($findings)';
}

/// The answer still held words not suitable for the [audience] after the gateway's one word
/// retry ([words]); [story] is the story it makes when it is valid, kept so a parent may still
/// choose to see it (paid for, never dropped); [misgiven] are the family's own lines it gives
/// to somebody else.
final class AuthorUnsuitableAnswer extends AuthorProblem {
  AuthorUnsuitableAnswer(List<String> words,
      {required this.audience,
      this.story,
      List<OwnLine> misgiven = const [],
      super.answer,
      super.costUsd,
      super.sends})
      : words = List.unmodifiable(words),
        misgiven = List.unmodifiable(misgiven);

  final List<String> words;
  final String audience;
  final AuthoredStory? story;
  final List<OwnLine> misgiven;

  @override
  String toString() => 'AuthorUnsuitableAnswer($words)';
}

/// What went wrong with the AI request: `ai_access`'s problems, one to one (the domain imports
/// no other module; the presentation maps them to `AiProblem` for the message).
enum AuthorAiProblem {
  notConnected,
  noConsent,
  invalidKey,
  noCredit,
  rateLimited,
  freeModelBusy,
  offline,
  providerUnavailable,
  modelUnsupported,
  invalidOutput,
  unsuitable,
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
/// [style] are the answer's, and [look], [opening] and [closing] when given (format v5, plan
/// writer-looks). A name in [order] that [current] doesn't have is left out (the mapping
/// reports it before).
StoryScript mergeChangedScenes(
  StoryScript current, {
  required List<SceneEntry> order,
  required Map<String, Scene> changed,
  required List<CastMember> cast,
  required StoryMood mood,
  required StoryStyle style,
  StoryLook? look,
  Change? opening,
  Change? closing,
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
    look: look,
    opening: opening,
    closing: closing,
  );
}

/// Whether a change round sends [step] to the writer: not a step this app can't show
/// ([OpaqueStep], ADR-0026); since plan writer-looks the writer stages every step of format v5,
/// the lighting steps, thunder and the rainbow included. A together only if one of its parts
/// is sent.
bool sentToWriter(TimelineStep step) => switch (step) {
      OpaqueStep() => false,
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

/// [replaced], the writer's answer for the changed scene [old], with what the writer wasn't
/// sent taken over from [old]: the steps this app can't show ([sentToWriter]), put back where
/// they stood among the sent steps, and its look when the answer has none (an older answer).
/// [replaced] itself when nothing is taken over.
Scene keptThroughChange(Scene old, Scene replaced) {
  // Only an answer without a look (an older one) maps to the shared `SceneLook.plain`; a
  // written "neutral day" is a look of its own, equal to it but not the same object.
  final look =
      identical(replaced.look, SceneLook.plain) ? old.look : replaced.look;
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
  if (identical(look, replaced.look) &&
      identical(during, travel?.during) &&
      identical(timeline, replaced.timeline)) {
    return replaced;
  }
  return replaced.copyWith(
    look: look,
    travel: () => switch (travel) {
      final travel? when !identical(during, travel.during) => Travel(
          tile: travel.tile,
          screens: travel.screens,
          toward: travel.toward,
          duration: travel.duration,
          during: during!,
          travellers: travel.travellers,
          extras: travel.extras,
        ),
      final travel => travel,
    },
    timeline: timeline,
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
