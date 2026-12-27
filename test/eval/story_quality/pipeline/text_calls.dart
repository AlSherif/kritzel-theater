// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show AiAudience, WordCheck;

import '../../ai_scan_eval.dart'
    show CallRecord, RecordingClient, effortOf, modelIdOf;
import '../ledger.dart';

// The plain-text requests of pipelines C and D (plan round-1-variants): straight to
// OpenRouter's chat completions, since the app's gateway answers in JSON only (plan
// writer-pipeline adds plain text to it). What the gateway does for every request is done
// here by hand: `data_collection: deny` (and the recording client counts a request without
// it), the audience's preamble first in the system message (the caller builds it), each send
// held against the run's cap, and the app's word check on every answer.

final _endpoint = Uri.parse('https://openrouter.ai/api/v1/chat/completions');

/// One plain-text answer, or why there is none.
final class TextAnswer {
  TextAnswer(this.step, this.text, this.record, this.costUsd, this.latencyMs,
      {this.failure, this.flagged = 0});

  /// `planAndPlay`, `plan`, `play`, `edit`.
  final String step;

  /// The answer's text; null when the request failed.
  final String? text;
  final CallRecord record;
  final double costUsd;
  final int latencyMs;

  /// `cut off`, `http 429`, `timeout`, `no text`, `unsuitable answer`; null when it is fine.
  final String? failure;

  /// How many words the word check flagged (the words themselves are not kept).
  final int flagged;

  bool get ok => failure == null && text != null;

  Map<String, Object?> toJson() => {
        'step': step,
        'costUsd': costUsd,
        'latencyMs': latencyMs,
        'failure': failure,
        'flaggedWords': flagged,
        'answeredBy': record.answeredBy,
        'finishReason': record.finishReason,
        'inputTokens': record.inputTokens,
        'outputTokens': record.outputTokens,
        'reasoningTokens': record.reasoningTokens,
        'error': record.errorMessage,
      };
}

typedef Price = ({double promptUsdPerToken, double completionUsdPerToken});

/// Sends plain-text requests for one runner (one client: each send's cost is its own).
final class TextCalls {
  TextCalls({
    required String apiKey,
    required this.http,
    required this.budget,
    required this.words,
    this.prices = const {},
    this.timeout = const Duration(seconds: 240),
  }) : _apiKey = apiKey;

  final String _apiKey;
  final RecordingClient http;
  final RunBudget budget;

  /// The app's word check with its bundled lists.
  final WordCheck words;
  final Map<String, Price> prices;
  final Duration timeout;

  /// The most a plain-text answer may be, the model's reasoning included: a plan and a
  /// full-length play are about 1,500 tokens, the reasoning before them up to 4,000 (the
  /// round's first run capped answers at 4,000 and lost 18 of 104 plays to the cap).
  static const maxTokens = 10000;

  /// What a send holds of the answer against the cap (a typical answer is 3,500 tokens).
  static const reservedTokens = 5000;

  /// What a send holds against the cap before its cost is known.
  double reserveOf(String model, String system, String user) {
    final price = prices[modelIdOf(model)];
    if (price == null) return 0.02;
    return (system.length + user.length) / 3 * price.promptUsdPerToken +
        reservedTokens * price.completionUsdPerToken;
  }

  /// Asks [model] (`<id>@<effort>`); throws [CapReached] when the cap no longer covers the
  /// send. The answer is checked with the app's word check for [audience].
  Future<TextAnswer> ask(String step,
      {required String model,
      required String audience,
      required String system,
      required String user}) async {
    final reserve = reserveOf(model, system, user);
    budget.hold(reserve);
    final watch = Stopwatch()..start();
    String? text, failure;
    try {
      final response = await http
          .post(_endpoint,
              headers: {
                'Authorization': 'Bearer $_apiKey',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'model': modelIdOf(model),
                'messages': [
                  {'role': 'system', 'content': system},
                  {'role': 'user', 'content': user},
                ],
                'max_tokens': maxTokens,
                if (effortOf(model) case final effort?)
                  'reasoning': {'effort': effort},
                'provider': {
                  'data_collection': 'deny',
                  'require_parameters': true,
                },
              }))
          .timeout(timeout);
      if (response.statusCode != 200) {
        failure = 'http ${response.statusCode}';
      } else {
        final body = jsonDecode(utf8.decode(response.bodyBytes));
        final choices = body is Map ? body['choices'] : null;
        final choice =
            choices is List && choices.isNotEmpty ? choices.first : null;
        final message = choice is Map ? choice['message'] : null;
        final content = message is Map ? message['content'] : null;
        if (body is Map && body['error'] != null && choice == null) {
          // A provider's error inside a 200 answer: asked again like an http failure.
          failure = 'http 200 with an error';
        } else if (choice is Map && choice['finish_reason'] == 'length') {
          failure = 'cut off';
        } else if (content is String && content.trim().isNotEmpty) {
          text = content;
        } else {
          failure = 'no text';
        }
      }
    } on TimeoutException {
      failure = 'timeout';
    } on FormatException {
      failure = 'no text';
    } on Exception catch (error) {
      // A transport failure: the request is asked again by a later run.
      failure = 'network: ${error.runtimeType}';
    }
    watch.stop();
    final record = http.last;
    final price = prices[modelIdOf(model)];
    final cost = record.costUsd ??
        (price != null && record.inputTokens > 0
            ? record.inputTokens * price.promptUsdPerToken +
                record.outputTokens * price.completionUsdPerToken
            // No usage came back: a request that timed out may still be charged.
            : (failure == 'timeout' || failure == null ? reserve : 0.0));
    budget.settle(reserve, cost);
    var flagged = 0;
    if (text != null) {
      flagged = words.check(text, AiAudience(audience)).length;
      if (flagged > 0) failure = 'unsuitable answer';
    }
    return TextAnswer(step, text, record, cost, watch.elapsedMilliseconds,
        failure: failure, flagged: flagged);
  }
}
