// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../domain/stage_set_analysis.dart';
import 'stage_set_request.dart';

/// Lays the scenes out as one image: `drawings`' `ContactSheets.compose` (tests may replace it).
typedef ContactSheetMaker = Future<Uint8List> Function(List<Uint8List> scenes);

/// The stage set analysis on `ai_access`'s gateway (plan stage-set-drafts, Decision 4), on the
/// `vision` slot with its model and reasoning effort from the settings, like the AI scan. The
/// gateway checks consent, the key and the limits, adds the chosen audience's preamble and sends with
/// `data_collection: deny`; its failures map one to one to [StageSetAnalysisFailure]s. Only the
/// contact sheet of the painted scenes and the figures' texts are sent.
final class OpenRouterStageSetAnalyzer implements StageSetAnalyzer {
  OpenRouterStageSetAnalyzer(this._gateway, {required ContactSheetMaker sheet})
      : _sheet = sheet;

  final AiGateway _gateway;
  final ContactSheetMaker _sheet;

  /// The sheet per input, so an estimate and the request that follows lay it out once.
  final _prepared = Expando<Future<Uint8List>>();

  Future<AiRequest> _request(StageSetAnalysisInput input) async {
    final prepared = _prepared[input] ??= _sheet(input.scenes);
    final Uint8List sheet;
    try {
      sheet = await prepared;
    } on Object {
      if (identical(_prepared[input], prepared)) _prepared[input] = null;
      throw const StageSetAnalysisFailure(
          StageSetAnalysisProblem.imageUnusable);
    }
    return stageSetRequest(input, sheet);
  }

  @override
  Future<StageSetAnalysis> analyze(StageSetAnalysisInput input) async {
    final request = await _request(input);
    final AiResult result;
    try {
      result = await _gateway.complete(request);
    } on AiUnsuitableContent catch (failure) {
      // Kept (paid for, never dropped), for a parent who chooses to see it.
      final kept = failure.result;
      throw StageSetAnalysisFailure(StageSetAnalysisProblem.unsuitable,
          words: failure.words,
          audience: kept.audience.id,
          kept: parseStageSetAnswer(kept.json,
              model: kept.model,
              costUsd: kept.usage.costUsd,
              language: input.language));
    } on AiFailure catch (failure) {
      throw stageSetFailureOf(failure);
    }
    return parseStageSetAnswer(result.json,
        model: result.model,
        costUsd: result.usage.costUsd,
        language: input.language);
  }

  @override
  Future<StageSetAnalysisCost?> estimate(StageSetAnalysisInput input) async {
    final estimate = await _gateway.estimate(await _request(input));
    return estimate == null
        ? null
        : StageSetAnalysisCost(
            minUsd: estimate.minUsd, maxUsd: estimate.maxUsd);
  }
}

/// The [StageSetAnalysisFailure] for an [AiFailure], one to one.
StageSetAnalysisFailure stageSetFailureOf(AiFailure failure) =>
    switch (failure) {
      AiNotConnected() =>
        const StageSetAnalysisFailure(StageSetAnalysisProblem.notConnected),
      AiNoConsent() =>
        const StageSetAnalysisFailure(StageSetAnalysisProblem.noConsent),
      AiInvalidKey() =>
        const StageSetAnalysisFailure(StageSetAnalysisProblem.invalidKey),
      AiNoCredit() =>
        const StageSetAnalysisFailure(StageSetAnalysisProblem.noCredit),
      AiRateLimited(freeModelBusy: true, dailyLimitResetsAt: null) =>
        const StageSetAnalysisFailure(StageSetAnalysisProblem.freeModelBusy),
      AiRateLimited(:final dailyLimitResetsAt) => StageSetAnalysisFailure(
          StageSetAnalysisProblem.rateLimited,
          dailyLimitResetsAt: dailyLimitResetsAt),
      AiOffline() =>
        const StageSetAnalysisFailure(StageSetAnalysisProblem.offline),
      AiProviderUnavailable() => const StageSetAnalysisFailure(
          StageSetAnalysisProblem.providerUnavailable),
      AiModelUnsupported() =>
        const StageSetAnalysisFailure(StageSetAnalysisProblem.modelUnsupported),
      AiInvalidOutput() =>
        const StageSetAnalysisFailure(StageSetAnalysisProblem.invalidOutput),
      AiUnsuitableInput(:final findings, :final audience) =>
        StageSetAnalysisFailure(StageSetAnalysisProblem.unsuitable,
            findings: [
              for (final f in findings)
                (kind: f.origin.kind, ref: f.origin.ref, words: f.words),
            ],
            audience: audience.id),
      AiUnsuitableContent(:final words, :final result) =>
        StageSetAnalysisFailure(StageSetAnalysisProblem.unsuitable,
            words: words, audience: result.audience.id),
    };
