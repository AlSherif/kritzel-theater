// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/stories/ai_wishes/ai_wishes_model.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart'
    show Play, PlayLength, PlayLine, StageBusiness;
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

  /// The plays staged, and the plays of the change rounds that only restaged.
  final staged = <Play>[];
  final restaged = <Play>[];

  /// Whether a request leaves room for a play ([canStage]); the lengths asked.
  bool Function(PlayLength length) fits = (_) => true;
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

  /// A story casts nobody (a narrator's story), whatever the request offers.
  bool castNobody = false;

  /// A staged play's lines are all said by the narrator, whoever the play gave them to.
  bool everyLineByNarrator = false;

  /// How many of the figures "Everyone plays" misses its repair round brings on stage (cast
  /// and placed in the first scene); null: the repair changes nothing of the cast.
  int? repairBrings;

  /// The next change round throws this (the first write goes through).
  AuthorProblem? failNextChange;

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
    final hero = castNobody
        ? null
        : castOptionalInWrite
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

  /// Stages [play] as it is: a scene per scene of the play (on the request's places in order,
  /// then paper), the narrator's lines the narrator's, a figure's line said by the request's
  /// figure of that name (cast under its own role), else by "hero" (the request's first
  /// figure; the narrator without one); with [everyLineByNarrator], every line by the
  /// narrator. Each scene's first stage business is its stage wish.
  @override
  Future<AuthoredStory> stage(StoryRequest request, Play play) async {
    requests.add(request);
    staged.add(play);
    await _wait();
    final hero = castNobody
        ? null
        : castOptionalInWrite
            ? request.figures.where((f) => f.optional).firstOrNull
            : request.figures.firstOrNull;
    final others = <String, StoryFigure>{};
    RoleId roleOf(String speaker) {
      final named = request.figures
          .where((f) => f.facts?.name?.toLowerCase() == speaker.toLowerCase())
          .firstOrNull;
      if (named == null || named.ref == hero!.ref) return const RoleId('hero');
      others[named.alias] = named;
      return RoleId(named.alias);
    }

    // A role that speaks stands on the stage of its scene.
    final speaking = <Set<RoleId>>[];
    final timelines = [
      for (final scene in play.scenes)
        () {
          final roles = <RoleId>{};
          speaking.add(roles);
          return [
            for (final line in scene.whereType<PlayLine>())
              if (line.speaker == null || hero == null || everyLineByNarrator)
                SayStep(const Narrator(), line.text)
              else
                () {
                  final role = roleOf(line.speaker!);
                  roles.add(role);
                  return SayStep(RoleSpeaker(role), line.text);
                }(),
          ];
        }(),
    ];
    final script = StoryScript(
      cast: [
        if (hero != null)
          CastMember(
              id: const RoleId('hero'),
              name: hero.facts?.name ?? 'Hero',
              figure: hero.ref),
        for (final other in others.values)
          CastMember(
              id: RoleId(other.alias),
              name: other.facts!.name!,
              figure: other.ref),
      ],
      scenes: [
        for (final (i, scene) in play.scenes.indexed)
          Scene(
            id: 's${i + 1}',
            backdrop: i < request.places.length
                ? ScreenBackdrop(request.places[i].ref)
                : Backdrop.paper,
            onStage: [
              if (hero != null)
                const Placement(role: RoleId('hero'), at: StagePoint(0.4, 0.9)),
              for (final (n, other) in others.values.indexed)
                if (speaking[i].contains(RoleId(other.alias)))
                  Placement(
                      role: RoleId(other.alias),
                      at: StagePoint(0.6 + 0.05 * n, 0.9)),
            ],
            stageWish: scene.whereType<StageBusiness>().firstOrNull?.text,
            timeline: timelines[i],
          ),
      ],
      mood: request.mood ?? StoryMood.cheerful,
    );
    return AuthoredStory(
      script: script,
      title: play.title,
      language: request.language,
      outline: [
        for (final scene in script.scenes) OutlineEntry(scene.id, 'A scene.'),
      ],
      takenFromBackground: takeFromBackground,
      asked: asked,
      answer: const {'fake': true},
      model: 'fake/stager',
      costUsd: 0.002,
      audience: audience,
      extraRules: extraRules,
    );
  }

  @override
  bool canStage(StoryRequest request, PlayLength length) => fits(length);

  /// What [estimateStageUsd] and [maxStageUsd] answer.
  double? stageEstimate = 0.004;

  @override
  Future<double?> estimateStageUsd(StoryRequest request, PlayLength length,
      {StoryScript? changing, List<ChangeRequest> changes = const []}) async {
    restagingEstimates += changing == null ? 0 : 1;
    return stageEstimate;
  }

  /// How often a restaging's estimate was asked.
  int restagingEstimates = 0;

  @override
  Future<double?> maxStageUsd(String language) async => stageEstimate;

  @override
  Future<AuthoredStory> change(
      StoryRequest request, StoryScript current, List<ChangeRequest> changes,
      {String? title, Play? play}) async {
    requests.add(request);
    this.changes.add(changes);
    await _wait();
    if (failNextChange case final fail?) {
      failNextChange = null;
      throw fail;
    }
    final everyone = changes
        .any((c) => c.scene == null && c.text.startsWith('Everyone plays:'));
    if (everyone && repairBrings != null) {
      if (play != null) restaged.add(play);
      final brought =
          missingCast(request, current).take(repairBrings!).toList();
      final first = current.scenes.first;
      return AuthoredStory(
        script: current.copyWith(cast: [
          ...current.cast,
          for (final (i, f) in brought.indexed)
            CastMember(
                id: RoleId('late${i + 1}'),
                name: f.facts?.name ?? 'Late',
                figure: f.ref),
        ], scenes: [
          first.copyWith(onStage: [
            ...first.onStage,
            for (final (i, _) in brought.indexed)
              Placement(
                  role: RoleId('late${i + 1}'),
                  at: StagePoint(0.2 + 0.1 * i, 0.9)),
          ]),
          ...current.scenes.skip(1),
        ]),
        title: title ?? this.title,
        language: request.language,
        asked: this.asked,
        answer: const {'fake': true},
        costUsd: 0.001,
        audience: audience,
        extraRules: extraRules,
      );
    }
    if (play != null) {
      // A restaging: every line stays; a scene asked for (all of them for a change of the
      // whole story) gets the request as its stage wish.
      restaged.add(play);
      final whole = [
        for (final c in changes)
          if (c.scene == null) c.text
      ];
      return AuthoredStory(
        script: current.copyWith(scenes: [
          for (final scene in current.scenes)
            switch ([
              ...whole,
              for (final c in changes)
                if (c.scene == scene.id) c.text,
            ]) {
              [] => scene,
              final texts =>
                scene.copyWith(stageWish: () => 'Restaged: ${texts.join(' ')}'),
            },
        ]),
        title: title ?? this.title,
        language: request.language,
        asked: this.asked,
        answer: const {'fake': true},
        costUsd: 0.001,
        audience: audience,
        extraRules: extraRules,
      );
    }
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
