// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' show Random;

import 'package:kritzel_theater/features/drawings/drawings_model.dart'
    show
        AnalysisFailed,
        Analysed,
        Analysing,
        Cutting,
        DefaultRole,
        Drawing,
        DrawingId,
        Figure,
        FiguresFound,
        FiguresSaved,
        FigureCatalog,
        FigureId,
        FindFailed,
        FindFigures,
        FindFiguresRun,
        FindingParts,
        FindStopped,
        PartsFound,
        PictureProgress;
import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceKind, ResourceRef;

import '../../library/library_model.dart' show Story, StoryBrief;
import '../../playwright/playwright_model.dart'
    show CraftDeck, WriteProgress, surpriseIdea;
import '../../script/script.dart' show DrawingRef, FigureRef;
import '../../stage_sets/stage_sets_model.dart'
    show
        DraftHint,
        PlateChoice,
        PlateNotMade,
        PlateScreenBase,
        StageSet,
        StageSetFromPictures,
        StageSetId,
        StageSetLibrary,
        StageSetLimits,
        StageRole,
        draftHintOf;
import '../../writing/writing_model.dart'
    show
        AuthorProblem,
        AuthorUnsuitableAnswer,
        MakerInputs,
        StoryMaking,
        StoryRequest,
        StoryRequestBuild,
        StoryRequestReady,
        StoryRequestTooMuch,
        StoryToWrite,
        WriteFailed,
        WriteEnd,
        WriteFailure,
        WriteStory,
        Written,
        WrittenLate,
        briefOf;
import 'one_tap_session.dart';

/// What a one-tap run starts from (plan one-tap-from-anywhere).
sealed class OneTapStart {
  const OneTapStart();
}

/// New photos, straightened and stored: everything is made.
final class FromNewPhotos extends OneTapStart {
  FromNewPhotos(List<Drawing> pictures)
      : pictures = List.unmodifiable(pictures) {
    _checkCount(pictures.length);
  }

  final List<Drawing> pictures;
}

/// Saved pictures (1 to [StageSetLimits.maxScreens], each once): each skips what it has.
final class FromPictures extends OneTapStart {
  FromPictures(List<DrawingId> pictures)
      : pictures = List.unmodifiable(pictures) {
    _checkCount(pictures.length);
    if (pictures.toSet().length != pictures.length) {
      throw ArgumentError('A picture is picked once');
    }
  }

  final List<DrawingId> pictures;
}

/// A stage set, used as it is: nothing is scanned, cut or made before the writing.
final class FromStageSet extends OneTapStart {
  const FromStageSet(this.stageSet);

  final StageSetId stageSet;
}

void _checkCount(int pictures) {
  if (pictures < 1 || pictures > StageSetLimits.maxScreens) {
    throw ArgumentError(
        'One tap takes 1 to ${StageSetLimits.maxScreens} pictures, got $pictures');
  }
}

/// What a start was read as, before anything is sent (plan one-tap-from-anywhere): the
/// [pictures] with what each has already ([progress]; null for a new photo), or the
/// [stageSet], and the [players]: the figures that are there already and can act or move, in
/// the order the screen shows them (and "Everyone plays" asks for them).
final class OneTapMaterial {
  OneTapMaterial._(this.from,
      {List<Drawing> pictures = const [],
      List<PictureProgress?> progress = const [],
      this.stageSet,
      List<Figure> players = const [],
      Set<DrawingId>? worksOn})
      : pictures = List.unmodifiable(pictures),
        worksOn = Set.unmodifiable(worksOn ?? {for (final p in pictures) p.id}),
        progress = List.unmodifiable(progress),
        players = List.unmodifiable(players);

  /// New photos: nothing is there yet.
  factory OneTapMaterial.newPhotos(List<Drawing> pictures) =>
      OneTapMaterial._(FromNewPhotos(pictures),
          pictures: pictures, progress: [for (final _ in pictures) null]);

  final OneTapStart from;
  final List<Drawing> pictures;
  final List<PictureProgress?> progress;
  final StageSet? stageSet;
  final List<Figure> players;

  /// The pictures a run on this works on: the ones it starts from, or those the stage set's
  /// backgrounds and figures were cut from. They must stay as they are until the run is over.
  final Set<DrawingId> worksOn;

  /// What each picture still needs, for the session's rows and the estimate.
  List<OneTapPicture> get needs => [
        for (final (i, picture) in pictures.indexed)
          _needsOf(progress[i], picture),
      ];

  static OneTapPicture _needsOf(PictureProgress? has, Drawing picture) {
    final ref = ResourceRef(ResourceKind.drawing, picture.id.value);
    if (has == null) return (look: true, cut: true, parts: true, ref: null);
    // A picture with figures is neither looked at nor cut again (Decision 2); its actors
    // without parts get the parts step (Decision 3).
    if (has.isCut) {
      return (
        look: false,
        cut: false,
        parts: has.actorsWithoutParts > 0,
        ref: ref
      );
    }
    return (look: !has.aiLooked, cut: true, parts: true, ref: ref);
  }
}

/// How a one-tap run ended.
sealed class OneTapEnd {
  const OneTapEnd();
}

/// The story was written and stored as a draft ([story]) on [stageSet] (made from the
/// pictures; null for "One idea, one tap").
final class OneTapDone extends OneTapEnd {
  const OneTapDone(this.story, this.stageSet);

  final Story story;
  final StageSet? stageSet;
}

/// The family stopped the run: what was made so far stays (the figures, the [stageSet] when it
/// was made); a story that still arrives is stored as a draft.
final class OneTapStopped extends OneTapEnd {
  const OneTapStopped({this.stageSet});

  final StageSet? stageSet;
}

/// Why writing failed (the figures and the stage set stay; "Try again" writes again).
enum OneTapWriteFailure {
  /// The writer failed ([OneTapWriteFailed.problem] says how).
  author,

  /// The stage set and its figures don't fit one request.
  tooMuch,

  /// The story was written but couldn't be stored ([OneTapWriteFailed.story] keeps it).
  notSaved,

  /// The libraries couldn't be read.
  failed,
}

/// Writing the story failed; [stageSet] (made from the pictures; null for "One idea, one tap")
/// and the figures stay.
final class OneTapWriteFailed extends OneTapEnd {
  const OneTapWriteFailed(this.failure, this.stageSet,
      {this.problem, this.story, this.toWrite, this.request});

  final OneTapWriteFailure failure;
  final StageSet? stageSet;

  /// The writer's problem for [OneTapWriteFailure.author].
  final AuthorProblem? problem;

  /// The story that was written but not stored ([OneTapWriteFailure.notSaved]).
  final Story? story;

  /// What was written and with which request, for "Show anyway" after the language check
  /// flagged the answer ([AuthorUnsuitableAnswer]; plan language-check).
  final StoryToWrite? toWrite;
  final StoryRequest? request;
}

/// No stage set could be made from the pictures (its plate or its store failed); the figures
/// stay in the library.
final class OneTapFailed extends OneTapEnd {
  const OneTapFailed();
}

/// One run of the one-tap story: its [session] as it changes ([updates]), its end ([done]) and
/// [stop].
final class OneTapRun {
  OneTapRun._(this._session);

  OneTapSession _session;
  final _updates = StreamController<OneTapSession>.broadcast(sync: true);
  final _done = Completer<OneTapEnd>();
  FindFiguresRun? _finding;

  /// The run's state now.
  OneTapSession get session => _session;

  /// Every new state.
  Stream<OneTapSession> get updates => _updates.stream;

  /// How the run ended.
  Future<OneTapEnd> get done => _done.future;

  /// "Stop": ends after the running step (a scan that was sent is waited for and kept); while
  /// the story is written the run ends now, and a story that still arrives is stored as a
  /// draft.
  void stop() {
    if (!_session.canStop) return;
    _set(_session.stop());
    _finding?.cancel();
    if (_session.rowOf(OneTapStep.writing)?.state == OneTapState.running) {
      _end(OneTapStopped(stageSet: _stageSet));
    }
  }

  StageSet? _stageSet;

  void _set(OneTapSession session) {
    _session = session;
    if (!_updates.isClosed) _updates.add(session);
  }

  void _row(OneTapStep step, int? picture, OneTapState state,
          {ResourceRef? made}) =>
      _set(_session.withRow(step, picture, state, made: made));

  bool get _ended => _done.isCompleted;

  void _end(OneTapEnd end) {
    if (_ended) return;
    if (end is OneTapStopped) _set(_session.stopped());
    _done.complete(end);
    unawaited(_updates.close());
  }
}

/// "One picture, one tap" (plan one-tap-story; review D1, D9): the orchestrator of the whole
/// flow, without a screen. Per picture `drawings`' chain ([FindFigures]: the AI scan with the
/// family's prompt as its hint, the figures cut out with the AI's boxes and the on-device
/// model, saved); then one stage set from the pictures ([StageSetFromPictures], one screen per
/// picture joined by ways to the right, the AI scan's draft rule: the figures whose default
/// role isn't fixed taken out, the rest painted); then the story from the brief (the prompt,
/// the stage set, the language) through [WriteStory], the one write path it shares with the
/// maker (review E2), stored as a draft with the mark `made-from-picture`.
///
/// Every failure falls back as the screens do: a failed scan cuts on the device alone; a
/// picture without figures stays a painted screen (the writer then tells a narrator's story); a
/// plate that can't be made with the parts taken out is made of the whole picture. The caller
/// asks for consent and the cost gate once for every send ([estimateUsd]) before [run].
final class OneTapStory {
  OneTapStory({
    required FindFigures findFigures,
    required FigureCatalog figures,
    required StageSetFromPictures stageSets,
    StageSetLibrary? stageSetLibrary,
    required WriteStory writer,
    required Future<CraftDeck> Function() deck,
    DateTime Function() clock = DateTime.now,
    int Function(int count)? pick,
  })  : _pick = pick ?? Random().nextInt,
        _deck = deck,
        _find = findFigures,
        _figures = figures,
        _stageSets = stageSets,
        _stageSetLibrary = stageSetLibrary,
        _writer = writer,
        _clock = clock;

  /// Hears the steps of the writer's pipeline while a story is written (plan
  /// writer-pipeline, Decision 4): the screen's controller sets it.
  void Function(WriteProgress step)? onWriteProgress;

  /// Hears the request a story is about to be written from (plan playbill: the family's own
  /// material for the wait): the screen's controller sets it.
  void Function(StoryRequest request)? onWriting;

  /// Counts the writes, so that only the newest one's steps are passed on.
  var _writes = 0;

  final FindFigures _find;
  final FigureCatalog _figures;
  final StageSetFromPictures _stageSets;

  /// Where a stage set start reads its stage set (null: no stage set starts).
  final StageSetLibrary? _stageSetLibrary;
  final WriteStory _writer;
  final DateTime Function() _clock;
  final int Function(int count) _pick;

  /// The craft cards (the part `playwright`'s), read when an idea is drawn.
  final Future<CraftDeck> Function() _deck;

  /// What one tap on new photos may cost at most in USD ([estimate] with nothing there yet).
  Future<double?> estimateUsd(List<Drawing> pictures,
          {required String prompt, required String language}) =>
      estimate(OneTapMaterial.newPhotos(pictures),
          prompt: prompt, language: language);

  /// What one tap on [material] may cost at most in USD, counting only the steps that will run
  /// (plan one-tap-from-anywhere, Decision 10): with [analyze] the scan of every picture the AI
  /// hasn't looked at (with [prompt] as its hint) and the parts and mouths of every picture
  /// whose actors lack them (a bound per picture, plan mouths); and the writer's largest
  /// request ([WriteStory.maxCostUsd]; with [everyonePlays] its one repair too). Null when a
  /// part can't be estimated (the gate asks then).
  Future<double?> estimate(OneTapMaterial material,
      {required String prompt,
      required String language,
      bool analyze = true,
      bool everyonePlays = false}) async {
    var sum = 0.0;
    if (analyze) {
      final needs = material.needs;
      final looked = [
        for (final (i, need) in needs.indexed)
          if (need.look) material.pictures[i],
      ];
      if (looked.isNotEmpty) {
        // The scan with its picture's parts.
        final scans =
            await _find.estimate(looked, hint: prompt, language: language);
        if (scans == null) return null;
        sum += scans;
      }
      final partsOnly = needs.where((n) => !n.look && n.parts).length;
      if (partsOnly > 0) {
        final bound = await _find.partsBoundUsd(language: language);
        if (bound == null) return null;
        sum += bound * partsOnly;
      }
    }
    final writer =
        await _writer.maxCostUsd(language, everyonePlays: everyonePlays);
    return writer == null ? null : sum + writer;
  }

  /// Reads what [from] starts from (plan one-tap-from-anywhere, Decision 1: `drawings` says
  /// what a picture has): the pictures with their progress, or the stage set, and the figures
  /// that would play. A saved picture that is gone is left out. Throws a [StateError] when
  /// nothing is left to start from (every picture or the stage set is gone).
  Future<OneTapMaterial> material(OneTapStart from) async {
    switch (from) {
      case FromNewPhotos(:final pictures):
        return OneTapMaterial.newPhotos(pictures);
      case FromPictures(pictures: final ids):
        final pictures = <Drawing>[];
        final progress = <PictureProgress>[];
        final players = <Figure>[];
        for (final id in ids) {
          final drawing = await _figures.drawing(id);
          if (drawing == null) continue;
          pictures.add(drawing);
          progress.add(await _figures.progress(id));
          players.addAll([
            for (final f in await _figures.figures(drawing: id))
              if (f.defaultRole != DefaultRole.fixed) f,
          ]);
        }
        if (pictures.isEmpty) throw StateError('No picture to start from');
        return OneTapMaterial._(from,
            pictures: pictures, progress: progress, players: players);
      case FromStageSet(stageSet: final id):
        final stageSet = await _stageSetLibrary?.stageSet(id);
        if (stageSet == null) throw StateError('No stage set to start from');
        // Decision 4: its placed figures that can act or move, by the writer's own rule
        // (`requiredCast`: the library's role, or how it stands on a screen), in the order
        // the request lists them, so the row shows whom "Everyone plays" asks for.
        final active = {
          for (final screen in stageSet.screens)
            for (final placed in screen.figures)
              if (placed.role != StageRole.fixed) placed.figure.id,
        };
        final players = <Figure>[];
        final worksOn = <DrawingId>{};
        final seen = <String>{};
        for (final screen in stageSet.screens) {
          if (screen.base case PlateScreenBase(:final plate)) {
            final picture = await _figures.figure(FigureId(plate.id));
            if (picture != null) worksOn.add(picture.drawing);
          }
          for (final placed in screen.figures) {
            if (!seen.add(placed.figure.id)) continue;
            final figure = await _figures.figure(FigureId(placed.figure.id));
            if (figure == null) continue;
            worksOn.add(figure.drawing);
            if (figure.defaultRole != DefaultRole.fixed ||
                active.contains(placed.figure.id)) {
              players.add(figure);
            }
          }
        }
        return OneTapMaterial._(from,
            stageSet: stageSet, players: players, worksOn: worksOn);
    }
  }

  /// Starts the run on [material] ([OneTapStory.material]) with the family's [prompt] (may be
  /// empty) in [language]. Per picture only what it lacks runs (the rest shows as "already
  /// there"); a stage set start goes straight to the writing. With [analyze] the AI is used
  /// before the writing (the look, the parts); with [withLibrary] the writer may add more from
  /// the library; with [everyonePlays] every figure that can act or move must be on stage,
  /// except those in [leftOut] (ADR-0035).
  OneTapRun start(OneTapMaterial material,
      {required String prompt,
      required String language,
      bool analyze = true,
      bool withLibrary = false,
      bool everyonePlays = false,
      Set<FigureId> leftOut = const {}}) {
    final stageSet = material.stageSet;
    final run = OneTapRun._(OneTapSession.from(material.needs,
        analyze: analyze,
        stageSet: stageSet == null
            ? null
            : ResourceRef(ResourceKind.stageSet, stageSet.id.value)));
    run._stageSet = stageSet;
    unawaited(_go(run, material,
        prompt: prompt,
        language: language,
        analyze: analyze,
        withLibrary: withLibrary,
        everyonePlays: everyonePlays,
        leftOut: leftOut));
    return run;
  }

  /// Starts the run on new photos ([start] with nothing there yet): [pictures] straightened
  /// and stored, 1 to the stage set's screen limit.
  OneTapRun run(List<Drawing> pictures,
          {required String prompt,
          required String language,
          bool analyze = true,
          bool withLibrary = false,
          bool everyonePlays = false}) =>
      start(OneTapMaterial.newPhotos(pictures),
          prompt: prompt,
          language: language,
          analyze: analyze,
          withLibrary: withLibrary,
          everyonePlays: everyonePlays);

  /// "One idea, one tap" (plan story-types-b-c, type c): the request for [brief] with every
  /// candidate the library offers (all optional) and what it may cost; null cost when unknown.
  /// [briefOfIdea] makes the brief.
  Future<({StoryRequestBuild build, double? costUsd})> ideaRequest(
      StoryBrief brief,
      {required String language}) async {
    final build =
        await _writer.request(brief, language: language, withLibrary: true);
    final cost = switch (build) {
      StoryRequestReady(:final request) => await _writer.estimateUsd(request),
      StoryRequestTooMuch() => null,
    };
    return (build: build, costUsd: cost);
  }

  /// The brief of an idea: [prompt] (may be empty: a story idea from the craft cards is
  /// picked then, as "Surprise me" does) in [language]. With cards that can't be read the
  /// brief has no idea; the request, which reads the same cards, then fails the run.
  Future<StoryBrief> briefOfIdea(String prompt,
      {required String language}) async {
    String? idea;
    if (prompt.trim().isEmpty) {
      try {
        idea = surpriseIdea(await _deck(), null, _pick);
      } on Object {
        idea = null;
      }
    }
    return briefOf(_ideaInputs(prompt, language, seed: idea));
  }

  MakerInputs _ideaInputs(String prompt, String language, {String? seed}) =>
      MakerInputs(
        prompt: prompt,
        seed: seed,
        language: language,
        making: StoryMaking.idea,
        withLibrary: true,
      );

  /// Starts "One idea, one tap" on [brief] ([briefOfIdea]) in [language]: the library's
  /// candidates are chosen on the device, then the story is written from them and stored as a
  /// draft marked `made-from-idea` and `with-library-things`.
  OneTapRun runIdea(StoryBrief brief, {required String language}) {
    final run = OneTapRun._(OneTapSession.idea());
    unawaited(_goIdea(run, brief, language: language));
    return run;
  }

  Future<void> _goIdea(OneTapRun run, StoryBrief brief,
      {required String language}) async {
    run._row(OneTapStep.choosing, null, OneTapState.running);
    final StoryRequestBuild build;
    try {
      build =
          await _writer.request(brief, language: language, withLibrary: true);
    } on Object {
      run._row(OneTapStep.choosing, null, OneTapState.failed);
      return run._end(const OneTapWriteFailed(OneTapWriteFailure.failed, null));
    }
    run._row(OneTapStep.choosing, null, OneTapState.done);
    if (run.session.stopping) return run._end(const OneTapStopped());
    run._row(OneTapStep.writing, null, OneTapState.running);
    final end = await _write(_idea(brief, language), build, null);
    await _finishWriting(run, end);
  }

  /// "Try again" after "One idea, one tap" failed to write: the same [brief], candidates chosen
  /// again.
  Future<OneTapEnd> writeIdea(StoryBrief brief,
      {required String language}) async {
    final StoryRequestBuild build;
    try {
      build =
          await _writer.request(brief, language: language, withLibrary: true);
    } on Object {
      return const OneTapWriteFailed(OneTapWriteFailure.failed, null);
    }
    return _write(_idea(brief, language), build, null);
  }

  /// What "One idea, one tap" writes: [brief] with the library, no pictures.
  static StoryToWrite _idea(StoryBrief brief, String language) => StoryToWrite(
      brief: brief,
      language: language,
      making: StoryMaking.idea,
      withLibrary: true);

  /// The end of the writing row: a story that arrives after "Stop" gets one more try to be
  /// stored; otherwise the row and the run end with [end].
  Future<void> _finishWriting(OneTapRun run, OneTapEnd end) async {
    if (run._ended) {
      // Stopped while writing: a story that arrived but wasn't stored gets one more try (it is
      // paid for; the family has moved on, so nothing else is shown).
      if (end case OneTapWriteFailed(:final story?)) {
        // Nothing else to do when it fails, as the maker after "Stop waiting".
        await _writer.saveAgain(story);
      }
      return;
    }
    if (end case OneTapDone(:final story)) {
      run._row(OneTapStep.writing, null, OneTapState.done,
          made: ResourceRef(ResourceKind.story, story.id.value));
    } else {
      run._row(OneTapStep.writing, null, OneTapState.failed);
    }
    run._end(end);
  }

  Future<void> _go(OneTapRun run, OneTapMaterial material,
      {required String prompt,
      required String language,
      required bool analyze,
      required bool withLibrary,
      required bool everyonePlays,
      required Set<FigureId> leftOut}) async {
    final pictures = material.pictures;
    final needs = material.needs;
    // The parts' share of what the parent agreed to: the bound per picture the gate's estimate
    // counted, for the pictures whose parts step runs. What one picture's actors don't use
    // goes to the next (plan mouths, Decision 5); unknown (the gate asked without a number):
    // no limit.
    final withParts = needs.where((n) => n.parts).length;
    final bound = analyze && withParts > 0
        ? await _find.partsBoundUsd(language: language)
        : null;
    var partsLeft = bound == null ? null : bound * withParts;
    for (final (i, drawing) in pictures.indexed) {
      final spent = await _findIn(run, i, drawing, needs[i],
          prompt: prompt,
          language: language,
          analyze: analyze,
          partsBudgetUsd: partsLeft);
      if (spent == null) return;
      if (partsLeft != null) {
        partsLeft = (partsLeft - spent).clamp(0, partsLeft);
      }
    }
    if (run.session.stopping) {
      return run._end(OneTapStopped(stageSet: run._stageSet));
    }
    var stageSet = material.stageSet;
    if (stageSet == null) {
      run._row(OneTapStep.stageSet, null, OneTapState.running);
      try {
        stageSet = await _stageSetOf(pictures);
      } on Object {
        run._row(OneTapStep.stageSet, null, OneTapState.failed);
        return run._end(const OneTapFailed());
      }
      run._stageSet = stageSet;
      run._row(OneTapStep.stageSet, null, OneTapState.done,
          made: ResourceRef(ResourceKind.stageSet, stageSet.id.value));
      if (run.session.stopping) {
        return run._end(OneTapStopped(stageSet: stageSet));
      }
    }
    run._row(OneTapStep.writing, null, OneTapState.running);
    final end = await write(stageSet, pictures,
        prompt: prompt,
        language: language,
        withLibrary: withLibrary,
        everyonePlays: everyonePlays,
        leftOut: leftOut);
    await _finishWriting(run, end);
  }

  /// The chain on picture [i], its actors' parts costing at most [partsBudgetUsd] (null: no
  /// limit), running only what the picture [needs]; what the parts cost, or null when the run
  /// ended there (stopped).
  Future<double?> _findIn(
      OneTapRun run, int i, Drawing drawing, OneTapPicture needs,
      {required String prompt,
      required String language,
      required bool analyze,
      required double? partsBudgetUsd}) async {
    if (run.session.stopping) {
      run._end(OneTapStopped(stageSet: run._stageSet));
      return null;
    }
    final FindFiguresRun finding;
    if (needs.cut) {
      finding = _find.run(drawing,
          analyze: analyze,
          look: needs.look,
          hint: prompt,
          language: language,
          partsBudgetUsd: partsBudgetUsd);
    } else if (needs.parts && analyze) {
      finding = _find.findParts(drawing,
          language: language, partsBudgetUsd: partsBudgetUsd);
    } else {
      // Everything is there already.
      return 0;
    }
    run._finding = finding;
    var spent = 0.0;
    // What a done row opens: the picture, whose page shows the look, the figures and their
    // parts.
    final made = ResourceRef(ResourceKind.drawing, drawing.id.value);
    void partsEnd(OneTapState state) {
      if (run.session.rowOf(OneTapStep.parts, i)?.state ==
          OneTapState.waiting) {
        run._row(OneTapStep.parts, i, state, made: made);
      }
    }

    await for (final event in finding.progress) {
      switch (event) {
        case Analysing():
          run._row(OneTapStep.looking, i, OneTapState.running);
        case Analysed():
          run._row(OneTapStep.looking, i, OneTapState.done, made: made);
        case AnalysisFailed():
          run._row(OneTapStep.looking, i, OneTapState.failedOn);
        case Cutting():
          run._row(OneTapStep.cutting, i, OneTapState.running);
        case FindingParts():
          run._row(OneTapStep.cutting, i, OneTapState.done, made: made);
          run._row(OneTapStep.parts, i, OneTapState.running);
        case PartsFound(:final partly, :final spentUsd):
          spent = spentUsd;
          run._row(OneTapStep.parts, i,
              partly ? OneTapState.partly : OneTapState.done,
              made: made);
        case FiguresSaved() || FiguresFound():
          run._row(OneTapStep.cutting, i, OneTapState.done, made: made);
          // No actor to ask for: nothing left to do.
          partsEnd(OneTapState.done);
        case FindFailed():
          // The picture stays a painted screen.
          if (run.session.rowOf(OneTapStep.cutting, i)?.state ==
              OneTapState.running) {
            run._row(OneTapStep.cutting, i, OneTapState.failedOn);
          }
          partsEnd(OneTapState.failedOn);
        case FindStopped():
          run._end(OneTapStopped(stageSet: run._stageSet));
          return null;
      }
    }
    run._finding = null;
    return spent;
  }

  /// One stage set from [pictures]: per picture its cut-outs taken out by the draft rule (the
  /// AI scan's for an analysed picture; for one the AI didn't see, the same rule on the
  /// device's default roles), its plate made (the whole picture when that fails), the screens
  /// joined by ways to the right, the first hinted title and setting; saved with its flat
  /// images. Throws when no plate or the store fails.
  Future<StageSet> _stageSetOf(List<Drawing> pictures) async {
    final choices = <PlateChoice>[];
    final hints = <DraftHint<FigureId>?>[];
    for (final picture in pictures) {
      final drawing = await _figures.drawing(picture.id) ?? picture;
      final cutOuts = await _figures.figures(drawing: drawing.id);
      final analysed = drawing.analysedAt != null;
      final description = analysed
          ? (await _figures.drawingMetadata(drawing.id))?.description
          : null;
      final hint = draftHintOf(
        // Taken out on the device's roles too: one tap leaves no step to choose them.
        analysed: true,
        cutOuts: [
          for (final f in cutOuts)
            (id: f.id, fixed: f.defaultRole == DefaultRole.fixed),
        ],
        title: description?.stageSetTitle,
        setting: description?.setting,
      )!;
      PlateChoice choice;
      try {
        choice = await _stageSets.choose(drawing, cutOuts, hint.takenOut);
      } on PlateNotMade {
        // The whole picture as the background, nobody taken out.
        choice = await _stageSets.choose(drawing, cutOuts, const {});
      }
      choices.add(choice);
      hints.add(hint);
    }
    final [draft] =
        _stageSets.draft(choices, hints: hints, now: _clock().toUtc());
    return (await _stageSets.save(draft)).stageSet;
  }

  /// Stores the story that was written but not stored ([OneTapWriteFailure.notSaved]) again,
  /// without asking the writer (it is paid for).
  Future<OneTapEnd> keep(OneTapWriteFailed failed) async {
    final story = failed.story;
    if (story == null) return failed;
    final stored = await _writer.saveAgain(story);
    return stored == null ? failed : OneTapDone(stored, failed.stageSet);
  }

  /// "Show anyway" (plan language-check; the screen asked the parent gate): stores the story the
  /// language check flagged after its second try ([AuthorUnsuitableAnswer.story]) as a draft,
  /// as any written story, without asking the writer again (it is paid for).
  Future<OneTapEnd> keepFlagged(OneTapWriteFailed failed) async {
    final toWrite = failed.toWrite;
    if (failed.problem case AuthorUnsuitableAnswer(story: final authored?)
        when toWrite != null) {
      return _ended(await _writer.keep(authored, toWrite, failed.request),
          toWrite, failed.request, failed.stageSet);
    }
    return failed;
  }

  /// Writes the story on [stageSet] (made from [pictures]; none for a stage set start) with
  /// [prompt] in [language] and stores it as a draft marked `made-from-picture` (and
  /// `with-library-things` with [withLibrary]: the library's candidates join the request).
  /// With [everyonePlays] the brief asks for every figure that can act or move but those in
  /// [leftOut] (ADR-0035). Also "Try again" after a failure.
  Future<OneTapEnd> write(StageSet stageSet, List<Drawing> pictures,
      {required String prompt,
      required String language,
      bool withLibrary = false,
      bool everyonePlays = false,
      Set<FigureId> leftOut = const {}}) async {
    final story = StoryToWrite.of(MakerInputs(
      stageSets: [stageSet.id],
      pictures: [for (final p in pictures) DrawingRef(p.id.value)],
      prompt: prompt,
      language: language,
      making: StoryMaking.picture,
      withLibrary: withLibrary,
      everyonePlays: everyonePlays,
      leftOut: [for (final id in leftOut) FigureRef(id.value)],
    ));
    final StoryRequestBuild build;
    try {
      build = await _writer.request(story.brief,
          language: language, withLibrary: withLibrary);
    } on Object {
      return OneTapWriteFailed(OneTapWriteFailure.failed, stageSet);
    }
    return _write(story, build, stageSet);
  }

  /// Writes [story] from [build] through [WriteStory] (stored as a draft) and says how it
  /// ended for the run on [stageSet].
  Future<OneTapEnd> _write(
      StoryToWrite story, StoryRequestBuild build, StageSet? stageSet) async {
    // Only the newest write is heard: a writer the family stopped waiting for goes on, and
    // its steps are not the next story's.
    final mine = ++_writes;
    if (build case StoryRequestReady(:final request)) onWriting?.call(request);
    final end = await _writer.write(story, request: Future.value(build),
        progress: (step) {
      if (mine == _writes) onWriteProgress?.call(step);
    });
    return _ended(
        end,
        story,
        switch (build) {
          StoryRequestReady(:final request) => request,
          _ => null,
        },
        stageSet);
  }

  /// How [end] of writing [story] with [request] ended for the run on [stageSet].
  static OneTapEnd _ended(WriteEnd end, StoryToWrite story,
      StoryRequest? request, StageSet? stageSet) {
    return switch (end) {
      Written(:final story, saved: true) => OneTapDone(story, stageSet),
      Written(:final story) =>
        OneTapWriteFailed(OneTapWriteFailure.notSaved, stageSet, story: story),
      WriteFailed(failure: WriteFailure.tooMuch) =>
        OneTapWriteFailed(OneTapWriteFailure.tooMuch, stageSet),
      WriteFailed(failure: WriteFailure.author, :final problem) =>
        OneTapWriteFailed(OneTapWriteFailure.author, stageSet,
            problem: problem, toWrite: story, request: request),
      // No caller stops waiting here: the run ends on "Stop" instead.
      WriteFailed() ||
      WrittenLate() =>
        OneTapWriteFailed(OneTapWriteFailure.failed, stageSet),
    };
  }
}
