// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/drawing_analyzer.dart';
import '../domain/reassess_figure_use_case.dart';
import '../../library/library.dart';

/// Where one figure of an "Ask the AI again" run stands.
enum AssessStatus {
  /// Not sent yet.
  waiting,

  /// Its request is running.
  running,

  /// Its answer is stored and applied ([AssessItem.result]).
  done,

  /// The request failed ([AssessItem.failure]); "try again" sends it again.
  failed,

  /// Not sent: the family stopped the run (or left) before it was its turn.
  stopped,
}

/// One figure of an "Ask the AI again" run.
final class AssessItem {
  const AssessItem(this.figure,
      {this.status = AssessStatus.waiting, this.failure, this.result});

  final Figure figure;
  final AssessStatus status;
  final AnalysisFailure? failure;

  /// The stored answer and the figure after it, once [AssessStatus.done].
  final Reassessed? result;
}

/// Asking the AI again about one or more figures (plan ask-the-ai-again): one request per
/// figure, in order and in the foreground, as the parts run does ([FigurePartsRun]): each with
/// its own result, failure and "try again" (each costs money, so nothing is retried by itself).
/// An answer is stored and applied the moment it arrives ([ReassessFigure]), so a paid answer is
/// never lost. "Stop" (and leaving, which disposes the run) ends after the running request; its
/// answer is still stored. Only figures that may be assessed ([canAssessFigure]) belong in a
/// run; the caller asks for consent and the cost gate first (`ensureAiSend`). Images and
/// answers are never logged.
class FigureAssessmentRun extends ChangeNotifier {
  FigureAssessmentRun({
    required List<Figure> figures,
    required ReassessFigure reassess,
    required this.language,
  })  : _reassess = reassess,
        _items = [for (final f in figures) AssessItem(f)] {
    for (final figure in figures) {
      if (!canAssessFigure(figure)) {
        throw ArgumentError('Can\'t be assessed: ${figure.id.value}');
      }
    }
  }

  final ReassessFigure _reassess;

  /// The language the AI writes in ('de' or 'en').
  final String language;

  final List<AssessItem> _items;

  /// The inputs per figure, kept so an estimate and the request prepare the sprite once.
  final _inputs = <int, FigureInput>{};

  List<AssessItem> get items => List.unmodifiable(_items);

  bool _running = false;

  /// Whether a request is running.
  bool get running => _running;

  bool _stopping = false;
  bool _disposed = false;

  /// What sending every figure not yet done would cost; null if it can't be estimated now. With
  /// [only], what sending that one again would cost (for "try again").
  Future<AnalysisCost?> estimate({int? only}) async {
    var min = 0.0, max = 0.0;
    for (var i = 0; i < _items.length; i++) {
      final skip =
          only != null ? i != only : _items[i].status == AssessStatus.done;
      if (skip) continue;
      final cost = await _reassess.estimate(() => _input(i));
      if (cost == null) return null;
      min += cost.minUsd;
      max += cost.maxUsd;
    }
    return AnalysisCost(minUsd: min, maxUsd: max);
  }

  /// Sends every figure not done yet, one after another, until all are through or [stop] is
  /// called. Does nothing while running.
  Future<void> start() async {
    if (_running) return;
    _stopping = false;
    for (var i = 0; i < _items.length; i++) {
      if (_stopping || _disposed) break;
      if (_items[i].status != AssessStatus.done) await _send(i);
    }
    _markStopped();
  }

  /// Sends figure [index] again (after a failure or a stop). Does nothing while running.
  Future<void> retry(int index) async {
    if (_running || _items[index].status == AssessStatus.done) return;
    _stopping = false;
    await _send(index);
  }

  /// "Show anyway" (plan language-check; the card asked the parent gate): stores and applies the
  /// assessment the language check flagged for figure [index], with no new request.
  Future<void> showAnyway(int index) async {
    if (_running) return;
    final failure = _items[index].failure;
    if (failure
        case AnalysisUnsuitableAnswer(kept: final FigureAssessment kept)) {
      await _send(index, flagged: kept);
    }
  }

  /// Reads figure [index] again with [read] (it was renamed on its page after the language
  /// check blocked its name; review "Easy AI access & content safety", G9), so "Try again"
  /// sends it as it is now; its place in the run and its failure stay. Nothing while a request
  /// runs, for a figure that is done or one that is gone.
  Future<void> reread(
      int index, Future<Figure?> Function(FigureId id) read) async {
    final item = _items[index];
    if (_running || item.status == AssessStatus.done) return;
    final Figure? current;
    try {
      current = await read(item.figure.id);
    } on Object {
      return;
    }
    if (current == null || _running || _disposed) return;
    _inputs.remove(index);
    _items[index] =
        AssessItem(current, status: item.status, failure: item.failure);
    _changed();
  }

  /// Ends the run after the running request; the figures not sent yet are marked stopped.
  void stop() {
    _stopping = true;
    if (!_running) _markStopped();
  }

  void _markStopped() {
    if (!_stopping) return;
    for (var i = 0; i < _items.length; i++) {
      if (_items[i].status == AssessStatus.waiting) {
        _items[i] = AssessItem(_items[i].figure, status: AssessStatus.stopped);
      }
    }
    _changed();
  }

  Future<FigureInput> _input(int index) async => _inputs[index] ??=
      await _reassess.inputOf(_items[index].figure, language);

  Future<void> _send(int index, {FigureAssessment? flagged}) async {
    final figure = _items[index].figure;
    _running = true;
    _items[index] = AssessItem(figure, status: AssessStatus.running);
    _changed();
    // Stored even when the family left meanwhile: the answer is paid for.
    final outcome = await _reassess.call(figure,
        language: language, input: () => _input(index), flagged: flagged);
    _items[index] = switch (outcome) {
      final Reassessed result =>
        AssessItem(result.figure, status: AssessStatus.done, result: result),
      ReassessFailed(:final failure) =>
        AssessItem(figure, status: AssessStatus.failed, failure: failure),
    };
    _running = false;
    _changed();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// Leaving stops the run (after the running request, whose answer is still stored).
  @override
  void dispose() {
    _disposed = true;
    _stopping = true;
    super.dispose();
  }
}
