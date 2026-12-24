// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/resources/resources.dart'
    show SystemMark;

import '../../ai_wishes/ai_wishes_model.dart' show AiWishLog;
import '../../library/library.dart'
    show
        ScriptedStory,
        Story,
        StoryBrief,
        StoryId,
        StoryLibrary,
        StoryMarks,
        newStoryId;
import '../../script/script.dart' show DrawingRef, StoryScript;
import 'script_author.dart';
import 'story_making.dart';
import 'story_request.dart';
import 'story_request_source.dart';
import 'story_session.dart';

/// What is to be written: the [brief] in [language], the [pictures] the story is made from
/// (the base of its `sources`), the way it is made ([making]: its mark), whether the writer may
/// add more from the library ([withLibrary]) and the [kept] marks of the story it is written
/// again from ([StoryMarks.keptBy]).
final class StoryToWrite {
  StoryToWrite({
    required this.brief,
    required this.language,
    List<DrawingRef> pictures = const [],
    this.making = StoryMaking.picks,
    this.withLibrary = false,
    Iterable<SystemMark> kept = const [],
  })  : pictures = List.unmodifiable(pictures),
        kept = List.unmodifiable(kept);

  /// What the maker's [inputs] ask for ([briefOf]).
  factory StoryToWrite.of(MakerInputs inputs) => StoryToWrite(
        brief: briefOf(inputs),
        language: inputs.language,
        pictures: inputs.pictures,
        making: inputs.making,
        withLibrary: inputs.withLibrary,
        kept: inputs.keptMarks,
      );

  final StoryBrief brief;
  final String language;
  final List<DrawingRef> pictures;
  final StoryMaking making;
  final bool withLibrary;
  final List<SystemMark> kept;
}

/// Why writing (or a change round) failed.
enum WriteFailure {
  /// The chosen stage sets and figures don't fit one request.
  tooMuch,

  /// The writer failed ([WriteFailed.problem] says how).
  author,

  /// The libraries couldn't be read, or something else went wrong.
  failed,
}

/// How a write ended.
sealed class WriteEnd {
  const WriteEnd();
}

/// The story was written; [story] is the stored draft, or with [saved] false the draft that
/// couldn't be stored (it is paid for: the caller keeps it).
final class Written extends WriteEnd {
  const Written(this.story, this.authored, {required this.saved});

  final Story story;
  final AuthoredStory authored;
  final bool saved;
}

/// The caller stopped waiting before the story arrived: it was stored quietly as a draft (a
/// failed store is ignored: the family has moved on).
final class WrittenLate extends WriteEnd {
  const WrittenLate();
}

/// Writing failed; [problem] is the writer's for [WriteFailure.author].
final class WriteFailed extends WriteEnd {
  const WriteFailed(this.failure, {this.problem});

  final WriteFailure failure;
  final AuthorProblem? problem;
}

/// How a change round ended.
sealed class ChangeEnd {
  const ChangeEnd();
}

/// The change round's answer replaced the story's title and script: [story] is stored, or with
/// [saved] false the changed story that couldn't be stored.
final class Changed extends ChangeEnd {
  const Changed(this.story, this.authored, {required this.saved});

  final Story story;
  final AuthoredStory authored;
  final bool saved;
}

/// The caller stopped waiting before the change round's answer ([authored], for [request])
/// arrived: where it lands depends on what the caller shows now ([WriteStory.applyChange]).
final class ChangedLate extends ChangeEnd {
  const ChangedLate(this.authored, this.request);

  final AuthoredStory authored;
  final StoryRequest request;
}

/// The change round failed; [problem] is the writer's for [WriteFailure.author].
final class ChangeFailed extends ChangeEnd {
  const ChangeFailed(this.failure, {this.problem});

  final WriteFailure failure;
  final AuthorProblem? problem;
}

/// "Write a story" (review E2; ADR-0002 amendment): the one write path the maker and the
/// one-tap ways share. It builds the writer's request from a brief ([request]), asks the writer
/// ([write], [change]), collects the story's drawings by one rule (the pictures, the drawings
/// behind the brief's stage sets, and those of the library's candidates the story uses), makes
/// the draft ([draftOf]) and stores it at once; a story that arrives after the caller stopped
/// waiting is kept as a draft (it is paid for; owner: never drop AI output). Callers ask for
/// consent and the cost gate before a send. Each story the writer returns ([write], [change],
/// also one without the family's lost lines or one that arrives late) has what its AI asked for
/// counted in [AiWishLog] (plan ai-wishes-and-test-stories); a failing log never fails a write.
final class WriteStory {
  WriteStory({
    required StoryRequestSource material,
    required ScriptAuthor author,
    required StoryLibrary library,
    DateTime Function() clock = DateTime.now,
    String Function() newId = newStoryId,
    AiWishLog wishes = AiWishLog.none,
  })  : _material = material,
        _author = author,
        _library = library,
        _clock = clock,
        _newId = newId,
        _wishes = wishes;

  final StoryRequestSource _material;
  final ScriptAuthor _author;
  final StoryLibrary _library;
  final DateTime Function() _clock;
  final String Function() _newId;
  final AiWishLog _wishes;

  /// Counts what [authored]'s AI asked for, in the background; never fails.
  void _recordWishes(AuthoredStory authored) {
    if (authored.asked.isEmpty) return;
    unawaited(Future.sync(() => _wishes.record(authored.asked))
        .then<void>((_) {}, onError: (Object _) {}));
  }

  /// The writer's request for [brief] in [language]; [withLibrary] adds the library's
  /// candidates; with [script], what that story uses joins the brief's.
  Future<StoryRequestBuild> request(StoryBrief brief,
          {required String language,
          bool withLibrary = false,
          StoryScript? script}) =>
      _material.build(brief,
          language: language, withLibrary: withLibrary, script: script);

  /// What one send of [request] may cost at most (a change round of [changing] with [changes]);
  /// null when unknown.
  Future<double?> estimateUsd(StoryRequest request,
          {StoryScript? changing, List<ChangeRequest> changes = const []}) =>
      _author.estimateCostUsd(request, changing: changing, changes: changes);

  /// What the writer's largest request in [language] may cost; null when unknown.
  Future<double?> maxCostUsd(String language) => _author.maxCostUsd(language);

  /// Writes [story] from [request] (built from its brief when not given) and stores it as a
  /// draft. [waiting] is asked once the writer answered: false means the caller stopped
  /// waiting, and the story is kept quietly ([WrittenLate]).
  Future<WriteEnd> write(StoryToWrite story,
      {Future<StoryRequestBuild>? request, bool Function()? waiting}) async {
    final StoryRequest ready;
    final List<DrawingRef> base;
    try {
      switch (await (request ??
          this.request(story.brief,
              language: story.language, withLibrary: story.withLibrary))) {
        case StoryRequestReady(:final request):
          ready = request;
        case StoryRequestTooMuch():
          return const WriteFailed(WriteFailure.tooMuch);
      }
      base = await _baseSources(story);
    } on Object {
      return const WriteFailed(WriteFailure.failed);
    }
    final AuthoredStory authored;
    try {
      authored = await _author.write(ready);
      _recordWishes(authored);
    } on AuthorProblem catch (problem) {
      if (problem case AuthorOwnLinesLost(story: final lost?)) {
        _recordWishes(lost);
      }
      if (!(waiting?.call() ?? true) &&
          problem is AuthorOwnLinesLost &&
          problem.story != null) {
        // Stopped waiting: the paid story (without the lost lines) is kept quietly.
        await _storeQuietly(problem.story!, story, base, ready);
        return const WrittenLate();
      }
      return WriteFailed(WriteFailure.author, problem: problem);
    } on Object {
      return const WriteFailed(WriteFailure.failed);
    }
    final sources = await _withUsed(base, authored, ready);
    if (!(waiting?.call() ?? true)) {
      await _saveQuietly(_draftOf(authored, story, sources));
      return const WrittenLate();
    }
    return _store(_draftOf(authored, story, sources), authored);
  }

  /// Stores [authored] (a story the writer wrote for [story], e.g. without the family's lost
  /// lines) as a draft; [request] names the library's candidates it may use (null: none join).
  /// [waiting] is asked once the sources are read: false means the caller stopped waiting, and
  /// the story is kept quietly ([WrittenLate]).
  Future<WriteEnd> keep(
      AuthoredStory authored, StoryToWrite story, StoryRequest? request,
      {bool Function()? waiting}) async {
    List<DrawingRef> base;
    try {
      base = await _baseSources(story);
    } on Object {
      base = story.pictures;
    }
    final sources = await _withUsed(base, authored, request);
    if (!(waiting?.call() ?? true)) {
      await _saveQuietly(_draftOf(authored, story, sources));
      return const WrittenLate();
    }
    return _store(_draftOf(authored, story, sources), authored);
  }

  /// The change round on [story]: every change in [changes], sent as one round with [request]
  /// (built from the story's brief and what its script uses). The answer is applied and stored
  /// ([applyChange]); when [waiting] says the caller stopped waiting, it is returned
  /// ([ChangedLate]) for the caller to place.
  Future<ChangeEnd> change(Story story, List<ChangeRequest> changes,
      {required Future<StoryRequestBuild> request,
      bool Function()? waiting}) async {
    final StoryRequest ready;
    try {
      switch (await request) {
        case StoryRequestReady(:final request):
          ready = request;
        case StoryRequestTooMuch():
          return const ChangeFailed(WriteFailure.tooMuch);
      }
    } on Object {
      return const ChangeFailed(WriteFailure.failed);
    }
    final AuthoredStory authored;
    try {
      authored = await _author.change(ready, _scriptOf(story), changes,
          title: story.title);
      _recordWishes(authored);
    } on AuthorProblem catch (problem) {
      if (problem case AuthorOwnLinesLost(story: final lost?)) {
        _recordWishes(lost);
      }
      if (!(waiting?.call() ?? true) &&
          problem is AuthorOwnLinesLost &&
          problem.story != null) {
        return ChangedLate(problem.story!, ready);
      }
      return ChangeFailed(WriteFailure.author, problem: problem);
    } on Object {
      return const ChangeFailed(WriteFailure.failed);
    }
    if (!(waiting?.call() ?? true)) return ChangedLate(authored, ready);
    return applyChange(story, authored, ready);
  }

  /// [authored] (a change round's answer) replaces [story]'s script and title (its own title
  /// with [keepTitle]); the drawings of the library's candidates it now uses (named by
  /// [request]) join its sources; stored at once.
  Future<Changed> applyChange(
      Story story, AuthoredStory authored, StoryRequest? request,
      {bool keepTitle = false}) async {
    final changed =
        await changedStory(story, authored, request, keepTitle: keepTitle);
    try {
      return Changed(await _library.save(changed), authored, saved: true);
    } on Object {
      return Changed(changed, authored, saved: false);
    }
  }

  /// [story] with [authored]'s script and title (its own title with [keepTitle]), its audience
  /// (the rules the change round was written under, plan audience-setting) and the drawings of
  /// the library's candidates it now uses (named by [request]) in its sources; not stored (for a
  /// caller that shows it before storing it, as the review does with a late change round).
  Future<Story> changedStory(
      Story story, AuthoredStory authored, StoryRequest? request,
      {bool keepTitle = false}) async {
    final sources = await _withUsed(story.sources, authored, request);
    return withAudience(
            storyWith(story,
                title: keepTitle ? story.title : authored.title,
                script: authored.script),
            authored.audience,
            extraRules: authored.extraRules)
        .copyWith(sources: sources);
  }

  /// Stores [draft] (written before, not stored) again, without asking the writer; null when
  /// it still can't be stored.
  Future<Story?> saveAgain(Story draft) async {
    try {
      return await _library.save(draft);
    } on Object {
      return null;
    }
  }

  /// "Make a new story from this" (Decision 12 of plan prompt-screen): a new draft based on
  /// [story] ([newVersionOf]), stored; null when it couldn't be.
  Future<Story?> newVersion(Story story) => saveAgain(
      newVersionOf(story, id: StoryId(_newId()), now: _clock().toUtc()));

  /// The story's base sources: the [StoryToWrite.pictures], then the drawings behind the
  /// brief's stage sets, each once.
  Future<List<DrawingRef>> _baseSources(StoryToWrite story) async => {
        ...story.pictures,
        ...await _material.drawingsOf(story.brief.stageSets),
      }.toList();

  /// [sources] with the drawings of the library's candidates [authored] uses (plan
  /// story-types-b-c); [sources] alone when nothing optional is used or they can't be read.
  Future<List<DrawingRef>> _withUsed(List<DrawingRef> sources,
      AuthoredStory authored, StoryRequest? request) async {
    if (request == null || !request.hasOptional) return sources;
    final used = usedOptional(authored.script, request);
    if (used.stageSets.isEmpty && used.figures.isEmpty) return sources;
    try {
      return {
        ...sources,
        ...await _material.drawingsOf(used.stageSets, figures: used.figures),
      }.toList();
    } on Object {
      return sources;
    }
  }

  Story _draftOf(AuthoredStory authored, StoryToWrite story,
          List<DrawingRef> sources) =>
      draftOf(authored,
          id: StoryId(_newId()),
          brief: story.brief,
          sources: sources,
          now: _clock().toUtc(),
          making: story.making,
          withLibrary: story.withLibrary,
          kept: story.kept);

  Future<Written> _store(Story draft, AuthoredStory authored) async {
    try {
      return Written(await _library.save(draft), authored, saved: true);
    } on Object {
      return Written(draft, authored, saved: false);
    }
  }

  Future<void> _storeQuietly(AuthoredStory authored, StoryToWrite story,
      List<DrawingRef> base, StoryRequest request) async {
    await _saveQuietly(
        _draftOf(authored, story, await _withUsed(base, authored, request)));
  }

  Future<void> _saveQuietly(Story draft) async {
    try {
      await _library.save(draft);
    } on Object {
      // Nothing else to do: the family has moved on.
    }
  }

  static StoryScript _scriptOf(Story story) => switch (story.content) {
        ScriptedStory(:final script) => script,
      };
}
