// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

/// A model slot: a capability a consumer asks for, never a consumer feature (ADR-0016 item 6).
/// The parent picks one model per slot; the defaults are in `assets/ai_access/models.json`.
enum AiModelSlot {
  /// Image and text in, structured JSON out.
  vision,

  /// Text in, structured JSON out: a long answer (a whole story; plan script-author).
  story,
}

/// A part of the request's user message: text or an image.
sealed class AiPart {
  const AiPart();
}

/// A text part.
final class AiText extends AiPart {
  const AiText(this.text);

  final String text;
}

/// An image part: the encoded bytes and their MIME type (e.g. `image/jpeg`). Which image a
/// consumer may send (only the cropped paper area) is the consumer's rule.
final class AiImage extends AiPart {
  const AiImage(this.bytes, this.mimeType);

  final Uint8List bytes;
  final String mimeType;
}

/// What the consumer's [AnswerCheck] finds in an answer: [problems] as short English sentences
/// (the repair request names them), and whether they [block] the answer (an answer with only
/// problems that don't block, e.g. a hint, is returned when its repair comes back worse).
final class AnswerVerdict {
  const AnswerVerdict({this.problems = const [], this.block = true});

  /// No problem.
  static const passed = AnswerVerdict();

  final List<String> problems;
  final bool block;

  /// Whether nothing was found.
  bool get passes => problems.isEmpty;

  /// Whether the answer can't be used as it is.
  bool get blocking => problems.isNotEmpty && block;
}

/// The consumer's pure check of a parsed answer, run by the gateway after its output check
/// (plan provider-port, D3).
typedef AnswerCheck = AnswerVerdict Function(Map<String, Object?> answer);

/// The consumer's repair request for an [answer] with [problems]; without one the gateway asks
/// with the first request, the answer and the problems.
typedef RepairRequest = AiRequest Function(
    Map<String, Object?> answer, List<String> problems);

/// One structured completion: the consumer's [instructions] (system message), the user message
/// [parts], and the JSON Schema the answer must match (strict), capped at [maxOutputTokens];
/// [fieldLimits] are the longest texts the consumer stores per answer field. With a [check] the
/// gateway sends at most one repair (or, for an answer it couldn't read, the request once more)
/// and its estimate counts it; [repair] builds the repair request.
final class AiRequest {
  AiRequest({
    required this.slot,
    required this.instructions,
    required this.parts,
    required this.schemaName,
    required this.jsonSchema,
    required this.maxOutputTokens,
    this.fieldLimits = const {},
    this.check,
    this.repair,
  }) {
    if (maxOutputTokens <= 0) {
      throw ArgumentError.value(
          maxOutputTokens, 'maxOutputTokens', 'must be positive');
    }
    for (final MapEntry(:key, :value) in fieldLimits.entries) {
      if (value <= 0) {
        throw ArgumentError.value(
            value, 'fieldLimits[$key]', 'must be positive');
      }
    }
  }

  final AiModelSlot slot;
  final String instructions;
  final List<AiPart> parts;

  /// The schema's name for the provider (letters, digits, `_` and `-`).
  final String schemaName;
  final Map<String, Object?> jsonSchema;
  final int maxOutputTokens;

  /// The longest text the consumer stores, per answer field (a JSON key at any depth; a list's
  /// strings count for the list's field), in Unicode code points. The gateway refuses an answer
  /// with a longer string (`AiInvalidOutput`) instead of letting a store cut it; a field not
  /// named here may hold `defaultFieldLimit` (4,000). Never sent: what the model is asked for is
  /// in the [instructions], well below these (architecture review A3).
  final Map<String, int> fieldLimits;

  /// The consumer's check of the parsed answer; null: the answer is sent once, as before.
  final AnswerCheck? check;

  /// The consumer's repair request; null: the gateway's own (see [RepairRequest]).
  final RepairRequest? repair;

  /// This request with other [instructions] and [parts], everything else kept.
  AiRequest copyWith({String? instructions, List<AiPart>? parts}) => AiRequest(
        slot: slot,
        instructions: instructions ?? this.instructions,
        parts: parts ?? this.parts,
        schemaName: schemaName,
        jsonSchema: jsonSchema,
        maxOutputTokens: maxOutputTokens,
        fieldLimits: fieldLimits,
        check: check,
        repair: repair,
      );
}
