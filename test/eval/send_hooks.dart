// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_provider_definition.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_result.dart';

/// A provider that sends each request as [transform] makes it, calls [before] ahead of every
/// send (it may throw, e.g. when the budget is reached: nothing is sent then) and [after] once
/// it answered or failed, around [_inner]. For
/// the evaluations: since plan provider-port the gateway may send twice for one `complete` (its
/// one repair), so what each send cost is counted here, not per `complete`.
final class SendHooks implements AiProvider {
  SendHooks(this._inner, {this.transform, this.before, this.after});

  final AiProvider _inner;
  final AiRequest Function(AiRequest request)? transform;
  final void Function(AiRequest request)? before;
  final void Function(AiRequest request, AiResult? result, AiFailure? failure)?
      after;

  @override
  Future<AiProviderDefinition> definition() => _inner.definition();

  @override
  Future<AiResult> send(
      {required String apiKey,
      required String model,
      required AiRequest request,
      AiOutputMode mode = AiOutputMode.strictSchema}) async {
    request = transform?.call(request) ?? request;
    before?.call(request);
    final AiResult result;
    try {
      result = await _inner.send(
          apiKey: apiKey, model: model, request: request, mode: mode);
    } on AiFailure catch (failure) {
      after?.call(request, null, failure);
      rethrow;
    }
    after?.call(request, result, null);
    return result;
  }

  @override
  Future<KeyInfo> keyStatus(String apiKey) => _inner.keyStatus(apiKey);

  @override
  Future<List<AiModelInfo>> models() => _inner.models();

  @override
  Future<String> exchangeCode(String code, String verifier) =>
      _inner.exchangeCode(code, verifier);
}
