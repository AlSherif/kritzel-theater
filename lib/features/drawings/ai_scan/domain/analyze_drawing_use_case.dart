// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../library/library_model.dart';
import 'drawing_analyzer.dart';

/// How the AI scan of one drawing ended ([AnalyzeDrawing.call]).
sealed class AnalyzeOutcome {
  const AnalyzeOutcome();
}

/// The answer came and is stored and applied as [result].
final class Analysed extends AnalyzeOutcome {
  const Analysed(this.result);

  final StoredAnalysis result;
}

/// The scan failed with [failure]; nothing is retried by itself (each request may cost money).
final class AnalyzeFailed extends AnalyzeOutcome {
  const AnalyzeFailed(this.failure);

  final AnalysisFailure failure;
}

/// The AI scan of one drawing as a use case (ADR-0002 amendment, ADR-0017 amendment "The scan's
/// steps are use cases"): what it would cost ([estimate]) and the scan itself ([call]): checked
/// that its answer can be stored, sent, then stored and applied the moment it arrives, so a paid
/// answer is never lost, even when the caller left meanwhile. The caller asks for consent and
/// the cost gate first (`ensureAiSend`). Images and answers are never logged.
///
/// `AiScanRun` calls it per picture (its list, stop and "try again" stay in the run); the
/// one-tap chain (plan one-tap-story) calls it for its one drawing.
final class AnalyzeDrawing {
  const AnalyzeDrawing(
      {required DrawingAnalyzer analyzer, required DrawingLibrary library})
      : _analyzer = analyzer,
        _library = library;

  final DrawingAnalyzer _analyzer;
  final DrawingLibrary _library;

  /// What the scan gets for [drawing]: its stored straightened image, the [language] the AI
  /// writes in and the family's [hint] (plan one-tap-story). Throws [AnalysisImageUnusable]
  /// when the image is gone.
  Future<AnalysisInput> inputOf(Drawing drawing, String language,
      {String? hint}) async {
    final bytes = await _library.drawingBytes(drawing.id);
    if (bytes == null) throw const AnalysisImageUnusable();
    return AnalysisInput(
        jpeg: bytes,
        width: drawing.widthPx,
        height: drawing.heightPx,
        language: language,
        hint: hint);
  }

  /// What scanning [input] would cost; null when it can't be estimated now (offline, not
  /// connected, no consent) or the input can't be prepared.
  Future<AnalysisCost?> estimate(Future<AnalysisInput> Function() input) async {
    try {
      return await _analyzer.estimate(await input());
    } on Object {
      return null;
    }
  }

  /// Scans [drawing] (with [input] when the caller keeps it, else [inputOf] in [language]) and
  /// stores and applies the answer. With [flagged] (plan language-check, "Show anyway": the
  /// answer the language check flagged, kept in [AnalysisUnsuitableAnswer]) nothing is sent:
  /// that answer is stored and applied.
  Future<AnalyzeOutcome> call(Drawing drawing,
      {required String language,
      Future<AnalysisInput> Function()? input,
      DrawingAnalysis? flagged}) async {
    try {
      // Nothing is paid for that couldn't be stored (architecture review A8).
      if (!await _library.canStoreAnalysis(drawing.id)) {
        throw StateError('The scan record was written by a newer version');
      }
      final analysis = flagged ??
          await _analyzer
              .analyze(await (input ?? () => inputOf(drawing, language))());
      // Stored even when the family left meanwhile: the answer is paid for.
      return Analysed(await _library.applyAnalysis(drawing.id, analysis));
    } on AnalysisFailure catch (failure) {
      return AnalyzeFailed(failure);
    } on StateError {
      // The record or description it would replace is a newer version's: left as it is.
      return const AnalyzeFailed(AnalysisNotStored());
    } on Object {
      // No details are logged: they could describe the family's drawing. The drawing was
      // deleted meanwhile, or its file can't be read.
      return const AnalyzeFailed(AnalysisImageUnusable());
    }
  }
}
