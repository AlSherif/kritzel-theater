// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';

/// Shared by the AI scan and parts tests (`ai_scan_test.dart`, `scan_screen_test.dart`,
/// `figure_parts_test.dart`): a fake
/// analyzer (no request leaves the test) and the stored consent.

/// The consent as `ai_access` stores it, for the default provider.
const aiTestConsent = <String, Object>{
  'ai_access.consent.version': 1,
  'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
  'ai_access.consent.provider': 'https://openrouter.ai/api/v1',
};

/// Answers with [answers] in turn (a [DrawingAnalysis] or an [AnalysisFailure] to throw); a
/// [gate] holds each answer until it is completed. Counts what was sent.
/// The parts requests answer with [partsAnswers] in turn (a [FigureParts] or an
/// [AnalysisFailure]); [partsSent] counts them.
/// The per-drawing requests answer with [drawingPartsAnswers] in turn (a `List<FigureParts?>` or
/// an [AnalysisFailure]); [drawingPartsSent] counts them.
/// The assessments answer with [assessmentAnswers] in turn (a [FigureAssessment] or an
/// [AnalysisFailure]); [assessmentsSent] counts them.
class FakeAnalyzer implements DrawingAnalyzer {
  FakeAnalyzer(this.answers,
      {this.partsAnswers = const [],
      this.drawingPartsAnswers = const [],
      this.assessmentAnswers = const []});

  final List<Object> answers;
  final List<Object> partsAnswers;
  final List<Object> drawingPartsAnswers;
  final List<Object> assessmentAnswers;
  final sent = <AnalysisInput>[];
  final partsSent = <PartsInput>[];
  final drawingPartsSent = <DrawingPartsInput>[];
  final assessmentsSent = <FigureInput>[];
  int estimates = 0;
  Completer<void>? gate;

  @override
  Future<DrawingAnalysis> analyze(AnalysisInput input) async {
    sent.add(input);
    final answer = answers[(sent.length - 1) % answers.length];
    if (gate case final gate?) await gate.future;
    if (answer is AnalysisFailure) throw answer;
    return answer as DrawingAnalysis;
  }

  @override
  Future<AnalysisCost?> estimate(AnalysisInput input) async {
    estimates++;
    return const AnalysisCost(minUsd: 0.002, maxUsd: 0.004);
  }

  @override
  Future<FigureParts> findParts(PartsInput input) async {
    partsSent.add(input);
    final answer = partsAnswers[(partsSent.length - 1) % partsAnswers.length];
    if (gate case final gate?) await gate.future;
    if (answer is AnalysisFailure) throw answer;
    return answer as FigureParts;
  }

  @override
  Future<AnalysisCost?> estimateParts(PartsInput input) async {
    estimates++;
    return const AnalysisCost(minUsd: 0.001, maxUsd: 0.002);
  }

  @override
  Future<List<FigureParts?>> findDrawingParts(DrawingPartsInput input) async {
    drawingPartsSent.add(input);
    final answer = drawingPartsAnswers[
        (drawingPartsSent.length - 1) % drawingPartsAnswers.length];
    if (gate case final gate?) await gate.future;
    if (answer is AnalysisFailure) throw answer;
    return answer as List<FigureParts?>;
  }

  /// What [estimatePartsBound] answers (null: can't be estimated).
  AnalysisCost? partsBound = const AnalysisCost(minUsd: 0.001, maxUsd: 0.002);

  @override
  Future<AnalysisCost?> estimatePartsBound(
      {required PartsAsking asking,
      required String language,
      int figures = 1}) async {
    estimates++;
    return partsBound;
  }

  @override
  Future<FigureAssessment> assessFigure(FigureInput input) async {
    assessmentsSent.add(input);
    final answer = assessmentAnswers[
        (assessmentsSent.length - 1) % assessmentAnswers.length];
    if (gate case final gate?) await gate.future;
    if (answer is AnalysisFailure) throw answer;
    if (answer is Error) throw answer;
    return answer as FigureAssessment;
  }

  /// What [estimateFigure] answers (null: can't be estimated).
  AnalysisCost? figureEstimate =
      const AnalysisCost(minUsd: 0.001, maxUsd: 0.003);

  @override
  Future<AnalysisCost?> estimateFigure(FigureInput input) async {
    estimates++;
    return figureEstimate;
  }
}

/// An assessment answering [finding] (model `test/model`, English); [costUsd] what it charged.
FigureAssessment assessmentAnswer(FigureFinding finding, {double? costUsd}) =>
    FigureAssessment(
        formatVersion: 1,
        model: 'test/model',
        costUsd: costUsd,
        language: 'en',
        finding: finding);

/// A parts answer with one part per label: each attached to the body by a joint, except a
/// label after `>` ("hand>0": attached to part 0, held).
/// With [mouth], the figure's mouth; [costUsd] what it charged.
FigureParts partsAnswer(List<String> labels,
        {NormRect? mouth, double? costUsd}) =>
    FigureParts(
      formatVersion: 2,
      model: 'test/model',
      costUsd: costUsd,
      language: 'en',
      mouth: mouth,
      parts: [
        for (final (i, label) in labels.indexed)
          PartFinding(
            label: label.split('>').first,
            summary: 'The ${label.split('>').first}',
            box: NormRect(0.1 * i, 0.1, 0.1 * i + 0.3, 0.5),
            attach: NormPoint(0.1 * i + 0.15, 0.45),
            attachedTo:
                label.contains('>') ? int.parse(label.split('>').last) : null,
            link: label.contains('>') ? PartLink.held : PartLink.joint,
          ),
      ],
    );

DrawingAnalysis analysis(List<FigureFinding> figures, {String title = 'Hi'}) =>
    DrawingAnalysis(
        formatVersion: 2,
        model: 'test/model',
        language: 'en',
        drawing: DrawingFindings(title: title),
        figures: figures);
