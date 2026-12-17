// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/drawings/domain/drawing_analysis.dart';

/// Shared by the AI scan tests (`ai_scan_test.dart`, `scan_screen_test.dart`): a fake
/// analyzer (no request leaves the test) and the stored consent.

/// The consent as `ai_access` stores it, for the default provider.
const aiTestConsent = <String, Object>{
  'ai_access.consent.version': 1,
  'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
  'ai_access.consent.provider': 'https://openrouter.ai/api/v1',
};

/// Answers with [answers] in turn (a [DrawingAnalysis] or an [AnalysisFailure] to throw); a
/// [gate] holds each answer until it is completed. Counts what was sent.
class FakeAnalyzer implements DrawingAnalyzer {
  FakeAnalyzer(this.answers);

  final List<Object> answers;
  final sent = <AnalysisInput>[];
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
  Future<FigureParts> findParts(PartsInput input) => throw UnimplementedError();

  @override
  Future<AnalysisCost?> estimateParts(PartsInput input) =>
      throw UnimplementedError();
}

DrawingAnalysis analysis(List<FigureFinding> figures, {String title = 'Hi'}) =>
    DrawingAnalysis(
        formatVersion: 2,
        model: 'test/model',
        language: 'en',
        drawing: DrawingFindings(title: title),
        figures: figures);
