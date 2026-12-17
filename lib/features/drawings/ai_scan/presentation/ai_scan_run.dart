// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../library/library.dart';
import '../domain/drawing_analyzer.dart';

/// Where one picture of an AI scan stands.
enum AiScanStatus {
  /// Not sent yet.
  waiting,

  /// Its request is running.
  running,

  /// Analysed; its result is stored and applied.
  done,

  /// The request failed ([AiScanItem.failure]); "try again" sends it again.
  failed,

  /// Not sent: the family stopped the run (or left) before it was its turn.
  stopped,
}

/// One picture of an AI scan run.
final class AiScanItem {
  const AiScanItem(this.drawing,
      {this.status = AiScanStatus.waiting, this.failure, this.result});

  final Drawing drawing;
  final AiScanStatus status;
  final AnalysisFailure? failure;

  /// The stored and applied record, once [AiScanStatus.done].
  final StoredAnalysis? result;
}

/// The AI scan of one or more pictures (plan ai-scan): one request per picture, in order and in
/// the foreground, each with its own result, failure and "try again" (each costs money, so
/// nothing is retried by itself). A result is stored and applied the moment it arrives
/// (`DrawingLibrary.applyAnalysis`), so a paid answer is never lost. "Stop" (and leaving, which
/// disposes the run) ends after the running request; its answer is still stored. The caller
/// asks for consent first (`ensureAiConsent`). Images and answers are never logged.
class AiScanRun extends ChangeNotifier {
  AiScanRun({
    required List<Drawing> drawings,
    required DrawingAnalyzer analyzer,
    required DrawingLibrary library,
    required this.language,
  })  : _analyzer = analyzer,
        _library = library,
        _items = [for (final d in drawings) AiScanItem(d)];

  final DrawingAnalyzer _analyzer;
  final DrawingLibrary _library;

  /// The language the AI writes texts in ('de' or 'en').
  final String language;

  final List<AiScanItem> _items;

  /// The inputs per drawing, kept so an estimate and the request encode the picture once.
  final _inputs = <int, AnalysisInput>{};

  List<AiScanItem> get items => List.unmodifiable(_items);

  bool _running = false;

  /// Whether a request is running.
  bool get running => _running;

  bool _stopping = false;
  bool _disposed = false;

  /// Whether every picture is analysed.
  bool get allDone => _items.every((i) => i.status == AiScanStatus.done);

  /// Whether the run has begun (a picture left [AiScanStatus.waiting]).
  bool get started => _items.any((i) => i.status != AiScanStatus.waiting);

  /// Adds [drawings] not in the run yet as waiting pictures (more photos scanned meanwhile).
  /// Silent (called while the caller builds; it shows the new count anyway).
  void include(List<Drawing> drawings) {
    final known = {for (final i in _items) i.drawing.id};
    _items.addAll([
      for (final d in drawings)
        if (!known.contains(d.id)) AiScanItem(d)
    ]);
  }

  /// How many pictures aren't analysed yet.
  int get remaining =>
      _items.where((i) => i.status != AiScanStatus.done).length;

  /// What sending every picture not yet done would cost; null if it can't be estimated now
  /// (offline, not connected, no consent).
  ///
  /// With [only], what sending that one again would cost (for "try again").
  Future<AnalysisCost?> estimate({int? only}) async {
    var min = 0.0, max = 0.0;
    for (var i = 0; i < _items.length; i++) {
      final skip =
          only != null ? i != only : _items[i].status == AiScanStatus.done;
      if (skip) continue;
      final AnalysisCost? cost;
      try {
        cost = await _analyzer.estimate(await _input(i));
      } on Object {
        return null;
      }
      if (cost == null) return null;
      min += cost.minUsd;
      max += cost.maxUsd;
    }
    return AnalysisCost(minUsd: min, maxUsd: max);
  }

  /// Sends every picture not analysed yet (waiting, stopped or failed), one after another,
  /// until all are through or [stop] is called. Does nothing while running.
  Future<void> start() async {
    if (_running) return;
    _stopping = false;
    for (var i = 0; i < _items.length; i++) {
      if (_stopping || _disposed) break;
      final status = _items[i].status;
      if (status != AiScanStatus.done) {
        await _send(i);
      }
    }
    _markStopped();
  }

  /// Sends picture [index] again (after a failure or a stop). Does nothing while running.
  Future<void> retry(int index) async {
    if (_running || _items[index].status == AiScanStatus.done) return;
    _stopping = false;
    await _send(index);
  }

  /// Ends the run after the running request; the pictures not sent yet are marked stopped.
  void stop() {
    _stopping = true;
    if (!_running) _markStopped();
  }

  void _markStopped() {
    if (!_stopping) return;
    for (var i = 0; i < _items.length; i++) {
      if (_items[i].status == AiScanStatus.waiting) {
        _items[i] = AiScanItem(_items[i].drawing, status: AiScanStatus.stopped);
      }
    }
    _changed();
  }

  Future<AnalysisInput> _input(int index) async {
    if (_inputs[index] case final input?) return input;
    final drawing = _items[index].drawing;
    final bytes = await _library.drawingBytes(drawing.id);
    if (bytes == null) throw const AnalysisImageUnusable();
    return _inputs[index] = AnalysisInput(
        jpeg: bytes,
        width: drawing.widthPx,
        height: drawing.heightPx,
        language: language);
  }

  Future<void> _send(int index) async {
    final drawing = _items[index].drawing;
    _running = true;
    _items[index] = AiScanItem(drawing, status: AiScanStatus.running);
    _changed();
    AiScanItem item;
    try {
      // Nothing is paid for that couldn't be stored (architecture review A8).
      if (!await _library.canStoreAnalysis(drawing.id)) {
        throw StateError('The scan record was written by a newer version');
      }
      final analysis = await _analyzer.analyze(await _input(index));
      // Stored even when the family left meanwhile: the answer is paid for.
      final result = await _library.applyAnalysis(drawing.id, analysis);
      item = AiScanItem(drawing, status: AiScanStatus.done, result: result);
    } on AnalysisFailure catch (failure) {
      item = AiScanItem(drawing, status: AiScanStatus.failed, failure: failure);
    } on StateError {
      // The record or description it would replace is a newer version's: left as it is.
      item = AiScanItem(drawing,
          status: AiScanStatus.failed, failure: const AnalysisNotStored());
    } on Object {
      // No details are logged: they could describe the family's drawing. The drawing was
      // deleted meanwhile, or its file can't be read.
      item = AiScanItem(drawing,
          status: AiScanStatus.failed, failure: const AnalysisImageUnusable());
    }
    _items[index] = item;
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
