// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/drawing_analyzer.dart';
import '../domain/find_parts_use_case.dart';
import '../../library/library.dart';

/// Where one figure of a parts run stands.
enum PartsStatus {
  /// Not sent yet.
  waiting,

  /// Its request is running.
  running,

  /// Its parts are found, stored and shown on it.
  done,

  /// The request failed ([PartsItem.failure]); "try again" sends it again.
  failed,

  /// Not sent: the family stopped the run (or left) before it was its turn.
  stopped,
}

/// One figure of a parts run.
final class PartsItem {
  const PartsItem(this.figure,
      {this.status = PartsStatus.waiting, this.failure, this.result});

  final Figure figure;
  final PartsStatus status;
  final AnalysisFailure? failure;

  /// The stored record, once [PartsStatus.done].
  final StoredParts? result;
}

/// Finding the parts of one or more figures (plan figure-parts, Decision 5): one request per
/// figure, in order and in the foreground, like the AI scan's run (`AiScanRun`): each with its
/// own result, failure and "try again" (each costs money, so nothing is retried by itself). A
/// result is stored and shown the moment it arrives (`DrawingLibrary.applyParts`), so a paid
/// answer is never lost. "Stop" (and leaving, which disposes the run) ends after the running
/// request; its answer is still stored. Only figures whose parts may be asked for
/// ([canFindParts]) belong in a run; the caller asks for consent first (`ensureAiConsent`).
/// Images and answers are never logged.
///
/// Its own class beside `AiScanRun` (not a shared generic one): the scan's run is tied to
/// pictures and their records, this one to figures; the rows share the failure messages.
class FigurePartsRun extends ChangeNotifier {
  FigurePartsRun({
    required List<Figure> figures,
    required DrawingAnalyzer analyzer,
    required DrawingLibrary library,
    required this.language,
  })  : _analyzer = analyzer,
        _parts = FindParts(analyzer: analyzer, library: library),
        _items = [for (final f in figures) PartsItem(f)] {
    for (final figure in figures) {
      if (!canFindParts(figure)) {
        throw ArgumentError('Parts can\'t be asked for: ${figure.id.value}');
      }
    }
  }

  final DrawingAnalyzer _analyzer;

  /// Each request as the use case sends, stores and applies it (plan mouths).
  final FindParts _parts;

  /// The language the AI writes labels in ('de' or 'en').
  final String language;

  final List<PartsItem> _items;

  /// The inputs per figure, kept so an estimate and the request prepare the sprite once.
  final _inputs = <int, PartsInput>{};

  List<PartsItem> get items => List.unmodifiable(_items);

  bool _running = false;

  /// Whether a request is running.
  bool get running => _running;

  bool _stopping = false;
  bool _disposed = false;

  /// What sending every figure not yet done would cost; null if it can't be estimated now
  /// (offline, not connected, no consent).
  ///
  /// With [only], what sending that one again would cost (for "try again").
  Future<AnalysisCost?> estimate({int? only}) async {
    var min = 0.0, max = 0.0;
    for (var i = 0; i < _items.length; i++) {
      final skip =
          only != null ? i != only : _items[i].status == PartsStatus.done;
      if (skip) continue;
      final AnalysisCost? cost;
      try {
        cost = await _analyzer.estimateParts(await _input(i));
      } on Object {
        return null;
      }
      if (cost == null) return null;
      min += cost.minUsd;
      max += cost.maxUsd;
    }
    return AnalysisCost(minUsd: min, maxUsd: max);
  }

  /// Sends every figure not done yet (waiting, stopped or failed), one after another, until
  /// all are through or [stop] is called. Does nothing while running.
  Future<void> start() async {
    if (_running) return;
    _stopping = false;
    for (var i = 0; i < _items.length; i++) {
      if (_stopping || _disposed) break;
      if (_items[i].status != PartsStatus.done) await _send(i);
    }
    _markStopped();
  }

  /// Sends figure [index] again (after a failure or a stop). Does nothing while running.
  Future<void> retry(int index) async {
    if (_running || _items[index].status == PartsStatus.done) return;
    _stopping = false;
    await _send(index);
  }

  /// "Show anyway" (plan language-check; the card asked the parent gate): stores and applies the
  /// parts the language check flagged for figure [index], with no new request.
  Future<void> showAnyway(int index) async {
    if (_running) return;
    final failure = _items[index].failure;
    if (failure case AnalysisUnsuitableAnswer(kept: final FigureParts kept)) {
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
    if (_running || item.status == PartsStatus.done) return;
    final Figure? current;
    try {
      current = await read(item.figure.id);
    } on Object {
      return;
    }
    if (current == null || _running || _disposed) return;
    _inputs.remove(index);
    _items[index] =
        PartsItem(current, status: item.status, failure: item.failure);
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
      if (_items[i].status == PartsStatus.waiting) {
        _items[i] = PartsItem(_items[i].figure, status: PartsStatus.stopped);
      }
    }
    _changed();
  }

  /// The figure's sprite as stored (an RGBA PNG of its box; the analyzer lays it on white and
  /// scales it), with its name and what it is as text ([FindParts.inputOf]).
  Future<PartsInput> _input(int index) async =>
      _inputs[index] ??= await _parts.inputOf(_items[index].figure, language);

  Future<void> _send(int index, {FigureParts? flagged}) async {
    final figure = _items[index].figure;
    _running = true;
    _items[index] = PartsItem(figure, status: PartsStatus.running);
    _changed();
    // Stored even when the family left meanwhile: the answer is paid for.
    final outcome = await _parts.call(figure,
        language: language, input: () => _input(index), flagged: flagged);
    _items[index] = switch (outcome) {
      PartsStored(:final result) =>
        PartsItem(figure, status: PartsStatus.done, result: result),
      PartsFailed(:final failure) =>
        PartsItem(figure, status: PartsStatus.failed, failure: failure),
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
