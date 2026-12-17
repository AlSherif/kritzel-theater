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
class FakeAnalyzer implements DrawingAnalyzer {
  FakeAnalyzer(this.answers, {this.partsAnswers = const []});

  final List<Object> answers;
  final List<Object> partsAnswers;
  final sent = <AnalysisInput>[];
  final partsSent = <PartsInput>[];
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
}

/// A parts answer with one part per label: each attached to the body by a joint, except a
/// label after `>` ("hand>0": attached to part 0, held).
FigureParts partsAnswer(List<String> labels) => FigureParts(
      formatVersion: 1,
      model: 'test/model',
      language: 'en',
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
