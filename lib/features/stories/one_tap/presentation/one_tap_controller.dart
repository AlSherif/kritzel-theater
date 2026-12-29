// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show Drawing, FindFigures, PaperCorners, StraightenOutcome;

import '../../library/library.dart' show StoryBrief;
import '../../maker/maker.dart' show PlaybillBrief;
import '../../playwright/playwright.dart' show WriteProgress;
import '../../stage_sets/stage_sets.dart' show StageSetLimits;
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
/// Only UI state: the rules are `writing/domain`'s ([OneTapStory], [OneTapSession]); the
/// screen asks for consent and the cost gate before [start] and [writeAgain].
class OneTapController extends ChangeNotifier {
  OneTapController(
      {required OneTapStory story,
      required FindFigures findFigures,
      required String language,
      this.making = StoryMaking.picture,
      bool withLibrary = false})
      : _story = story,
        _find = findFigures,
        _language = language,
        _withLibrary = withLibrary {
    _story.onWriting = _onWriting;
    _story.onWriteProgress = _onWriteProgress;
  }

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

  /// Takes the pictures away (they stay in the library) to start again.
  void clearPictures() {
    _pictures.clear();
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
    return _pictures.isEmpty
        ? null
        : _story.estimateUsd(_pictures, prompt: _prompt, language: _language);
  }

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
      run = _run = _story.run(List.of(_pictures),
          prompt: _prompt,
          language: _language,
          analyze: analyze,
          withLibrary: withLibrary);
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
            : await _story.write(stageSet, List.of(_pictures),
                prompt: _prompt, language: _language, withLibrary: withLibrary);
    _again = _again?.withRow(OneTapStep.writing, null,
        next is OneTapDone ? OneTapState.done : OneTapState.failed);
    return _ended(next);
  }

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
    _again = _again?.withRow(OneTapStep.writing, null,
        next is OneTapDone ? OneTapState.done : OneTapState.failed);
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
