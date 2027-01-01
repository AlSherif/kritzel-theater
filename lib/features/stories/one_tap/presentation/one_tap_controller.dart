// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show
        Drawing,
        DrawingId,
        Figure,
        FigureId,
        FindFigures,
        PaperCorners,
        StraightenOutcome;

import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceKind, ResourceRef;

import '../../library/library.dart' show StoryBrief;
import '../../maker/maker.dart' show PlaybillBrief;
import '../../playwright/playwright.dart' show WriteProgress;
import '../../script/script.dart' show ScriptLimits;
import '../../stage_sets/stage_sets.dart' show StageSet, StageSetLimits;
import '../../writing/writing.dart'
    show StoryMaking, StoryRequest, maxMakerPromptLength;
import '../domain/one_tap_session.dart';
import '../domain/one_tap_story_use_case.dart';

/// Where the one-tap screen is.
enum OneTapPhase {
  /// The prompt, the language and the photos.
  choosing,

  /// Photos are being straightened.
  straightening,

  /// The run: one row per step and picture.
  running,

  /// The run ended without a story to review ([OneTapController.end] says how).
  ended,
}

/// The session of the one-tap screen (plan one-tap-story, D9): the way ([making]: "One
/// picture, one tap" or "One idea, one tap", plan story-types-b-c), the family's [prompt] and
/// the story's [language], the library switch ([withLibrary], pictures only), the [pictures]
/// straightened so far (1 to [StageSetLimits.maxScreens]), the [run] and how it ended ([end]).
/// Started from saved pictures or a stage set ([from]; plan one-tap-from-anywhere) it reads
/// what is there ([material]): the tiles, the [players] the family may leave out
/// ([toggleLeftOut]) and "Everyone plays" ([everyonePlays]).
/// Only UI state: the rules are `writing/domain`'s ([OneTapStory], [OneTapSession]); the
/// screen asks for consent and the cost gate before [start] and [writeAgain].
class OneTapController extends ChangeNotifier {
  OneTapController(
      {required OneTapStory story,
      required FindFigures findFigures,
      required String language,
      this.making = StoryMaking.picture,
      bool withLibrary = false,
      bool? everyonePlays,
      OneTapStart? from})
      : _story = story,
        _find = findFigures,
        _language = language,
        _withLibrary = withLibrary,
        // On for a story from pictures or a stage set (owner, 2026-12-25); an idea has none.
        _everyonePlays = everyonePlays ?? making == StoryMaking.picture,
        _from = from {
    _story.onWriting = _onWriting;
    _story.onWriteProgress = _onWriteProgress;
    if (from != null) unawaited(_load(from));
  }

  // What the run starts from, when not from new photos.

  OneTapStart? _from;

  /// Saved pictures or a stage set the screen starts from; null: new photos (or an idea).
  OneTapStart? get from => _from;

  OneTapMaterial? _material;

  /// What [from] was read as; null while it is read, when it is gone ([gone]) and for new
  /// photos.
  OneTapMaterial? get material => _material;

  var _gone = false;

  /// What [from] names is no longer there.
  bool get gone => _gone;

  /// Whether what [from] names is being read.
  bool get loading => _from != null && _material == null && !_gone;

  var _loads = 0;

  Future<void> _load(OneTapStart from) async {
    final mine = ++_loads;
    _material = null;
    _gone = false;
    try {
      final material = await _story.material(from);
      if (_disposed || mine != _loads) return;
      _material = material;
      // Left out stays only for who is still there.
      _leftOut.retainAll({for (final f in material.players) f.id});
    } on Object {
      if (_disposed || mine != _loads) return;
      _gone = true;
    }
    _notify();
  }

  /// Reads again what the run starts from (a figure was renamed, put back or cut on its
  /// page); nothing to do for new photos and while a run goes on.
  Future<void> reload() async {
    final from = _from;
    if (from == null || _phase != OneTapPhase.choosing) return;
    final mine = ++_loads;
    try {
      final material = await _story.material(from);
      if (_disposed || mine != _loads) return;
      _material = material;
      _leftOut.retainAll({for (final f in material.players) f.id});
    } on Object {
      // Nothing is left to start from (deleted on its page): no run on what was read before.
      if (_disposed || mine != _loads) return;
      _material = null;
      _gone = true;
    }
    _notify();
  }

  /// "From my pictures": the run starts from the saved [pictures] instead of new photos.
  Future<void> usePictures(List<DrawingId> pictures) {
    final from = FromPictures(pictures);
    _from = from;
    _pictures.clear();
    _leftOut.clear();
    final load = _load(from);
    _notify();
    return load;
  }

  /// The stage set the run plays on, for a stage set start.
  StageSet? get stageSet => _material?.stageSet;

  /// The figures that are there already and can act or move, in the row's order.
  List<Figure> get players => _material?.players ?? const [];

  final _leftOut = <FigureId>{};

  /// The players the family left out.
  Set<FigureId> get leftOut => Set.unmodifiable(_leftOut);

  /// A tap on a player: left out, or taken back.
  void toggleLeftOut(FigureId figure) {
    if (!_leftOut.remove(figure)) _leftOut.add(figure);
    _notify();
  }

  bool _everyonePlays;

  /// "Everyone plays" (ADR-0035); never for an idea.
  bool get everyonePlays => !fromIdea && _everyonePlays;

  void setEveryonePlays(bool on) {
    _everyonePlays = on;
    _notify();
  }

  /// The players that are not left out, in the row's order.
  List<Figure> get playing => [
        for (final f in players)
          if (!_leftOut.contains(f.id)) f,
      ];

  /// With "Everyone plays" and more players than a story can cast: the ones that get a role
  /// (the first [ScriptLimits.maxCharacters] of [playing]); empty otherwise. The screen names
  /// them before sending (Decision 6).
  List<Figure> get castWhenTooMany {
    final playing = this.playing;
    return everyonePlays && playing.length > ScriptLimits.maxCharacters
        ? playing.take(ScriptLimits.maxCharacters).toList()
        : const [];
  }

  /// The pictures of the run: the saved ones, or the photos straightened so far.
  List<Drawing> get startPictures => _material?.pictures ?? pictures;

  /// What the run starts from, as the use case takes it; null when there is nothing yet.
  OneTapMaterial? get _starting {
    if (_from != null) return _material;
    return _pictures.isEmpty ? null : OneTapMaterial.newPhotos(_pictures);
  }

  /// The pictures the run works on while it goes on (straightening the photos counts); empty
  /// before, once it ended, failed or was stopped, and for an idea. "Try again" works on them
  /// again.
  Set<DrawingId> get workingOn =>
      _phase == OneTapPhase.running || _phase == OneTapPhase.straightening
          ? _starting?.worksOn ?? const {}
          : const {};

  /// How many pictures a run sends to the AI before the writing (a look, or its actors'
  /// crops for their parts): what the notice says and which consent the gate asks for.
  int get picturesSent =>
      _starting?.needs.where((n) => n.look || n.parts).length ?? 0;

  void _onWriting(StoryRequest request) {
    _writeSteps = const [];
    _playbill = PlaybillBrief.of(request);
    _notify();
  }

  /// A step of the story being written; a step that comes while none is (an earlier write
  /// the family stopped waiting for) is not this wait's.
  void _onWriteProgress(WriteProgress step) {
    if (_disposed || !writing) return;
    _writeSteps = [..._writeSteps, step];
    _notify();
  }

  /// The steps the writer's pipeline has done for the story being written, in the order they
  /// came (plan writer-pipeline, Decision 4); empty before its first step. The playbill shows
  /// them (plan playbill).
  List<WriteProgress> get writeSteps => _writeSteps;
  List<WriteProgress> _writeSteps = const [];

  /// What the playbill says of the story being written before the writer answers: the
  /// family's own material, once the request is read.
  PlaybillBrief get playbill => _playbill;
  PlaybillBrief _playbill = PlaybillBrief.none;

  /// Whether the story is being written now (the run's writing step, or "Try again"'s): the
  /// playbill shows.
  bool get writing =>
      _phase == OneTapPhase.running &&
      session?.rowOf(OneTapStep.writing)?.state == OneTapState.running;

  void _newWait() {
    _writeSteps = const [];
    _playbill = PlaybillBrief.none;
  }

  final OneTapStory _story;
  final FindFigures _find;

  /// [StoryMaking.picture] or [StoryMaking.idea].
  final StoryMaking making;

  bool get fromIdea => making == StoryMaking.idea;

  var _prompt = '';
  String get prompt => _prompt;

  bool _withLibrary;

  /// "The AI may add more from the library" ("One picture, one tap" only; the idea always
  /// takes from it).
  bool get withLibrary => fromIdea || _withLibrary;

  void setWithLibrary(bool on) {
    _withLibrary = on;
    _notify();
  }

  // The idea's brief, made once per prompt and language (an empty idea picks a story idea, the
  // same for the estimate and the run). The pending brief is kept, not the finished one: the
  // craft cards are read first, and two callers at once (the notice's estimate and the gate's)
  // must share one drawn idea.
  ({String prompt, String language, Future<StoryBrief> brief})? _idea;

  Future<StoryBrief> _ideaBrief() {
    final cached = _idea;
    if (cached != null &&
        cached.prompt == _prompt &&
        cached.language == _language) {
      return cached.brief;
    }
    final prompt = _prompt;
    final language = _language;
    final brief = _story.briefOfIdea(prompt, language: language);
    _idea = (prompt: prompt, language: language, brief: brief);
    return brief;
  }

  String _language;
  String get language => _language;

  final _pictures = <Drawing>[];
  List<Drawing> get pictures => List.unmodifiable(_pictures);

  /// Whether another picture may be added.
  bool get canAddPicture => _pictures.length < StageSetLimits.maxScreens;

  var _phase = OneTapPhase.choosing;
  OneTapPhase get phase => _phase;

  OneTapRun? _run;
  OneTapRun? get run => _run;
  StreamSubscription<OneTapSession>? _updates;

  OneTapEnd? _end;

  /// How the last run (or "Try again") ended.
  OneTapEnd? get end => _end;

  var _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_story.onWriting == _onWriting) _story.onWriting = null;
    if (_story.onWriteProgress == _onWriteProgress) {
      _story.onWriteProgress = null;
    }
    unawaited(_updates?.cancel());
    super.dispose();
  }

  void setPrompt(String prompt) {
    _prompt = prompt.runes.length <= maxMakerPromptLength
        ? prompt
        : String.fromCharCodes(prompt.runes.take(maxMakerPromptLength));
    _notify();
  }

  void setLanguage(String language) {
    _language = language;
    _notify();
  }

  /// Straightening shows; [busy] false goes back to choosing.
  void straightening(bool busy) {
    _phase = busy ? OneTapPhase.straightening : OneTapPhase.choosing;
    _notify();
  }

  /// Straightens a photo (its [bytes], read by the screen) and stores it as a drawing; with
  /// [corners] the family's from the crop step.
  Future<StraightenOutcome?> straighten(Uint8List bytes,
          {PaperCorners? corners}) =>
      _find.straighten(bytes, corners: corners);

  /// Adds a straightened picture (ignored past the limit).
  void addPicture(Drawing drawing) {
    if (!canAddPicture) return;
    _pictures.add(drawing);
    _notify();
  }

  /// Takes the pictures away (they stay in the library) to start again with new photos.
  void clearPictures() {
    _pictures.clear();
    _loads++;
    _from = null;
    _material = null;
    _gone = false;
    _leftOut.clear();
    _end = null;
    _again = null;
    _phase = OneTapPhase.choosing;
    _notify();
  }

  /// What one tap may cost at most (every scan and the writer; for an idea the writer's
  /// request as the library offers it now).
  Future<double?> estimate() async {
    if (fromIdea) {
      final language = _language;
      try {
        return (await _story.ideaRequest(await _ideaBrief(),
                language: language))
            .costUsd;
      } on Object {
        return null;
      }
    }
    final material = _starting;
    return material == null
        ? null
        : _story.estimate(material,
            prompt: _prompt, language: _language, everyonePlays: everyonePlays);
  }

  /// Whether "Make the story" can start: there is something to start from.
  bool get canStart => fromIdea || _starting != null;

  /// Runs the one-tap story on the pictures (or the idea); completes with its end.
  Future<OneTapEnd> start({bool analyze = true}) async {
    final OneTapRun run;
    _newWait();
    if (fromIdea) {
      // The idea's brief may wait for the craft cards: the run counts as running from here
      // on, so a second tap or a way back can't slip in before it starts.
      final language = _language;
      final brief = _ideaBrief();
      _run = null;
      _end = null;
      _again = null;
      _phase = OneTapPhase.running;
      _notify();
      final idea = await brief;
      if (_disposed) return const OneTapStopped();
      run = _run = _story.runIdea(idea, language: language);
    } else {
      run = _run = _story.start(_starting!,
          prompt: _prompt,
          language: _language,
          analyze: analyze,
          withLibrary: withLibrary,
          everyonePlays: everyonePlays,
          leftOut: leftOut);
    }
    _end = null;
    _again = null;
    _phase = OneTapPhase.running;
    await _updates?.cancel();
    _updates = run.updates.listen((_) => _notify());
    _notify();
    return _ended(await run.done);
  }

  /// "Stop": the run ends after its running step.
  void stop() => _run?.stop();

  /// "Stop" shows only while the run itself is running (not while writing again).
  bool get canStop =>
      _phase == OneTapPhase.running &&
      _again == null &&
      (_run?.session.canStop ?? false);

  OneTapSession? _again;

  /// The rows to show: the run's, with the writing row of "Try again".
  OneTapSession? get session => _again ?? _run?.session;

  /// Whether "Try again" needs the writer (and so the cost gate): not when only storing the
  /// written story failed.
  bool get againNeedsWriter => switch (_end) {
        final OneTapWriteFailed end => againNeedsWriterFor(end),
        _ => true,
      };

  /// "Try again" after the writer failed: writes on the same stage set; after a story that
  /// wasn't stored, stores it again without the writer.
  Future<OneTapEnd?> writeAgain() async {
    final end = _end;
    final run = _run;
    if (end is! OneTapWriteFailed || _phase == OneTapPhase.running) {
      return null;
    }
    _end = null;
    _phase = OneTapPhase.running;
    _newWait();
    _again =
        run?.session.withRow(OneTapStep.writing, null, OneTapState.running);
    _notify();
    final stageSet = end.stageSet;
    final language = _language;
    final next = !againNeedsWriterFor(end)
        ? await _story.keep(end)
        : stageSet == null
            ? await _story.writeIdea(await _ideaBrief(), language: language)
            : await _story.write(stageSet, List.of(startPictures),
                prompt: _prompt,
                language: _language,
                withLibrary: withLibrary,
                everyonePlays: everyonePlays,
                leftOut: leftOut);
    _again = _wrote(_again, next);
    return _ended(next);
  }

  /// [session]'s writing row as [end] leaves it: done with its story, or failed.
  static OneTapSession? _wrote(OneTapSession? session, OneTapEnd end) =>
      switch (end) {
        OneTapDone(:final story) => session?.withRow(
            OneTapStep.writing, null, OneTapState.done,
            made: ResourceRef(ResourceKind.story, story.id.value)),
        _ => session?.withRow(OneTapStep.writing, null, OneTapState.failed),
      };

  /// "Show anyway" after the language check flagged the story (the screen asked the parent
  /// gate): the kept story is stored as a draft, no new request.
  Future<OneTapEnd?> showAnyway() async {
    final end = _end;
    if (end is! OneTapWriteFailed || _phase == OneTapPhase.running) {
      return null;
    }
    _end = null;
    _phase = OneTapPhase.running;
    _newWait();
    _again =
        _run?.session.withRow(OneTapStep.writing, null, OneTapState.running);
    _notify();
    final next = await _story.keepFlagged(end);
    _again = _wrote(_again, next);
    return _ended(next);
  }

  static bool againNeedsWriterFor(OneTapWriteFailed end) =>
      !(end.failure == OneTapWriteFailure.notSaved && end.story != null);

  OneTapEnd _ended(OneTapEnd end) {
    _end = end;
    _phase = OneTapPhase.ended;
    _notify();
    return end;
  }
}
