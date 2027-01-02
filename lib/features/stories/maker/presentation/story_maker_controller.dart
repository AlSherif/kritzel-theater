// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show AiProblem;
import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../../library/library.dart';
import '../../playwright/playwright.dart' show WriteProgress;
import '../../script/script.dart';
import '../../stage_sets/stage_sets.dart';
import '../../translation/translation.dart';
import '../../writing/writing.dart';
import 'playbill_controller.dart';

/// Why the session can't go on as asked (shown with a friendly message, Decision 7).
sealed class MakerProblem {
  const MakerProblem();
}

/// The chosen stage sets and figures don't fit one request: the family picks fewer.
final class MakerTooMuch extends MakerProblem {
  const MakerTooMuch();
}

/// The AI request failed ([problem], with the free models' reset time).
final class MakerAiFailed extends MakerProblem {
  const MakerAiFailed(this.problem, {this.dailyLimitResetsAt});

  final AiProblem problem;
  final DateTime? dailyLimitResetsAt;
}

/// The story didn't come out right after the repair round.
final class MakerInvalid extends MakerProblem {
  const MakerInvalid();
}

/// The family's own [lost] lines are not in the story, or its [misgiven] ones are said by
/// somebody they were not given to (ADR-0044); [story] is the valid story as it is, which the
/// family may keep (never dropped: it was paid for).
final class MakerOwnLinesLost extends MakerProblem {
  const MakerOwnLinesLost(this.lost, this.story, {this.misgiven = const []});

  final List<OwnLine> lost;
  final List<OwnLine> misgiven;
  final AuthoredStory? story;
}

/// The request held words not suitable for the [audience] (plan language-check): nothing was
/// sent; [findings] name each place (a writer's `SentTextKind`, or `ai_access`'s extra rules or
/// unlabelled text) and its words.
final class MakerUnsuitableRequest extends MakerProblem {
  const MakerUnsuitableRequest(this.findings, this.audience);

  final List<FlaggedText> findings;
  final String audience;
}

/// The AI's answer still held words not suitable for the [audience] after its second try
/// ([words]); [story] (a written story or a change round's answer) or [texts] (a translation)
/// is kept for a parent who chooses to see it (paid for, never dropped); [misgiven] are the
/// family's own lines the story gives to somebody else.
final class MakerUnsuitableAnswer extends MakerProblem {
  const MakerUnsuitableAnswer(this.words, this.audience,
      {this.story, this.texts, this.misgiven = const []});

  final List<String> words;
  final String audience;
  final AuthoredStory? story;
  final TranslatedTexts? texts;
  final List<OwnLine> misgiven;
}

/// The draft couldn't be stored (it stays in this session).
final class MakerNotSaved extends MakerProblem {
  const MakerNotSaved();
}

/// Something else went wrong (the libraries couldn't be read).
final class MakerFailed extends MakerProblem {
  const MakerFailed();
}

/// The session of "Make a story" and its review (plan prompt-screen, T1): the family's
/// [inputs], the [story] the writer wrote (stored at once as a draft, Decision 5), its
/// [outline], the painted figures it casts that still wait for the family's answer
/// ([toAsk]), the change requests typed so far, whether the writer is [busy] and the last
/// [problem]. It keeps only the screen state: the process (the request, the writer, the
/// story's drawings, the draft and its store, the change round) is [WriteStory]'s (review E2),
/// the pure rules are `writing/domain`'s (`story_session.dart`); the screens ask for consent
/// and the cost gate before calling [write] or [sendChanges].
class StoryMakerController extends ChangeNotifier {
  StoryMakerController({
    required WriteStory writer,
    required StoryLibrary library,
    required StageSetLibrary stageSets,
    required MakerInputs inputs,
  })  : _writer = writer,
        _library = library,
        _stageSets = stageSets,
        _inputs = inputs;

  final WriteStory _writer;
  final StoryLibrary _library;
  final StageSetLibrary _stageSets;

  MakerInputs _inputs;
  MakerInputs get inputs => _inputs;

  Story? _story;

  /// The draft (or a story reopened in the review); null before anything was written.
  Story? get story => _story;

  List<OutlineEntry> _outline = const [];

  /// The written story's outline; empty for a story reopened from the library (the outline is
  /// the writer's answer, not part of the story).
  List<OutlineEntry> get outline => _outline;

  List<BackgroundFigure> _toAsk = const [];

  /// The painted figures the story casts that the family hasn't answered for yet.
  List<BackgroundFigure> get toAsk => _toAsk;

  final _keepInBackground = <String>[];

  /// The painted figures the family keeps in the background: sent with the next change round.
  List<String> get keptInBackground => List.unmodifiable(_keepInBackground);

  final _sceneChanges = <String, String>{};
  var _wholeChange = '';

  /// What the family wants changed in scene [scene] so far.
  String sceneChange(String scene) => _sceneChanges[scene] ?? '';
  String get wholeChange => _wholeChange;

  var _busy = false;
  bool get busy => _busy;

  /// The steps the writer's pipeline has done while a story is being written, in the order
  /// they came (plan writer-pipeline, Decision 4); empty before its first step, for a writer
  /// without steps and when nothing is written. The playbill shows them (plan playbill).
  List<WriteProgress> get writeSteps => _busy ? _writeSteps : const [];
  List<WriteProgress> _writeSteps = const [];

  /// What the playbill says of the story being written before the writer answers: the
  /// family's own material, once the request is read.
  PlaybillBrief get playbill => _busy ? _playbill : PlaybillBrief.none;
  PlaybillBrief _playbill = PlaybillBrief.none;

  /// Whether a change round that changes the story itself is being sent: its wait shows the
  /// title the story has. One that only restages it (no spoken word changes) shows no text of
  /// the story.
  bool get changingStory => _busy && _changingStory;
  var _changingStory = false;

  MakerProblem? _problem;
  MakerProblem? get problem => _problem;

  var _disposed = false;

  /// Each send's number: a send the family stopped waiting for keeps its story quietly.
  var _generation = 0;

  ({String key, Future<StoryRequestBuild> build})? _request;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void update(MakerInputs inputs) {
    _inputs = inputs;
    _problem = null;
    _notify();
  }

  void clearProblem() {
    _problem = null;
    _notify();
  }

  /// The request for the current inputs (or, in the review, for the story's brief and what its
  /// script uses), with the library's candidates while the switch is on (plan
  /// story-types-b-c); built once per brief.
  Future<StoryRequestBuild> request() {
    final story = _story;
    final brief = story?.brief ?? briefOf(_inputs);
    final language = story?.language ?? _inputs.language;
    final script = story == null ? null : _scriptOf(story);
    final withLibrary = _inputs.withLibrary;
    final key = [
      _keyOf(brief, language),
      withLibrary,
      if (script != null) _usesKey(script),
    ].join('\u0003');
    final cached = _request;
    if (cached != null && cached.key == key) return cached.build;
    final build = _writer.request(brief,
        language: language, withLibrary: withLibrary, script: script);
    _request = (key: key, build: build);
    // A failed build is built again next time.
    build.then<void>((_) {}, onError: (Object _) {
      if (_request?.key == key) _request = null;
    });
    return build;
  }

  static String _keyOf(StoryBrief b, String language) => [
        language,
        b.prompt,
        for (final line in b.ownLines)
          [
            line.speaker.kind,
            for (final f in line.speaker.figures) '${f.ref?.id}/${f.name}',
            line.text,
          ].join('\u0001'),
        b.tone,
        b.genre,
        b.seed,
        b.stageSets.map((s) => s.value).join(','),
        b.figures.map((f) => f.id).join(','),
        b.everyonePlays,
        b.leftOut.map((f) => f.id).join(','),
      ].join('\u0002');

  static String _usesKey(StoryScript script) {
    final uses = scriptUses(script);
    return [
      ...[for (final f in uses.figures) f.id]..sort(),
      '|',
      ...[for (final s in uses.screens) s.id]..sort(),
    ].join(',');
  }

  /// What one tap on "Write" may cost at most; null when unknown (or too much material).
  Future<double?> estimateWrite() async {
    try {
      return switch (await request()) {
        StoryRequestReady(:final request) => await _writer.estimateUsd(request),
        StoryRequestTooMuch() => null,
      };
    } on Object {
      return null;
    }
  }

  /// What one change round with the typed changes may cost at most; null when unknown.
  Future<double?> estimateChange() async {
    final story = _story;
    if (story == null) return null;
    try {
      return switch (await request()) {
        StoryRequestReady(:final request) => await _writer.estimateUsd(request,
            changing: _scriptOf(story), changes: _changes(story)),
        StoryRequestTooMuch() => null,
      };
    } on Object {
      return null;
    }
  }

  /// Whether the inputs fit one request: the maker asks before the send (and before the
  /// consent), so nothing is asked for that can't be sent; when they don't, [problem] says so.
  Future<bool> fits() async {
    final bool fits;
    try {
      fits = await request() is StoryRequestReady;
    } on Object {
      // Read again (and reported) by the write itself.
      return true;
    }
    if (!fits) {
      _problem = const MakerTooMuch();
      _notify();
    }
    return fits;
  }

  /// Writes the story (Decision 3) through [WriteStory]: the request, the writer, then the
  /// draft stored at once (Decision 5). True when a story was written (also when only storing
  /// it failed: it stays in the session, and [problem] says so).
  Future<bool> write() async {
    if (_busy) return false;
    final generation = ++_generation;
    _problem = null;
    _busy = true;
    _writeSteps = const [];
    _playbill = PlaybillBrief.none;
    _changingStory = false;
    _notify();
    final build = Future.sync(request);
    unawaited(build.then<void>((build) {
      if (generation != _generation || !_busy) return;
      if (build case StoryRequestReady(:final request)) {
        _playbill = PlaybillBrief.of(request);
        _notify();
      }
    }, onError: (Object _) {
      // Reported by the write itself.
    }));
    final end = await _writer.write(StoryToWrite.of(_inputs),
        request: build,
        waiting: () => generation == _generation,
        progress: (step) {
          if (generation != _generation || _disposed) return;
          _writeSteps = [..._writeSteps, step];
          _notify();
        });
    return switch (end) {
      Written() => _show(end),
      WrittenLate() => false,
      WriteFailed(:final failure, :final problem) =>
        _fail(generation, _problemOf(failure, problem)),
    };
  }

  /// Keeps the story without the family's lost lines (they were told which): a written story
  /// is stored as a draft like any other; a change round's result replaces the reviewed story.
  Future<bool> keepWithoutLostLines() async {
    final problem = _problem;
    if (_busy || problem is! MakerOwnLinesLost || problem.story == null) {
      return false;
    }
    return _keep(problem.story!);
  }

  /// "Show anyway" (plan language-check, Decision 4; the screen asked the parent gate): keeps
  /// the story the language check flagged after its second try, as [keepWithoutLostLines] keeps
  /// one (paid for, never dropped).
  Future<bool> keepFlagged() async {
    final problem = _problem;
    if (_busy || problem is! MakerUnsuitableAnswer || problem.story == null) {
      return false;
    }
    return _keep(problem.story!);
  }

  /// The request is read again on the next send (a fix changed a figure, a stage set or a
  /// story the request describes).
  void forgetRequest() => _request = null;

  Future<bool> _keep(AuthoredStory authored) async {
    _problem = null;
    _busy = true;
    _writeSteps = const [];
    _playbill = PlaybillBrief.none;
    _changingStory = false;
    _notify();
    StoryRequest? request;
    try {
      if (await this.request() case StoryRequestReady(request: final ready)) {
        request = ready;
      }
    } on Object {
      request = null;
    }
    final current = _story;
    if (current != null) {
      return _applied(await _writer.applyChange(current, authored, request));
    }
    final generation = ++_generation;
    final end = await _writer.keep(authored, StoryToWrite.of(_inputs), request,
        waiting: () => generation == _generation);
    return end is Written && _show(end);
  }

  /// [written] (stored as a draft, or not stored: [problem] says so) becomes the session's
  /// story.
  bool _show(Written written) {
    _story = written.story;
    _outline = written.authored.outline;
    _toAsk = written.authored.takenFromBackground;
    _keepInBackground.clear();
    _sceneChanges.clear();
    _wholeChange = '';
    _saved(written.saved);
    _busy = false;
    _notify();
    return true;
  }

  bool _fail(int generation, MakerProblem problem) {
    if (generation != _generation) return false;
    _busy = false;
    _problem = problem;
    _notify();
    return false;
  }

  static MakerProblem _problemOf(
          WriteFailure failure, AuthorProblem? problem) =>
      switch (failure) {
        WriteFailure.tooMuch => const MakerTooMuch(),
        WriteFailure.author => makerProblemOf(problem!),
        WriteFailure.failed => const MakerFailed(),
      };

  /// Stops waiting for the writer: the session goes back to the inputs. A story that still
  /// arrives is stored as a draft (it is paid for; owner: never drop AI output).
  void cancel() {
    if (!_busy) return;
    _generation++;
    _busy = false;
    _notify();
  }

  /// Opens [story] in the review where the family left it (a draft, or a new version just
  /// made): its inputs from its brief; the painted figures it casts are asked for once its
  /// request is read.
  Future<void> open(Story story) async {
    _story = story;
    _outline = const [];
    _toAsk = const [];
    _keepInBackground.clear();
    _sceneChanges.clear();
    _wholeChange = '';
    _problem = null;
    _inputs = MakerInputs.ofBrief(story.brief ?? StoryBrief(),
        language: story.language, sources: story.sources, marks: story.marks);
    _notify();
    if (story.brief == null) return;
    try {
      if (await request() case StoryRequestReady(:final request)) {
        if (!identical(_story, story)) return;
        _toAsk = figuresTakenFromBackground(_scriptOf(story), request);
        _notify();
      }
    } on Object {
      // Nothing to ask: the change round says so when it can't read the request.
    }
  }

  /// Whether a change round is possible: the story has a brief to write from.
  bool get canChange => _story?.brief != null;

  void setSceneChange(String scene, String text) {
    _sceneChanges[scene] = text;
    _notify();
  }

  void setWholeChange(String text) {
    _wholeChange = text;
    _notify();
  }

  /// Whether the family asked for any change (or keeps a painted figure in the background).
  bool get hasChanges {
    final story = _story;
    return story != null && _changes(story).isNotEmpty;
  }

  List<ChangeRequest> _changes(Story story) => [
        ...changeRequestsOf(_sceneChanges, _wholeChange,
            [for (final s in _scriptOf(story).scenes) s.id]),
        for (final name in _keepInBackground)
          ChangeRequest(null, keepInBackgroundRequest(name)),
      ];

  static StoryScript _scriptOf(Story story) => switch (story.content) {
        ScriptedStory(:final script) => script,
      };

  /// The change round (Decision 4) through [WriteStory]: every change typed, sent as one round;
  /// the untouched scenes stay as they are. The draft is stored again. True when the story
  /// changed.
  Future<bool> sendChanges() async {
    final story = _story;
    if (_busy || story == null) return false;
    final changes = _changes(story);
    if (changes.isEmpty) return false;
    final generation = ++_generation;
    _problem = null;
    _busy = true;
    _writeSteps = const [];
    _playbill = PlaybillBrief.none;
    _changingStory = !isStagingChange(changes);
    _notify();
    final end = await _writer.change(story, changes,
        request: Future.sync(request),
        waiting: () => generation == _generation);
    return switch (end) {
      Changed() => _applied(end),
      ChangedLate(:final authored, :final request) =>
        _changedWhileAway(story, authored, request),
      ChangeFailed(:final failure, :final problem) =>
        _fail(generation, _problemOf(failure, problem)),
    };
  }

  /// A change round the family stopped waiting for still arrived (it was paid for): it
  /// replaces the story the review shows, as it is now (a rename meanwhile is kept), or, when
  /// the session moved on to another story, the stored one quietly.
  Future<bool> _changedWhileAway(
      Story asked, AuthoredStory authored, StoryRequest request) async {
    final current = _story;
    if (current != null && current.id == asked.id && !_busy) {
      final renamed = current.title != asked.title;
      // Shown first, then stored, so a send started meanwhile works on the changed story.
      final changed = await _writer.changedStory(current, authored, request,
          keepTitle: renamed);
      _applied(Changed(changed, authored, saved: true));
      await _save(changed);
      _notify();
      return true;
    }
    // The family has moved on: stored quietly (a failed store is ignored).
    await _writer.applyChange(asked, authored, request);
    return false;
  }

  /// [changed] (a change round's answer applied and stored, or not stored: [problem] says so)
  /// replaces the reviewed story; the typed changes are done.
  bool _applied(Changed changed) {
    _story = changed.story;
    if (changed.authored.outline.isNotEmpty) {
      _outline = changed.authored.outline;
    }
    _toAsk = changed.authored.takenFromBackground;
    _keepInBackground.clear();
    _sceneChanges.clear();
    _wholeChange = '';
    _saved(changed.saved);
    _busy = false;
    _notify();
    return true;
  }

  /// The family's answer for the painted figure [figure] (Decision 4): [takeOut] makes it an
  /// actor in its stage set (stored now); otherwise the next change round keeps it in the
  /// background, by [name].
  Future<void> answerBackground(BackgroundFigure figure,
      {required bool takeOut, required String name}) async {
    _toAsk = [
      for (final f in _toAsk)
        if (f != figure) f
    ];
    _notify();
    if (!takeOut) {
      if (!_keepInBackground.contains(name)) _keepInBackground.add(name);
      _notify();
      return;
    }
    try {
      final set = await _stageSets.stageSet(figure.stageSet);
      if (set == null) return;
      await _stageSets
          .save(takenOutOfBackground(set, figure.screen, figure.placed));
      // The request describes the stage set as it is now.
      _request = null;
    } on Object {
      _problem = const MakerNotSaved();
      _notify();
    }
  }

  /// Renames the story (stored at once).
  Future<void> rename(String title) async {
    final story = _story;
    if (story == null || title.trim() == story.title) return;
    final renamed = storyWith(story, title: title.trim());
    _story = renamed;
    _notify();
    await _save(renamed);
    _notify();
  }

  /// "Done" (Decision 5): the draft becomes a normal story. True when stored.
  Future<bool> done() async {
    final story = _story;
    if (story == null) return false;
    final finished = finishedOf(story);
    final saved = await _save(finished);
    if (saved) _story = finished;
    _notify();
    return saved;
  }

  /// "Throw away this draft" (Decision 6): deletes it. True when gone.
  Future<bool> throwAway() async {
    final story = _story;
    if (story == null) return false;
    try {
      await _library.delete(story.id);
      return true;
    } on Object {
      _problem = const MakerFailed();
      _notify();
      return false;
    }
  }

  /// "Make a new story from this" (Decision 12): a new draft based on the story, stored at
  /// once; null when it couldn't be stored.
  Future<Story?> newVersion() async {
    final story = _story;
    if (story == null) return null;
    return _writer.newVersion(story);
  }

  Future<bool> _save(Story story) async {
    try {
      final stored = await _library.save(story);
      if (identical(_story, story)) _story = stored;
      _saved(true);
      return true;
    } on Object {
      _saved(false);
      return false;
    }
  }

  /// Whether the session's story is stored: a failed store is the problem until the next
  /// store succeeds.
  void _saved(bool saved) {
    if (!saved) {
      _problem = const MakerNotSaved();
    } else if (_problem is MakerNotSaved) {
      _problem = null;
    }
  }
}

/// The problem the writing screens show for the writer's [problem].
MakerProblem makerProblemOf(AuthorProblem problem) => switch (problem) {
      AuthorAiFailed(problem: final p, :final dailyLimitResetsAt) =>
        MakerAiFailed(AiProblem.values.byName(p.name),
            dailyLimitResetsAt: dailyLimitResetsAt),
      AuthorInvalid() => const MakerInvalid(),
      AuthorOwnLinesLost(:final lost, :final misgiven, :final story) =>
        MakerOwnLinesLost(lost, story, misgiven: misgiven),
      AuthorUnsuitableRequest(:final findings, :final audience) =>
        MakerUnsuitableRequest(findings, audience),
      AuthorUnsuitableAnswer(
        :final words,
        :final audience,
        :final story,
        :final misgiven
      ) =>
        MakerUnsuitableAnswer(words, audience,
            story: story, misgiven: misgiven),
    };
