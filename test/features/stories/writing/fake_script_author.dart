// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/stories/ai_wishes/ai_wishes_model.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

/// A writer for the maker's tests (no request leaves the device): writes a story of two scenes
/// from the request (on its first two places, or paper), the request's first figure cast as
/// "hero" when there is one; a change round rewrites only the scenes asked for (scene `s2` →
/// "Changed: …") and keeps the others as they are. [failNext] makes the next call throw;
/// [hold] keeps calls waiting until [release]. Records what it was asked.
class FakeScriptAuthor implements ScriptAuthor {
  FakeScriptAuthor({this.title = 'The lost ball', this.estimate = 0.004});

  final String title;
  final double? estimate;

  final requests = <StoryRequest>[];
  final changes = <List<ChangeRequest>>[];
  AuthorProblem? failNext;
  Completer<void>? _hold;

  /// What every story's AI asked for (plan ai-wishes-and-test-stories).
  List<AiWish> asked = const [];

  /// The audience whose rules every story is written under, and whether the parent's extra
  /// rules were in force (plan audience-setting).
  StoryAudience audience = StoryAudience.child;
  bool extraRules = false;

  /// The painted figures the next story casts.
  List<BackgroundFigure> takeFromBackground = const [];

  /// A change round casts the request's first optional figure (one of the library's
  /// candidates, plan story-types-b-c) as "guest" in the scenes it changes.
  bool castOptionalInChange = false;

  /// A story casts the request's first optional figure as its hero (the library's candidate
  /// the writer chose; review E2's sources rule).
  bool castOptionalInWrite = false;

  /// Calls wait until [release].
  void hold() => _hold = Completer<void>();
  void release() {
    _hold?.complete();
    _hold = null;
  }

  Future<void> _wait() async {
    final hold = _hold;
    if (hold != null) await hold.future;
    final fail = failNext;
    if (fail != null) {
      failNext = null;
      throw fail;
    }
  }

  @override
  Future<AuthoredStory> write(StoryRequest request) async {
    requests.add(request);
    await _wait();
    final hero = castOptionalInWrite
        ? request.figures.where((f) => f.optional).firstOrNull
        : request.figures.firstOrNull;
    Backdrop placeOf(int i) => i < request.places.length
        ? ScreenBackdrop(request.places[i].ref)
        : Backdrop.paper;
    final script = StoryScript(
      cast: [
        if (hero != null)
          CastMember(
              id: const RoleId('hero'),
              name: hero.facts?.name ?? 'Hero',
              figure: hero.ref),
      ],
      scenes: [
        Scene(
          id: 's1',
          backdrop: placeOf(0),
          onStage: [
            if (hero != null)
              const Placement(role: RoleId('hero'), at: StagePoint(0.4, 0.9)),
          ],
          timeline: [
            const SayStep(Narrator(), 'Once upon a time.'),
            if (hero != null)
              const SayStep(RoleSpeaker(RoleId('hero')), 'Where is my ball?'),
          ],
        ),
        Scene(
          id: 's2',
          backdrop: placeOf(1),
          timeline: const [SayStep(Narrator(), 'And there it was.')],
        ),
      ],
      mood: request.mood ?? StoryMood.cheerful,
    );
    return AuthoredStory(
      script: script,
      title: title,
      language: request.language,
      outline: const [
        OutlineEntry('s1', 'The ball is lost.'),
        OutlineEntry('s2', 'The ball is found.'),
      ],
      takenFromBackground: takeFromBackground,
      asked: asked,
      answer: const {'fake': true},
      model: 'fake/writer',
      costUsd: 0.002,
      audience: audience,
      extraRules: extraRules,
    );
  }

  @override
  Future<AuthoredStory> change(
      StoryRequest request, StoryScript current, List<ChangeRequest> changes,
      {String? title}) async {
    requests.add(request);
    this.changes.add(changes);
    await _wait();
    final asked = {
      for (final c in changes)
        if (c.scene case final scene?) scene: c.text
    };
    final whole = [
      for (final c in changes)
        if (c.scene == null) c.text
    ];
    final guest = castOptionalInChange
        ? request.figures.where((f) => f.optional).firstOrNull
        : null;
    final script = mergeChangedScenes(
      current,
      order: [for (final s in current.scenes) SceneEntry.existing(s.id)],
      changed: {
        for (final scene in current.scenes)
          if (asked[scene.id] case final text?)
            scene.id: Scene(
              id: scene.id,
              backdrop: scene.backdrop,
              onStage: [
                if (guest != null)
                  const Placement(
                      role: RoleId('guest'), at: StagePoint(0.6, 0.9)),
              ],
              timeline: [SayStep(const Narrator(), 'Changed: $text')],
            ),
      },
      cast: [
        if (guest != null)
          CastMember(
              id: const RoleId('guest'),
              name: guest.facts?.name ?? 'Guest',
              figure: guest.ref),
      ],
      mood: current.mood,
      style: current.style,
    );
    return AuthoredStory(
      script: script,
      title: whole.isEmpty ? (title ?? this.title) : '${title ?? this.title}!',
      language: request.language,
      outline: const [],
      asked: this.asked,
      answer: const {'fake': true},
      costUsd: 0.001,
      audience: audience,
      extraRules: extraRules,
    );
  }

  /// What [maxCostUsd] answers (the one-tap story's writer bound).
  double? maxCost = 0.012;

  @override
  Future<double?> maxCostUsd(String language) async => maxCost;

  @override
  Future<double?> estimateCostUsd(StoryRequest request,
          {StoryScript? changing,
          List<ChangeRequest> changes = const []}) async =>
      estimate;
}
