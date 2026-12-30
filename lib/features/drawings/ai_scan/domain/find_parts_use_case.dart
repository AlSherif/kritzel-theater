// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../../library/library_model.dart';
import 'drawing_analyzer.dart';

/// How the parts request of one figure ended ([FindParts.call]).
sealed class PartsOutcome {
  const PartsOutcome();
}

/// The answer came and is stored and applied as [result].
final class PartsStored extends PartsOutcome {
  const PartsStored(this.result);

  final StoredParts result;
}

/// The request failed with [failure] (nothing is retried by itself: each request may cost
/// money); the figure keeps the parts it had.
final class PartsFailed extends PartsOutcome {
  const PartsFailed(this.failure);

  final AnalysisFailure failure;
}

/// What [FindParts.forActors] did: the outcome per actor it asked (in the order given; an actor
/// left out by [FindParts.forActors]' budget or stop has none) and what the answers cost.
final class ActorsParts {
  ActorsParts(Map<FigureId, PartsOutcome> outcomes,
      {required this.spentUsd, this.skipped = 0, this.stopped = false})
      : outcomes = Map.unmodifiable(outcomes);

  final Map<FigureId, PartsOutcome> outcomes;

  /// What the answers cost (their usage; an answer without one counts its estimate's maximum).
  final double spentUsd;

  /// Actors left without parts because the next request could pass the budget.
  final int skipped;

  /// Whether a stop ended it before every actor was asked.
  final bool stopped;

  /// The actors whose parts (and mouth) are stored.
  int get found => outcomes.values.whereType<PartsStored>().length;

  /// The actors whose request failed.
  int get failed => outcomes.values.whereType<PartsFailed>().length;
}

/// Finding a figure's parts and mouth with the AI as a use case (ADR-0002 amendment; plan
/// mouths): one figure ([call], "Find parts of figures" and the one-tap chain asking per figure)
/// or every actor of one drawing ([forActors], the one-tap chain). Each answer is checked to be
/// storable, sent, then stored and applied the moment it arrives (`DrawingLibrary.applyParts`),
/// so a paid answer is never lost. The caller asks for consent and the cost gate first. Images
/// and answers are never logged.
final class FindParts {
  const FindParts(
      {required DrawingAnalyzer analyzer, required DrawingLibrary library})
      : _analyzer = analyzer,
        _library = library;

  final DrawingAnalyzer _analyzer;
  final DrawingLibrary _library;

  /// What the parts request gets for [figure]: its stored sprite (the analyzer lays it on white
  /// and scales it), the [language] and its name and what it is. Throws [AnalysisImageUnusable]
  /// when the sprite is gone.
  Future<PartsInput> inputOf(Figure figure, String language) async {
    final sprite = await _library.spriteBytes(figure.id);
    if (sprite == null) throw const AnalysisImageUnusable();
    final description = (await _library.figureMetadata(figure.id))?.description;
    return PartsInput(
      image: sprite,
      width: figure.box.width,
      height: figure.box.height,
      language: language,
      name: figure.name,
      what: description?.what,
    );
  }

  /// What asking [input] would cost; null when it can't be estimated now or the input can't be
  /// prepared.
  Future<AnalysisCost?> estimate(Future<PartsInput> Function() input) async {
    try {
      return await _analyzer.estimateParts(await input());
    } on Object {
      return null;
    }
  }

  /// What the parts of one picture's actors may cost at most before they exist (the one-tap
  /// gate, plan mouths, Decision 5): the requests for [partsBoundActors] actors at their
  /// largest answers (one per figure, or one per [drawingPartsActors] per drawing); null when it
  /// can't be estimated now.
  Future<double?> boundUsd(
      {required String language,
      PartsAsking asking = oneTapPartsAsking}) async {
    try {
      final perRequest = asking == PartsAsking.perFigure
          ? 1
          : math.min(drawingPartsActors, partsBoundActors);
      final cost = await _analyzer.estimatePartsBound(
          asking: asking, language: language, figures: perRequest);
      if (cost == null) return null;
      return cost.maxUsd * (partsBoundActors / perRequest).ceil();
    } on Object {
      return null;
    }
  }

  /// Asks for the parts of [figure] (with [input] when the caller keeps it, else [inputOf] in
  /// [language]) and stores and applies the answer. With [flagged] (plan language-check, "Show
  /// anyway") nothing is sent: the kept answer is stored and applied.
  Future<PartsOutcome> call(Figure figure,
      {required String language,
      Future<PartsInput> Function()? input,
      FigureParts? flagged}) async {
    try {
      // Nothing is paid for that couldn't be stored (architecture review A8).
      if (!await _library.canStoreParts(figure.id)) {
        throw StateError('The parts were written by a newer version');
      }
      final parts = flagged ??
          await _analyzer
              .findParts(await (input ?? () => inputOf(figure, language))());
      // Stored even when the family left meanwhile: the answer is paid for.
      return PartsStored(await _library.applyParts(figure.id, parts));
    } on AnalysisFailure catch (failure) {
      return PartsFailed(failure);
    } on StateError {
      // The record or description it would replace is a newer version's: left as it is.
      return const PartsFailed(AnalysisNotStored());
    } on Object {
      // No details are logged: they could describe the family's drawing. The figure was
      // deleted meanwhile, or its file can't be read.
      return const PartsFailed(AnalysisImageUnusable());
    }
  }

  /// The actors among [figures] whose parts the one-tap chain asks for, as stored now (the AI
  /// scan's roles are applied after the save): taken out of the plate (default role not
  /// fixed) and big enough ([isPartsActor]).
  Future<List<Figure>> actorsOf(List<Figure> figures) async => [
        for (final saved in figures)
          if (await _library.figure(saved.id) case final figure?
              when isPartsActor(figure))
            figure,
      ];

  /// The actors of [drawing]'s saved figures ([actorsOf]) that have no parts record yet (plan
  /// one-tap-from-anywhere: a one-tap run on a saved picture asks only for these).
  Future<List<Figure>> actorsWithoutParts(DrawingId drawing) async => [
        for (final figure in await _library.figures(drawing: drawing))
          if (isPartsActor(figure) &&
              await _library.partsRecord(figure.id) == null)
            figure,
      ];

  /// Asks for the parts of [actors] of [drawing] by [asking], while the answers' cost stays
  /// within [budgetUsd] (null: no limit; an actor whose request could pass it is left without
  /// parts, [ActorsParts.skipped]); [cancelled] ends it after the running request. Per figure:
  /// one request each, in order, a failure leaves that figure without parts and the next goes
  /// on. Per drawing: one request for up to [drawingPartsActors] of them at a time, each answer
  /// stored per figure as a per-figure answer is.
  Future<ActorsParts> forActors(Drawing drawing, List<Figure> actors,
      {required String language,
      PartsAsking asking = oneTapPartsAsking,
      double? budgetUsd,
      bool Function()? cancelled}) async {
    if (actors.isEmpty) return ActorsParts(const {}, spentUsd: 0);
    return switch (asking) {
      PartsAsking.perFigure => _perFigure(actors,
          language: language, budgetUsd: budgetUsd, cancelled: cancelled),
      PartsAsking.perDrawing => _perDrawing(drawing, actors,
          language: language, budgetUsd: budgetUsd, cancelled: cancelled),
    };
  }

  Future<ActorsParts> _perFigure(List<Figure> actors,
      {required String language,
      double? budgetUsd,
      bool Function()? cancelled}) async {
    final outcomes = <FigureId, PartsOutcome>{};
    var spent = 0.0;
    for (final (i, figure) in actors.indexed) {
      if (cancelled?.call() ?? false) {
        return ActorsParts(outcomes, spentUsd: spent, stopped: true);
      }
      final PartsInput prepared;
      try {
        prepared = await inputOf(figure, language);
      } on AnalysisFailure catch (failure) {
        // This figure can't be sent (its sprite is gone): the next one goes on.
        outcomes[figure.id] = PartsFailed(failure);
        continue;
      } on Object {
        outcomes[figure.id] = const PartsFailed(AnalysisImageUnusable());
        continue;
      }
      Future<PartsInput> input() async => prepared;
      final most = (await estimate(input))?.maxUsd;
      if (budgetUsd != null && (most == null || spent + most > budgetUsd)) {
        return ActorsParts(outcomes,
            spentUsd: spent, skipped: actors.length - i);
      }
      final outcome = await call(figure, language: language, input: input);
      outcomes[figure.id] = outcome;
      spent += switch (outcome) {
        PartsStored(:final result) => result.result.costUsd ?? most ?? 0,
        // An answer that came but couldn't be read was paid for: counted at its maximum. A
        // request that failed before an answer costs nothing.
        PartsFailed(failure: AnalysisInvalidOutput()) => most ?? 0,
        PartsFailed() => 0,
      };
    }
    return ActorsParts(outcomes, spentUsd: spent);
  }

  Future<ActorsParts> _perDrawing(Drawing drawing, List<Figure> actors,
      {required String language,
      double? budgetUsd,
      bool Function()? cancelled}) async {
    final outcomes = <FigureId, PartsOutcome>{};
    var spent = 0.0;
    try {
      final storable = <Figure>[];
      for (final figure in actors) {
        if (await _library.canStoreParts(figure.id)) {
          storable.add(figure);
        } else {
          outcomes[figure.id] = const PartsFailed(AnalysisNotStored());
        }
      }
      if (storable.isEmpty) return ActorsParts(outcomes, spentUsd: 0);
      final bytes = await _library.drawingBytes(drawing.id);
      if (bytes == null) throw const AnalysisImageUnusable();
      // A few actors per request, so one answer stays well under its token cap.
      for (var from = 0; from < storable.length; from += drawingPartsActors) {
        if (cancelled?.call() ?? false) {
          return ActorsParts(outcomes, spentUsd: spent, stopped: true);
        }
        final chunk = storable.sublist(
            from, math.min(storable.length, from + drawingPartsActors));
        final input = DrawingPartsInput(
          jpeg: bytes,
          width: drawing.widthPx,
          height: drawing.heightPx,
          language: language,
          actors: [
            for (final figure in chunk)
              PartsActor(
                box: _boxIn(figure.box, drawing),
                name: figure.name,
                what: (await _library.figureMetadata(figure.id))
                    ?.description
                    ?.what,
              ),
          ],
        );
        double? most;
        try {
          most = (await _analyzer.estimatePartsBound(
                  asking: PartsAsking.perDrawing,
                  language: language,
                  figures: chunk.length))
              ?.maxUsd;
        } on Object {
          most = null;
        }
        if (budgetUsd != null && (most == null || spent + most > budgetUsd)) {
          return ActorsParts(outcomes,
              spentUsd: spent, skipped: storable.length - from);
        }
        final List<FigureParts?> answers;
        try {
          answers = await _analyzer.findDrawingParts(input);
        } on AnalysisFailure catch (failure) {
          for (final figure in chunk) {
            outcomes[figure.id] = PartsFailed(failure);
          }
          // An answer that came but couldn't be read was paid for: counted at its maximum.
          if (failure is AnalysisInvalidOutput) spent += most ?? 0;
          continue;
        }
        // The request is paid once, whatever became of its entries: its reported cost (the
        // answered figures' shares), else its estimate's maximum.
        final answered = answers.nonNulls.toList();
        final reported =
            answered.isEmpty || answered.any((parts) => parts.costUsd == null)
                ? null
                : answered.fold(0.0, (sum, parts) => sum + parts.costUsd!);
        spent += reported ?? most ?? 0;
        for (final (i, figure) in chunk.indexed) {
          final parts = i < answers.length ? answers[i] : null;
          if (parts == null) {
            // Left out by the answer: no parts for it, nothing else changes.
            outcomes[figure.id] = const PartsFailed(AnalysisInvalidOutput());
            continue;
          }
          try {
            outcomes[figure.id] =
                PartsStored(await _library.applyParts(figure.id, parts));
          } on StateError {
            outcomes[figure.id] = const PartsFailed(AnalysisNotStored());
          } on Object {
            outcomes[figure.id] = const PartsFailed(AnalysisImageUnusable());
          }
        }
      }
      return ActorsParts(outcomes, spentUsd: spent);
    } on AnalysisFailure catch (failure) {
      return ActorsParts({
        ...outcomes,
        for (final figure in actors)
          if (!outcomes.containsKey(figure.id)) figure.id: PartsFailed(failure),
      }, spentUsd: spent);
    } on Object {
      return ActorsParts({
        ...outcomes,
        for (final figure in actors)
          if (!outcomes.containsKey(figure.id))
            figure.id: const PartsFailed(AnalysisImageUnusable()),
      }, spentUsd: spent);
    }
  }

  /// [box] (pixels of the stored drawing) in 0..1 of [drawing].
  static NormRect _boxIn(PixelBox box, Drawing drawing) {
    double x(int px) => (px / drawing.widthPx).clamp(0.0, 1.0);
    double y(int px) => (px / drawing.heightPx).clamp(0.0, 1.0);
    final x0 = x(box.x), y0 = y(box.y);
    return NormRect(x0, y0, math.max(x(box.x + box.width), x0 + 1e-6),
        math.max(y(box.y + box.height), y0 + 1e-6));
  }
}
