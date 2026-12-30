// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import '../../ai_scan/ai_scan_model.dart' as ai;
import '../../library/library_model.dart';
import '../../review/review_model.dart';
import 'paper_corners.dart';
import 'straighten_photo_use_case.dart';

/// One step of a [FindFiguresRun], in the order they come. The run ends with one
/// [FindFiguresEnd].
sealed class FindFiguresProgress {
  const FindFiguresProgress();
}

/// The AI scan is running (only when the run analyses).
final class Analysing extends FindFiguresProgress {
  const Analysing();
}

/// The AI scan's answer came, was stored and applied; it found [findings] figures.
final class Analysed extends FindFiguresProgress {
  const Analysed(this.findings);

  final int findings;
}

/// The AI scan failed with [failure]; the run goes on and cuts on the device alone (as without
/// the AI). A paid answer that came is stored even so.
final class AnalysisFailed extends FindFiguresProgress {
  const AnalysisFailed(this.failure);

  final ai.AnalysisFailure failure;
}

/// The figures are being found and cut out (the segmenter, the cut assist with the AI's boxes
/// and the on-device model, its fallback without the model).
final class Cutting extends FindFiguresProgress {
  const Cutting();
}

/// The parts and mouths of [actors] saved figures are being asked for (plan mouths; only when
/// the run analyses and has a parts step).
final class FindingParts extends FindFiguresProgress {
  const FindingParts(this.actors);

  final int actors;
}

/// The parts step ended: [found] actors got their parts and mouth stored, [failed] requests
/// failed, [skipped] actors were left out because the next request could pass the run's budget;
/// the answers cost [spentUsd]. An actor without parts wobbles when it speaks.
final class PartsFound extends FindFiguresProgress {
  const PartsFound(
      {required this.found,
      this.failed = 0,
      this.skipped = 0,
      this.spentUsd = 0});

  final int found;
  final int failed;
  final int skipped;
  final double spentUsd;

  /// Whether some actors are left without parts.
  bool get partly => failed > 0 || skipped > 0;
}

/// How a run ended.
sealed class FindFiguresEnd extends FindFiguresProgress {
  const FindFiguresEnd();
}

/// The figures found were stored: [figures] in the library's order of the save (none when none
/// was found).
final class FiguresSaved extends FindFiguresEnd {
  FiguresSaved(List<Figure> figures) : figures = List.unmodifiable(figures);

  final List<Figure> figures;
}

/// The run was asked not to save: [count] figures would have been stored.
final class FiguresFound extends FindFiguresEnd {
  const FiguresFound(this.count);

  final int count;
}

/// Finding or saving the figures failed (the drawing's file is gone, the segmenter or the store
/// failed). A stored AI answer stays.
final class FindFailed extends FindFiguresEnd {
  const FindFailed();
}

/// The run was stopped ([FindFiguresRun.cancel]) after its running step; what that step stored
/// (a paid AI answer) stays.
final class FindStopped extends FindFiguresEnd {
  const FindStopped();
}

/// One run of the chain on one drawing ([FindFigures.run]): its [progress] (every step, ending
/// with one [FindFiguresEnd]; a single listener), the end as a future ([done]) and [cancel].
/// The chain (or a stand-in in tests) [report]s each step and [finish]es it once.
final class FindFiguresRun {
  FindFiguresRun(this.drawing);

  /// The drawing the run finds figures in.
  final Drawing drawing;

  final _events = StreamController<FindFiguresProgress>();
  final _done = Completer<FindFiguresEnd>();
  var _cancelled = false;

  /// Every step as it starts or ends, then the end; buffered until listened to.
  Stream<FindFiguresProgress> get progress => _events.stream;

  /// How the run ended.
  Future<FindFiguresEnd> get done => _done.future;

  /// Whether [cancel] was called.
  bool get cancelled => _cancelled;

  /// Ends the run after its running step (an AI request that was sent is waited for and its
  /// answer stored: it is paid for).
  void cancel() => _cancelled = true;

  /// Reports a step (ignored once the run is finished).
  void report(FindFiguresProgress event) {
    if (!_events.isClosed) _events.add(event);
  }

  /// Ends the run with [end] (only the first end counts).
  FindFiguresEnd finish(FindFiguresEnd end) {
    if (_done.isCompleted) return end;
    report(end);
    unawaited(_events.close());
    _done.complete(end);
    return end;
  }
}

/// "Find the figures in a photo" as one chain (plan one-tap-story; ADR-0017 amendment): the
/// photo straightened ([straighten], plan 1's `StraightenPhoto`), what the AI scans would cost
/// ([estimate]), and per drawing a [run]: the AI scan (optional, with the family's hint) → the
/// figures proposed with the cut assist and the on-device model → saved. Every failure falls
/// back as the screens do: a failed scan cuts on the device alone, the model's failure takes
/// the cut assist's fallback (ADR-0025). After the save, a run that analyses asks for the parts
/// and mouth of every saved actor (plan mouths, Decision 2; [FindingParts], [PartsFound]): a
/// failed request leaves that figure without parts and the run goes on.
///
/// The caller asks for consent and the cost gate (`ensureAiSend`) before a run that analyses.
/// Images, hints and answers are never logged. Exported by `drawings.dart` as a port for the
/// one-tap story in `stories`.
abstract interface class FindFigures {
  /// Finds the paper in [photo] (read by the caller, who keeps and discards it), straightens
  /// and stores it as a drawing; with [corners] those are used. [PaperNotFound] lets the caller
  /// open the crop step and call again with the family's corners. Null when [cancelled].
  Future<StraightenOutcome?> straighten(Uint8List photo,
      {PaperCorners? corners, bool Function()? cancelled});

  /// What the AI scans of [drawings] with [hint] in [language] may cost at most, in USD
  /// (summed), the parts of their actors included ([partsBoundUsd] per picture); null when one
  /// can't be estimated now (offline, not connected, no consent).
  Future<double?> estimate(List<Drawing> drawings,
      {String? hint, required String language});

  /// What the parts of one picture's actors may cost at most (plan mouths, Decision 5: one
  /// request per drawing at its largest answer, or a bound of actors per picture); 0 without a
  /// parts step; null when it can't be estimated now.
  Future<double?> partsBoundUsd({required String language});

  /// Starts the chain on [drawing]: with [analyze] the AI scan first (with [hint], in
  /// [language]), then the figures found and cut out; with [save] they are stored (in addition
  /// to the drawing's saved ones, which they leave out), and with [analyze] their actors' parts
  /// and mouths asked for while the answers cost at most [partsBudgetUsd] (null: no limit).
  /// Without [look] the AI doesn't look again (plan one-tap-from-anywhere: the picture has its
  /// scan record, which the cut uses); the parts step runs as with it.
  FindFiguresRun run(Drawing drawing,
      {bool analyze = true,
      bool look = true,
      String? hint,
      required String language,
      bool save = true,
      double? partsBudgetUsd});

  /// Only the parts step, on a picture that has its figures (plan one-tap-from-anywhere): the
  /// parts and mouths of [drawing]'s saved actors that have none yet, within [partsBudgetUsd]
  /// (null: no limit). Reports [FindingParts] and [PartsFound] (neither when no actor lacks
  /// its parts) and ends as [FiguresSaved] with no new figure, or [FindStopped].
  FindFiguresRun findParts(Drawing drawing,
      {required String language, double? partsBudgetUsd});
}

/// The chain on plan 1's step use cases.
final class FindFiguresChain implements FindFigures {
  const FindFiguresChain({
    required StraightenPhoto straightenPhoto,
    required ai.AnalyzeDrawing analyzeDrawing,
    required FigureProposals proposals,
    ai.FindParts? findParts,
  })  : _straighten = straightenPhoto,
        _analyze = analyzeDrawing,
        _proposals = proposals,
        _parts = findParts;

  final StraightenPhoto _straighten;
  final ai.AnalyzeDrawing _analyze;
  final FigureProposals _proposals;

  /// The parts step (null: none).
  final ai.FindParts? _parts;

  @override
  Future<StraightenOutcome?> straighten(Uint8List photo,
          {PaperCorners? corners, bool Function()? cancelled}) =>
      _straighten.straighten(photo, corners: corners, cancelled: cancelled);

  @override
  Future<double?> estimate(List<Drawing> drawings,
      {String? hint, required String language}) async {
    var sum = 0.0;
    final parts = await partsBoundUsd(language: language);
    if (parts == null) return null;
    for (final drawing in drawings) {
      final cost = await _analyze.estimate(
          () => _analyze.inputOf(drawing, language, hint: _hint(hint)));
      if (cost == null) return null;
      sum += cost.maxUsd + parts;
    }
    return sum;
  }

  @override
  Future<double?> partsBoundUsd({required String language}) async {
    final parts = _parts;
    return parts == null ? 0 : parts.boundUsd(language: language);
  }

  /// [hint] cut to what a scan takes (the caller's limit is the same or lower).
  static String? _hint(String? hint) {
    final text = hint?.trim();
    if (text == null || text.isEmpty) return null;
    final runes = text.runes;
    return runes.length <= ai.maxScanHintLength
        ? text
        : String.fromCharCodes(runes.take(ai.maxScanHintLength));
  }

  @override
  FindFiguresRun findParts(Drawing drawing,
      {required String language, double? partsBudgetUsd}) {
    final run = FindFiguresRun(drawing);
    unawaited(() async {
      final parts = _parts;
      if (parts != null) {
        final List<Figure> actors;
        try {
          actors = await parts.actorsWithoutParts(drawing.id);
        } on Object {
          // Unreadable: the figures stay without parts, the run ends as it is.
          run.finish(FiguresSaved(const []));
          return;
        }
        if (await _findParts(run, actors,
            language: language, budgetUsd: partsBudgetUsd)) {
          return;
        }
      }
      run.finish(FiguresSaved(const []));
    }());
    return run;
  }

  @override
  FindFiguresRun run(Drawing drawing,
      {bool analyze = true,
      bool look = true,
      String? hint,
      required String language,
      bool save = true,
      double? partsBudgetUsd}) {
    final run = FindFiguresRun(drawing);
    unawaited(_go(run,
        analyze: analyze,
        look: look,
        hint: _hint(hint),
        language: language,
        save: save,
        partsBudgetUsd: partsBudgetUsd));
    return run;
  }

  Future<void> _go(FindFiguresRun run,
      {required bool analyze,
      required bool look,
      required String? hint,
      required String language,
      required bool save,
      required double? partsBudgetUsd}) async {
    final drawing = run.drawing;
    if (analyze && look) {
      run.report(const Analysing());
      final outcome = await _analyze.call(drawing,
          language: language,
          input: () => _analyze.inputOf(drawing, language, hint: hint));
      run.report(switch (outcome) {
        ai.Analysed(:final result) => Analysed(result.analysis.figures.length),
        ai.AnalyzeFailed(:final failure) => AnalysisFailed(failure),
      });
      if (run.cancelled) {
        run.finish(const FindStopped());
        return;
      }
    }
    run.report(const Cutting());
    try {
      final prepared = await _proposals.prepare(drawing);
      if (run.cancelled) {
        run.finish(const FindStopped());
        return;
      }
      // The figures already saved are left out (and kept): a run on a drawing with figures
      // adds the new ones, as "Cut more" does.
      final references = prepared.saved.isEmpty
          ? const <Never>[]
          : await _proposals.savedFigures(drawing, prepared);
      final proposed = await _proposals.proposeFigures(drawing, prepared,
          firstKey: references.length,
          references: references,
          cancelled: () => run.cancelled);
      if (proposed == null || run.cancelled) {
        run.finish(const FindStopped());
        return;
      }
      if (!save) {
        run.finish(FiguresFound(proposed.length));
        return;
      }
      final saved = await _proposals.saveFigures(
          drawing, prepared.bytes, proposed,
          mode: ReviewMode.more);
      if (analyze && _parts != null && saved.figures.isNotEmpty) {
        if (await _findParts(run, saved.figures,
            language: language, budgetUsd: partsBudgetUsd)) {
          return;
        }
      }
      run.finish(FiguresSaved(saved.figures));
    } on Object {
      // No details: they could describe the family's drawing.
      run.finish(const FindFailed());
    }
  }

  /// The parts step on the [saved] figures' actors; true when a stop ended the run there.
  Future<bool> _findParts(FindFiguresRun run, List<Figure> saved,
      {required String language, required double? budgetUsd}) async {
    final parts = _parts!;
    final List<Figure> actors;
    final ai.ActorsParts result;
    try {
      actors = await parts.actorsOf(saved);
      if (actors.isEmpty) return false;
      run.report(FindingParts(actors.length));
      result = await parts.forActors(run.drawing, actors,
          language: language,
          budgetUsd: budgetUsd,
          cancelled: () => run.cancelled);
    } on Object {
      // The figures are saved: a failing parts step leaves them without parts, the run ends
      // as saved. No details: they could describe the family's drawing.
      run.report(PartsFound(found: 0, failed: saved.length));
      return false;
    }
    run.report(PartsFound(
        found: result.found,
        failed: result.failed,
        skipped: result.skipped,
        spentUsd: result.spentUsd));
    if (result.stopped || run.cancelled) {
      run.finish(const FindStopped());
      return true;
    }
    return false;
  }
}
