// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../../library/library.dart';
import '../../domain/drawing_analyzer.dart';
import '../imaging/opencv_ai_image.dart';
import 'parts_request.dart';
import 'parts_response.dart';
import 'scan_request.dart';
import 'scan_response.dart';

/// Prepares an image for the AI: scaled to [maxLongSide], JPEG, transparency on white with
/// [onWhite] (tests may replace it).
typedef AiImagePreparer = Future<Uint8List> Function(Uint8List image,
    {required int maxLongSide, bool onWhite});

/// The AI scan on `ai_access`'s gateway (ADR-0017), both requests on the `vision` slot. The
/// gateway checks consent, the key and the limits, adds the kid-safe preamble and sends with
/// `data_collection: deny`; its failures map one to one to [AnalysisFailure]s. Only the
/// straightened drawing (scaled to a long side of [scanMaxLongSide]) or one figure cut from it
/// (laid on white, [partsMaxLongSide]) is ever sent.
final class OpenRouterDrawingAnalyzer implements DrawingAnalyzer {
  OpenRouterDrawingAnalyzer(this._gateway, {AiImagePreparer? prepare})
      : _prepare = prepare ?? aiImage;

  final AiGateway _gateway;
  final AiImagePreparer _prepare;

  /// The prepared image per input, so an estimate and the request that follows encode once.
  final _prepared = Expando<Future<Uint8List>>();

  /// The prepared image of [input], encoded once; a preparation that fails is
  /// [AnalysisImageUnusable] and isn't kept, so trying again prepares anew.
  Future<Uint8List> _image(
      Object input, Future<Uint8List> Function() prepare) async {
    final prepared = _prepared[input] ??= prepare();
    try {
      return await prepared;
    } on Object {
      if (identical(_prepared[input], prepared)) _prepared[input] = null;
      throw const AnalysisImageUnusable();
    }
  }

  Future<AiRequest> _scanRequest(AnalysisInput input) async => scanRequest(
      await _image(
          input, () => _prepare(input.jpeg, maxLongSide: scanMaxLongSide)),
      input.language,
      hint: input.hint);

  Future<AiRequest> _partsRequest(PartsInput input) async => partsRequest(
        await _image(
            input,
            () => _prepare(input.image,
                maxLongSide: partsMaxLongSide, onWhite: true)),
        input.language,
        name: input.name,
        what: input.what,
      );

  @override
  Future<DrawingAnalysis> analyze(AnalysisInput input) async {
    final result = await _complete(await _scanRequest(input));
    return parseScan(result.json,
        model: result.model,
        costUsd: result.usage.costUsd,
        language: input.language);
  }

  @override
  Future<AnalysisCost?> estimate(AnalysisInput input) async =>
      _cost(await _gateway.estimate(await _scanRequest(input)));

  @override
  Future<FigureParts> findParts(PartsInput input) async {
    final result = await _complete(await _partsRequest(input));
    return parseParts(result.json,
        model: result.model,
        costUsd: result.usage.costUsd,
        language: input.language);
  }

  @override
  Future<AnalysisCost?> estimateParts(PartsInput input) async =>
      _cost(await _gateway.estimate(await _partsRequest(input)));

  Future<AiResult> _complete(AiRequest request) async {
    try {
      return await _gateway.complete(request);
    } on AiFailure catch (failure) {
      throw analysisFailureOf(failure);
    }
  }

  static AnalysisCost? _cost(CostEstimate? estimate) => estimate == null
      ? null
      : AnalysisCost(minUsd: estimate.minUsd, maxUsd: estimate.maxUsd);
}

/// The [AnalysisFailure] for an [AiFailure], one to one.
AnalysisFailure analysisFailureOf(AiFailure failure) => switch (failure) {
      AiNotConnected() => const AnalysisNotConnected(),
      AiNoConsent() => const AnalysisNoConsent(),
      AiInvalidKey() => const AnalysisInvalidKey(),
      AiNoCredit() => const AnalysisNoCredit(),
      AiRateLimited(:final dailyLimitResetsAt) =>
        AnalysisRateLimited(dailyLimitResetsAt: dailyLimitResetsAt),
      AiOffline() => const AnalysisOffline(),
      AiProviderUnavailable() => const AnalysisProviderUnavailable(),
      AiModelUnsupported() => const AnalysisModelUnsupported(),
      AiInvalidOutput() => const AnalysisInvalidOutput(),
    };
