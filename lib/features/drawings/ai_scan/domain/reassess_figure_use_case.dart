// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../library/library_model.dart';
import 'drawing_analyzer.dart';

/// How asking the AI again about one figure ended ([ReassessFigure.call]).
sealed class ReassessOutcome {
  const ReassessOutcome();
}

/// The answer came and is stored and applied as [record]; [figure] and [description] are the
/// figure and its description as stored after it, [changed] how many of their fields the
/// answer changed.
final class Reassessed extends ReassessOutcome {
  const Reassessed(this.record, this.figure, this.description,
      {this.changed = 0});

  final StoredAssessment record;
  final Figure figure;
  final FigureDescription? description;
  final int changed;
}

/// The request failed with [failure] (nothing is retried by itself: each request may cost
/// money); the figure keeps its values.
final class ReassessFailed extends ReassessOutcome {
  const ReassessFailed(this.failure);

  final AnalysisFailure failure;
}

/// "Ask the AI again" about one figure as a use case (ADR-0002 amendment; plan
/// ask-the-ai-again): the figure as it is cut now, with its current name and what it is, is
/// checked to be storable, sent, then stored and applied the moment the answer arrives
/// (`DrawingLibrary.applyFigureAssessment`: the family's values win), so a paid answer is never
/// lost, even when the caller left meanwhile. The caller asks for consent and the cost gate
/// first (`ensureAiSend`); each send is the family's tap, never automatic after an edit. Images
/// and answers are never logged.
final class ReassessFigure {
  const ReassessFigure(
      {required DrawingAnalyzer analyzer, required DrawingLibrary library})
      : _analyzer = analyzer,
        _library = library;

  final DrawingAnalyzer _analyzer;
  final DrawingLibrary _library;

  /// What the request gets for [figure]: its stored sprite (the analyzer lays it on white and
  /// scales it), the [language], its current name and, only when the family set it, what it is,
  /// as stored now. An AI's earlier "what" isn't sent: the model repeats a "what" it is sent
  /// word for word instead of looking again (the live check, `docs/evaluations/ai-scan.md`,
  /// "Asking again for one figure"). Throws [AnalysisImageUnusable] when the sprite is gone.
  Future<FigureInput> inputOf(Figure figure, String language) async {
    final current = await _library.figure(figure.id) ?? figure;
    final sprite = await _library.spriteBytes(figure.id);
    if (sprite == null) throw const AnalysisImageUnusable();
    final description = (await _library.figureMetadata(figure.id))?.description;
    return FigureInput(
      image: sprite,
      width: current.box.width,
      height: current.box.height,
      language: language,
      name: current.name,
      what: description != null &&
              description.editedByFamily.contains(FigureDescriptionField.what)
          ? description.what
          : null,
    );
  }

  /// What asking [input] would cost; null when it can't be estimated now or the input can't be
  /// prepared.
  Future<AnalysisCost?> estimate(Future<FigureInput> Function() input) async {
    try {
      return await _analyzer.estimateFigure(await input());
    } on Object {
      return null;
    }
  }

  /// Asks the AI again about [figure] (with [input] when the caller keeps it, else [inputOf] in
  /// [language]) and stores and applies the answer.
  Future<ReassessOutcome> call(Figure figure,
      {required String language,
      Future<FigureInput> Function()? input,
      FigureAssessment? flagged}) async {
    try {
      if (!canAssessFigure(figure)) throw const AnalysisImageUnusable();
      // Nothing is paid for that couldn't be stored (architecture review A8).
      if (!await _library.canStoreAssessment(figure.id)) {
        throw const AnalysisNotStored();
      }
      // With [flagged] (plan language-check, "Show anyway") nothing is sent: the kept answer.
      final assessment = flagged ??
          await _analyzer
              .assessFigure(await (input ?? () => inputOf(figure, language))());
      final before = await _library.figure(figure.id);
      final described = (await _library.figureMetadata(figure.id))?.description;
      // Stored even when the family left meanwhile: the answer is paid for.
      final StoredAssessment record;
      try {
        record = await _library.applyFigureAssessment(figure.id, assessment);
      } on StateError {
        // Only a newer version's record written meanwhile is "not stored"; any other state
        // error is an ordinary failure the family may try again.
        if (!await _library.canStoreAssessment(figure.id)) {
          throw const AnalysisNotStored();
        }
        rethrow;
      }
      final stored = await _library.figure(figure.id);
      if (before == null || stored == null) {
        throw ArgumentError('Deleted meanwhile');
      }
      final description =
          (await _library.figureMetadata(figure.id))?.description;
      final descriptionChanged = switch ((described, description)) {
        (_, null) => 0,
        (null, final after?) =>
          FigureDescriptionField.values.where(after.has).length,
        (final was?, final after?) => was.changedFields(after).length,
      };
      return Reassessed(record, stored, description,
          changed: before.changedFields(stored).length + descriptionChanged);
    } on AnalysisFailure catch (failure) {
      return ReassessFailed(failure);
    } on Object {
      // No details are logged: they could describe the family's drawing. The figure was
      // deleted meanwhile, or its file can't be read.
      return const ReassessFailed(AnalysisImageUnusable());
    }
  }
}
