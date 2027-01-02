// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/resources/resources.dart'
    show SystemMark;

import '../../ai_wishes/ai_wishes_model.dart' show AiWishLog;
import '../../library/library_model.dart'
    show
        OwnLine,
        ScriptedStory,
        SentText,
        SentTextKind,
        Story,
        StoryBrief,
        StoryId,
        StoryLibrary,
        StoryMarks,
        newStoryId,
        newVersionOf,
        withAudience;
import '../../playwright/playwright_model.dart' as pw;
import '../../script/script.dart' show DrawingRef, StoryScript, storyTexts;
import 'own_lines.dart';
import 'play_commission_source.dart';
import 'required_cast.dart';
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
    this.length,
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

  /// How long a play the pipeline writes (ADR-0038; plan writer-pipeline, T6): null is the
  /// short one. The little ones always get their own length.
  final pw.PlayLength? length;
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
/// failed store is ignored: the family has moved on). With [stored] false the pipeline stopped
/// between two steps, before the next send: there is no story, and [sends] and [costUsd] say
/// what the steps before it were paid.
final class WrittenLate extends WriteEnd {
  const WrittenLate({this.stored = true, this.sends = 0, this.costUsd});

  final bool stored;
  final int sends;
  final double? costUsd;
}

/// Writing failed; [problem] is the writer's for [WriteFailure.author]. [sends] and [costUsd]
/// are what every step was paid until then, the failed one included.
final class WriteFailed extends WriteEnd {
  const WriteFailed(this.failure, {this.problem, this.sends = 0, this.costUsd});

  final WriteFailure failure;
  final AuthorProblem? problem;
  final int sends;
  final double? costUsd;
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
///
/// With a [pw.Playwright] the writer is the pipeline (ADR-0038; plan writer-pipeline): the
/// playwright plans and writes the play from the request's commission ([commissionOf], for the
/// [audience] the parent chose), then the author stages it; [write] reports each step. Without
/// one, or with [pw.WriterSteps.single] (the developer switch), the author writes story and
/// staging in one call as before.
final class WriteStory {
  WriteStory({
    required StoryRequestSource material,
    required ScriptAuthor author,
    required StoryLibrary library,
    pw.Playwright? playwright,
    pw.WriterSteps steps = pw.WriterSteps.pipeline,
    Future<String> Function()? audience,
    DateTime Function() clock = DateTime.now,
    String Function() newId = newStoryId,
    AiWishLog wishes = AiWishLog.none,
  })  : _material = material,
        _author = author,
        _library = library,
        _playwright = steps.single ? null : playwright,
        _steps = steps,
        _audience = audience,
        _clock = clock,
        _newId = newId,
        _wishes = wishes;

  final StoryRequestSource _material;
  final ScriptAuthor _author;
  final StoryLibrary _library;
  final pw.Playwright? _playwright;
  final pw.WriterSteps _steps;
  final Future<String> Function()? _audience;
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

  /// What one tap may cost at most for [request]: every step and its possible repair (a
  /// change round of [changing] with [changes]; a play of [length]); null when unknown.
  Future<double?> estimateUsd(StoryRequest asked,
      {StoryScript? changing,
      List<ChangeRequest> changes = const [],
      pw.PlayLength? length}) async {
    final request = await _forAudience(asked);
    final playwright = _playwright;
    // "Everyone plays" may cost one more send: the repair when a figure is missing.
    final repair = changing == null && requiredCast(request).isNotEmpty;
    if (playwright == null || (changing != null && !_reruns(changing))) {
      final cost = await _author.estimateCostUsd(request,
          changing: changing, changes: changes);
      return cost == null || !repair ? cost : cost * 2;
    }
    // A change round's play is asked without facts (see [change]).
    final commission =
        await _commission(request, length, facts: changing == null);
    if (changing != null && isStagingChange(changes)) {
      // The restaging's own request: it carries the staging so far and the changes.
      return _author.estimateStageUsd(request, commission.askedLength,
          changing: changing, changes: changes);
    }
    final stage =
        await _author.estimateStageUsd(request, commission.askedLength);
    final play = await playwright.estimateCostUsd(commission,
        steps: _steps, revising: changing != null);
    return stage == null || play == null
        ? null
        : stage * (repair ? 2 : 1) + play;
  }

  /// What the writer's largest requests in [language] may cost; null when unknown. With
  /// [everyonePlays] the repair that brings a missing figure on stage is counted too.
  Future<double?> maxCostUsd(String language,
      {bool everyonePlays = false}) async {
    final playwright = _playwright;
    final repairs = everyonePlays ? 2 : 1;
    if (playwright == null) {
      final cost = await _author.maxCostUsd(language);
      return cost == null ? null : cost * repairs;
    }
    final play = await playwright.maxCostUsd(language, steps: _steps);
    final stage = await _author.maxStageUsd(language);
    return stage == null || play == null ? null : stage * repairs + play;
  }

  /// "Everyone plays" (ADR-0035; plan one-tap-from-anywhere, Decision 7): when a figure the
  /// family asked for is on stage in no scene of [authored], the writer is asked once to bring
  /// it on; a story of the pipeline is only restaged (no spoken word changes). The repaired
  /// story is taken when fewer figures are missing in it; otherwise, and when the repair
  /// fails, [authored] stays as it is (the review names who is missing). [waiting] false: no
  /// further send.
  Future<AuthoredStory> _withEveryone(
      StoryRequest request, AuthoredStory authored,
      {bool Function()? waiting, List<pw.StepReceipt>? paid}) async {
    final missing = missingCast(request, authored.script);
    if (missing.isEmpty || !(waiting?.call() ?? true)) return authored;
    final changes = [ChangeRequest(null, everyonePlaysRepair(missing))];
    try {
      final restage = _playwright != null && _reruns(authored.script);
      final repaired = await _author.change(request, authored.script, changes,
          title: authored.title,
          play: restage
              ? pw.playOf(authored.script, title: authored.title)
              : null);
      paid?.add(
          pw.StepReceipt(costUsd: repaired.costUsd, sends: repaired.sends));
      // No figure comes on stage by taking somebody's own line.
      final better =
          missingCast(request, repaired.script).length < missing.length &&
              _misgivenIn(repaired, request).isEmpty;
      final receipt =
          pw.StepReceipt(costUsd: repaired.costUsd, sends: repaired.sends);
      if (!better) return authored.after(receipt);
      // The repaired staging with everything the first answer brought: its title and
      // outline (a restaging returns none), the figures it took from the background, what
      // its AI asked for, what it cost.
      return AuthoredStory(
        script: repaired.script,
        title: authored.title,
        language: authored.language,
        outline: repaired.outline.isEmpty ? authored.outline : repaired.outline,
        takenFromBackground: [
          ...authored.takenFromBackground,
          for (final taken in repaired.takenFromBackground)
            if (!authored.takenFromBackground.contains(taken)) taken,
        ],
        answer: repaired.answer,
        needs: {...authored.needs, ...repaired.needs},
        asked: [
          ...authored.asked,
          for (final wish in repaired.asked)
            if (!authored.asked.contains(wish)) wish,
        ],
        model: repaired.model ?? authored.model,
        costUsd: authored.costUsd == null && repaired.costUsd == null
            ? null
            : (authored.costUsd ?? 0) + (repaired.costUsd ?? 0),
        sends: authored.sends + repaired.sends,
        audience: authored.audience,
        extraRules: authored.extraRules || repaired.extraRules,
      );
    } on AuthorProblem catch (problem) {
      final receipt =
          pw.StepReceipt(costUsd: problem.costUsd, sends: problem.sends);
      paid?.add(receipt);
      return authored.after(receipt);
    } on Object {
      return authored;
    }
  }

  /// [request] with its cards as the story's audience reads them, for every writer of it
  /// (the playwright, the stager, the single call).
  Future<StoryRequest> _forAudience(StoryRequest request) async =>
      request.forAudience(await _audience?.call() ?? 'child');

  Future<pw.PlayCommission> _commission(
          StoryRequest request, pw.PlayLength? length,
          {Iterable<SentText> more = const [], bool facts = true}) async =>
      commissionOf(request,
          audience: await _audience?.call() ?? 'child',
          length: length,
          more: more,
          facts: facts);

  /// Whether a change round on [script] reruns the pipeline's steps: it says something, and
  /// every step of it is one the stager can write again (a step this app can't show, ADR-0026,
  /// is kept only by the round that answers with the changed scenes).
  static bool _reruns(StoryScript script) =>
      // Every scene speaks: the play of a script has no scene without a line, and a restaging
      // answers scene by scene.
      script.scenes.every((s) => pw.saidIn(s).isNotEmpty) &&
      script.scenes.every(
          (s) => [...?s.travel?.during, ...s.timeline].every(sentToWriter));

  /// The pipeline (ADR-0038): the play for [request], then its staging. [progress] hears each
  /// step; [waiting] false after a step stops before the next send (null: nothing was staged).
  /// Throws the stage's [AuthorProblem], or the play's as one; [paid] holds every step's
  /// receipt, a failed one's included.
  Future<AuthoredStory?> _pipeline(
      pw.Playwright playwright, StoryRequest request, pw.PlayLength? length,
      {void Function(pw.WriteProgress)? progress,
      bool Function()? waiting,
      required List<pw.StepReceipt> paid}) async {
    final asked = await _commission(request, length);
    // A full play that would leave the stager no room is written short.
    final commission = _author.canStage(request, asked.askedLength)
        ? asked
        : asked.withLength(pw.PlayLength.short);
    final pw.PlayRun run;
    try {
      run = await pw.writePlay(playwright, commission, _steps,
          progress: progress, goOn: waiting, paid: paid.add);
    } on pw.PlaywrightProblem catch (problem) {
      paid.add(problem.receipt);
      throw _authorProblemOf(problem);
    }
    final written = run.play;
    if (written == null || !(waiting?.call() ?? true)) return null;
    final play = pw.stageable(written);
    return _staged(request, commission, play, run,
        stage: () => _author.stage(request, play),
        paid: paid,
        progress: progress,
        shortened: commission.askedLength != asked.askedLength);
  }

  /// [run]'s play staged by [stage], as one story: the steps' sends and costs summed, the
  /// play's left problems in its needs. A family's own line the play lost is reported with the
  /// story the family may keep ([AuthorOwnLinesLost]), and so is one said by somebody it was
  /// not given to.
  Future<AuthoredStory> _staged(StoryRequest request,
      pw.PlayCommission commission, pw.Play play, pw.PlayRun run,
      {required Future<AuthoredStory> Function() stage,
      required List<pw.StepReceipt> paid,
      void Function(pw.WriteProgress)? progress,
      bool shortened = false}) async {
    final AuthoredStory staged;
    try {
      staged = await stage();
    } on AuthorProblem catch (problem) {
      paid.add(pw.StepReceipt(costUsd: problem.costUsd, sends: problem.sends));
      if (problem case AuthorUnsuitableAnswer(story: final flagged?)) {
        // A parent may still choose to see it, and is told who says the family's lines.
        throw AuthorUnsuitableAnswer(problem.words,
            audience: problem.audience,
            story: flagged,
            misgiven: _misgivenIn(flagged, request),
            answer: problem.answer,
            costUsd: problem.costUsd,
            sends: problem.sends);
      }
      rethrow;
    }
    progress?.call(const pw.ProgressStaged());
    final story = staged.after(run.receipt, needs: {
      if (run.problems.isNotEmpty)
        'a problem left in the play': run.problems.length,
      if (shortened) 'a short play (no room for a full one)': 1,
    });
    paid.add(pw.StepReceipt(costUsd: staged.costUsd, sends: staged.sends));
    // The play holds the lines (its check); who says them is checked on the staged script,
    // by the figures themselves (ADR-0044).
    final lost = pw.lostOwnLines(play, commission);
    final asked = askedLines(request);
    final misgiven = _misgivenIn(story, request);
    if (lost.isEmpty && misgiven.isEmpty) return story;
    throw AuthorOwnLinesLost([
      for (final (i, line) in commission.ownLines.indexed)
        if (lost.contains(line)) asked[i].line,
    ], misgiven: misgiven, story: story);
  }

  /// The family's own lines [story] gives to somebody else than [request] asks for.
  static List<OwnLine> _misgivenIn(AuthoredStory story, StoryRequest request) =>
      [
        for (final line in misgivenOwnLines(story.script, askedLines(request)))
          line.line,
      ];

  static AuthorProblem _authorProblemOf(pw.PlaywrightProblem problem) {
    final pw.StepReceipt(:costUsd, :sends) = problem.receipt;
    return switch (problem) {
      pw.PlaywrightAiFailed(:final problem, :final dailyLimitResetsAt) =>
        AuthorAiFailed(AuthorAiProblem.values.byName(problem.name),
            dailyLimitResetsAt: dailyLimitResetsAt,
            costUsd: costUsd,
            sends: sends),
      pw.PlaywrightInvalid(:final problems) =>
        AuthorInvalid(const [], problems, costUsd: costUsd, sends: sends),
      pw.PlaywrightUnsuitableRequest(:final findings, :final audience) =>
        AuthorUnsuitableRequest(findings, audience: audience),
      // A play is not a story yet: there is nothing a parent could choose to see.
      pw.PlaywrightUnsuitableAnswer(:final words, :final audience) =>
        AuthorUnsuitableAnswer(words,
            audience: audience, costUsd: costUsd, sends: sends),
    };
  }

  static (int, double?) _sum(List<pw.StepReceipt> paid) {
    final all = paid.fold(pw.StepReceipt.none, (sum, step) => sum + step);
    return (all.sends, all.costUsd);
  }

  /// Writes [story] from [request] (built from its brief when not given) and stores it as a
  /// draft. [waiting] is asked once the writer answered: false means the caller stopped
  /// waiting, and the story is kept quietly ([WrittenLate]); between two steps of the pipeline
  /// it stops the writing before the next send. [progress] hears the pipeline's steps.
  Future<WriteEnd> write(StoryToWrite story,
      {Future<StoryRequestBuild>? request,
      bool Function()? waiting,
      void Function(pw.WriteProgress)? progress}) async {
    final StoryRequest ready;
    final List<DrawingRef> base;
    try {
      switch (await (request ??
          this.request(story.brief,
              language: story.language, withLibrary: story.withLibrary))) {
        case StoryRequestReady(:final request):
          ready = await _forAudience(request);
        case StoryRequestTooMuch():
          return const WriteFailed(WriteFailure.tooMuch);
      }
      base = await _baseSources(story);
    } on Object {
      return const WriteFailed(WriteFailure.failed);
    }
    final playwright = _playwright;
    if (playwright != null && !_author.canStage(ready, pw.PlayLength.short)) {
      return const WriteFailed(WriteFailure.tooMuch);
    }
    final paid = <pw.StepReceipt>[];
    AuthoredStory authored;
    try {
      if (playwright == null) {
        authored = await _author.write(ready);
      } else {
        final staged = await _pipeline(playwright, ready, story.length,
            progress: progress, waiting: waiting, paid: paid);
        if (staged == null) {
          final (sends, costUsd) = _sum(paid);
          return WrittenLate(stored: false, sends: sends, costUsd: costUsd);
        }
        authored = staged;
      }
      authored =
          await _withEveryone(ready, authored, waiting: waiting, paid: paid);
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
      final (sends, costUsd) =
          playwright == null ? (problem.sends, problem.costUsd) : _sum(paid);
      return WriteFailed(WriteFailure.author,
          problem: problem, sends: sends, costUsd: costUsd);
    } on Object {
      final (sends, costUsd) = _sum(paid);
      return WriteFailed(WriteFailure.failed, sends: sends, costUsd: costUsd);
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
  /// ([ChangedLate]) for the caller to place. The family's own lines are asked for as the story
  /// says them now ([ownLinesAsSaid]): a speaker the family accepted is no mistake again.
  Future<ChangeEnd> change(Story story, List<ChangeRequest> changes,
      {required Future<StoryRequestBuild> request,
      bool Function()? waiting}) async {
    final StoryRequest ready;
    try {
      switch (await request) {
        case StoryRequestReady(:final request):
          ready = await _forAudience(request.withOwnLines(
              ownLinesAsSaid(_scriptOf(story), askedLines(request))));
        case StoryRequestTooMuch():
          return const ChangeFailed(WriteFailure.tooMuch);
      }
    } on Object {
      return const ChangeFailed(WriteFailure.failed);
    }
    final AuthoredStory authored;
    try {
      authored = await _changed(ready, _scriptOf(story), changes, story.title);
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

  /// The change round's answer (plan writer-pipeline, Decision 6). With the pipeline, a
  /// staging change ([isStagingChange]) reruns the stage step on the story's own lines
  /// ([pw.playOf]): no spoken word changes. Any other change is a story change: the playwright
  /// revises the play and the author stages it afresh.
  Future<AuthoredStory> _changed(StoryRequest request, StoryScript current,
      List<ChangeRequest> changes, String title) async {
    final playwright = _playwright;
    if (playwright == null ||
        !_reruns(current) ||
        // No play is revised that the stager would have no room for.
        (!isStagingChange(changes) &&
            !_author.canStage(request, pw.PlayLength.short))) {
      return _author.change(request, current, changes, title: title);
    }
    final play = pw.playOf(current, title: title);
    if (isStagingChange(changes)) {
      final staged = await _author.change(request, current, changes,
          title: title, play: play);
      final misgiven = _misgivenIn(staged, request);
      if (misgiven.isEmpty) return staged;
      throw AuthorOwnLinesLost(const [], misgiven: misgiven, story: staged);
    }
    final number = {for (final (i, s) in current.scenes.indexed) s.id: i + 1};
    // Without facts: the play is written, and a fact that comes late would only be added.
    final commission = await _commission(request, null, facts: false, more: [
      for (final c in changes)
        (kind: SentTextKind.changeRequest, ref: c.scene, text: c.text),
      (kind: SentTextKind.storyTitle, ref: null, text: title),
      for (final t in storyTexts(current))
        (kind: SentTextKind.storyLine, ref: t.id, text: t.text),
    ]);
    final pw.Played revised;
    try {
      revised = await playwright.revise(commission, null, play, [
        for (final c in changes)
          switch (number[c.scene]) {
            null => c.text,
            final n => 'Scene $n: ${c.text}',
          },
      ]);
    } on pw.PlaywrightProblem catch (problem) {
      throw _authorProblemOf(problem);
    }
    return _staged(
        request,
        commission,
        pw.stageable(revised.play),
        (
          plan: null,
          play: revised.play,
          problems: revised.problems,
          receipt: revised.receipt
        ),
        stage: () => _author.stage(request, pw.stageable(revised.play)),
        paid: []);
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

  /// The figures "Everyone plays" asked for that [story] doesn't bring on stage, as [request]
  /// (built from the story's brief) names them; none when the family didn't ask, and for a
  /// story without a brief.
  static List<StoryFigure> missingIn(Story story, StoryRequest request) =>
      story.brief == null ? const [] : missingCast(request, _scriptOf(story));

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
