// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import '../../library/library_model.dart';
import 'sent_texts.dart';

/// The AI scan of a drawing (ADR-0017): one request per straightened drawing returns a rough box
/// and descriptive findings per figure; a separate request lists the parts (and the mouth, plan
/// mouths) of one cut-out figure, or of every actor of one drawing at once ([findDrawingParts],
/// the one-tap chain's choice by [oneTapPartsAsking]); another assesses one cut-out figure again
/// ([assessFigure], plan ask-the-ai-again). The cut itself stays on the device: no mask ever
/// comes from the AI.
///
/// Implemented in `data/ai/` on `ai_access`'s gateway; this file stays pure Dart.
abstract interface class DrawingAnalyzer {
  /// Scans [input]. Throws an [AnalysisFailure].
  Future<DrawingAnalysis> analyze(AnalysisInput input);

  /// What [analyze] would cost; null when it can't be estimated now (offline, not connected,
  /// no consent yet).
  Future<AnalysisCost?> estimate(AnalysisInput input);

  /// Lists the parts of the one figure in [input]. Throws an [AnalysisFailure].
  Future<FigureParts> findParts(PartsInput input);

  /// What [findParts] would cost; null when it can't be estimated now.
  Future<AnalysisCost?> estimateParts(PartsInput input);

  /// Lists the parts and the mouth of every actor in [input] in one request on the drawing
  /// (plan mouths, Decision 10): one entry per actor, in order, its boxes in 0..1 of the actor's
  /// own image (as [findParts] gives them); null for an actor the answer left out. Throws an
  /// [AnalysisFailure].
  Future<List<FigureParts?>> findDrawingParts(DrawingPartsInput input);

  /// What a parts request may cost at most before the figures exist (the one-tap gate's
  /// bound, plan mouths): with [PartsAsking.perFigure] one request for a figure, with
  /// [PartsAsking.perDrawing] one request on a drawing with [figures] actors; null when it
  /// can't be estimated now.
  Future<AnalysisCost?> estimatePartsBound(
      {required PartsAsking asking, required String language, int figures = 1});

  /// Assesses the one figure in [input] again ("Ask the AI again", plan ask-the-ai-again): its
  /// name, default role, "makes sounds", view, size class, what it is, description and tags.
  /// Throws an [AnalysisFailure].
  Future<FigureAssessment> assessFigure(FigureInput input);

  /// What [assessFigure] would cost; null when it can't be estimated now.
  Future<AnalysisCost?> estimateFigure(FigureInput input);
}

/// How the parts of a drawing's actors are asked for (plan mouths, Decision 10).
enum PartsAsking {
  /// One request per figure, on its cut-out sprite ("Find parts of figures").
  perFigure,

  /// One request per drawing: the straightened picture with the actors' boxes as text.
  perDrawing,
}

/// How the one-tap chain asks for its actors' parts: per drawing, chosen by the live check of
/// plan mouths (docs/evaluations/ai-scan.md, "Parts: the mouth": as many mouths found and
/// missed and as many parts per figure as per figure, for fewer requests and less cost). "Find
/// parts of figures" always asks per figure.
const oneTapPartsAsking = PartsAsking.perDrawing;

/// Actors one per-drawing parts request asks for at most (plan mouths): more go in further
/// requests, so an answer stays well under its token cap (8 actors × 8 parts).
const drawingPartsActors = 8;

/// Actors per picture the one-tap gate's estimate bounds the per-figure parts requests with
/// (plan mouths: the six real photos have 1 to 6); more are still asked while the run's actual
/// spend stays within the amount the parent agreed to.
const partsBoundActors = 12;

/// The languages the AI writes names, summaries and tag words in.
const analysisLanguages = {'de', 'en'};

/// Whether the parts of [figure] may be asked for: a cut-out (not a background plate) whose box
/// is at least [AnalysisLimits.minPartsLongSide] on its long side.
bool canFindParts(Figure figure) =>
    !figure.isPlate &&
    math.max(figure.box.width, figure.box.height) >=
        AnalysisLimits.minPartsLongSide;

/// What a scan or a parts request would cost, in USD: the input alone ([minUsd]) up to the full
/// output cap ([maxUsd]).
final class AnalysisCost {
  const AnalysisCost({required this.minUsd, required this.maxUsd});

  final double minUsd;
  final double maxUsd;
}

void _checkImage(Uint8List bytes, int width, int height, String language) {
  if (bytes.isEmpty) throw ArgumentError('No image');
  if (width <= 0 || height <= 0) {
    throw ArgumentError('An image has a positive size: $width × $height');
  }
  if (!analysisLanguages.contains(language)) {
    throw ArgumentError.value(language, 'language', 'must be de or en');
  }
}

/// The longest hint a scan takes, in characters (the story maker's prompt limit; plan
/// one-tap-story).
const maxScanHintLength = 1000;

/// What a scan gets: the stored straightened drawing ([jpeg], [width] × [height] pixels), the
/// app's language at scan time ('de' or 'en') and, optionally, the family's [hint] (plan
/// one-tap-story, Decision 4: the one-tap prompt, which may name figures and their roles; sent
/// as text with the picture, never stored). A blank hint is none.
final class AnalysisInput {
  AnalysisInput(
      {required this.jpeg,
      required this.width,
      required this.height,
      required this.language,
      String? hint})
      : hint = (hint == null || hint.trim().isEmpty) ? null : hint.trim() {
    _checkImage(jpeg, width, height, language);
    if ((this.hint?.runes.length ?? 0) > maxScanHintLength) {
      throw ArgumentError.value(
          hint, 'hint', 'at most $maxScanHintLength characters');
    }
  }

  final Uint8List jpeg;
  final int width;
  final int height;
  final String language;
  final String? hint;

  /// This input with [hint] (the same image and language).
  AnalysisInput withHint(String? hint) => AnalysisInput(
      jpeg: jpeg, width: width, height: height, language: language, hint: hint);
}

/// What the parts request gets: one figure cut out of the straightened drawing ([image]: its
/// sprite, PNG with transparency or an opaque JPEG, [width] × [height] pixels; transparent
/// pixels are sent as white), the app's language and, when known, the figure's [name] and
/// [what] it is.
final class PartsInput {
  PartsInput({
    required this.image,
    required this.width,
    required this.height,
    required this.language,
    this.name,
    this.what,
  }) {
    _checkImage(image, width, height, language);
  }

  final Uint8List image;
  final int width;
  final int height;
  final String language;
  final String? name;
  final String? what;
}

/// Whether [figure] may be assessed again ("Ask the AI again", plan ask-the-ai-again): by the
/// rule of [canFindParts] (a cut-out, not a plate, at least [AnalysisLimits.minPartsLongSide]
/// on its long side: a smaller figure's assessment would be guesswork, as its parts were).
bool canAssessFigure(Figure figure) => canFindParts(figure);

/// What the per-figure assessment gets (plan ask-the-ai-again): one figure as it is cut now
/// ([image]: its sprite, PNG with transparency or an opaque JPEG, [width] × [height] pixels;
/// transparent pixels are sent as white, as for [PartsInput]), the app's language and, when
/// known, the figure's current [name] and [what] it is (the family's or the AI's, sent as text).
final class FigureInput {
  FigureInput({
    required this.image,
    required this.width,
    required this.height,
    required this.language,
    this.name,
    this.what,
  }) {
    _checkImage(image, width, height, language);
  }

  final Uint8List image;
  final int width;
  final int height;
  final String language;
  final String? name;
  final String? what;
}

/// One actor of a [DrawingPartsInput]: its [box] in 0..1 of the drawing and, when known, its
/// [name] and [what] it is.
final class PartsActor {
  const PartsActor({required this.box, this.name, this.what});

  final NormRect box;
  final String? name;
  final String? what;
}

/// What the per-drawing parts request gets (plan mouths, Decision 10): the stored straightened
/// drawing ([jpeg], [width] × [height] pixels), the app's language and its [actors] (at least
/// one).
final class DrawingPartsInput {
  DrawingPartsInput({
    required this.jpeg,
    required this.width,
    required this.height,
    required this.language,
    required List<PartsActor> actors,
  }) : actors = List.unmodifiable(actors) {
    _checkImage(jpeg, width, height, language);
    if (actors.isEmpty) throw ArgumentError('No actors');
  }

  final Uint8List jpeg;
  final int width;
  final int height;
  final String language;
  final List<PartsActor> actors;
}

/// Why a scan or a parts request failed. Nothing is retried automatically: each call may cost
/// money, so the screen offers "try again".
sealed class AnalysisFailure implements Exception {
  const AnalysisFailure();
}

/// No AI account is connected on this device.
final class AnalysisNotConnected extends AnalysisFailure {
  const AnalysisNotConnected();
}

/// The parent hasn't given the current consent: nothing was sent.
final class AnalysisNoConsent extends AnalysisFailure {
  const AnalysisNoConsent();
}

/// The provider doesn't accept the key: reconnect.
final class AnalysisInvalidKey extends AnalysisFailure {
  const AnalysisInvalidKey();
}

/// The key's limit or the account's credit is used up.
final class AnalysisNoCredit extends AnalysisFailure {
  const AnalysisNoCredit();
}

/// Too many requests: try again later; with [dailyLimitResetsAt], the free models' daily limit
/// is used up until then (UTC); with [freeModelBusy], a free model's provider is busy.
final class AnalysisRateLimited extends AnalysisFailure {
  const AnalysisRateLimited(
      {this.dailyLimitResetsAt, this.freeModelBusy = false});

  final DateTime? dailyLimitResetsAt;
  final bool freeModelBusy;
}

/// No network.
final class AnalysisOffline extends AnalysisFailure {
  const AnalysisOffline();
}

/// The provider or the model is down, timed out or answered with an error.
final class AnalysisProviderUnavailable extends AnalysisFailure {
  const AnalysisProviderUnavailable();
}

/// The chosen model can't handle the request: choose another model.
final class AnalysisModelUnsupported extends AnalysisFailure {
  const AnalysisModelUnsupported();
}

/// The answer couldn't be read.
final class AnalysisInvalidOutput extends AnalysisFailure {
  const AnalysisInvalidOutput();
}

/// The drawing or figure couldn't be prepared for sending (not a readable image, a pixel format
/// the preparation doesn't handle, or too large even at low quality); nothing was sent.
final class AnalysisImageUnusable extends AnalysisFailure {
  const AnalysisImageUnusable();
}

/// The answer came but couldn't be stored: the record or the description it would replace was
/// written by a newer app version and is left as it is (architecture review A8).
final class AnalysisNotStored extends AnalysisFailure {
  const AnalysisNotStored();
}

/// The request held words not suitable for the [audience] (an audience id; plan language-check):
/// nothing was sent. [findings] name each place ([ScanTextKind]) and its words.
final class AnalysisUnsuitableInput extends AnalysisFailure {
  AnalysisUnsuitableInput(List<ScanFlaggedText> findings,
      {required this.audience})
      : findings = List.unmodifiable(findings);

  final List<ScanFlaggedText> findings;
  final String audience;
}

/// The answer still held words not suitable for the [audience] after the gateway's word retry
/// ([words]); [kept] is what it says, read as the request's result would be (a
/// `DrawingAnalysis`, `FigureParts`, a list of them or a `FigureAssessment`; null when it
/// couldn't be read): paid for, never dropped, for a parent who chooses to see it.
final class AnalysisUnsuitableAnswer extends AnalysisFailure {
  AnalysisUnsuitableAnswer(List<String> words,
      {required this.audience, this.kept})
      : words = List.unmodifiable(words);

  final List<String> words;
  final String audience;
  final Object? kept;
}
