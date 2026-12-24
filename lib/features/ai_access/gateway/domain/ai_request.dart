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

/// One structured completion: the consumer's [instructions] (system message), the user message
/// [parts], and the JSON Schema the answer must match (strict), capped at [maxOutputTokens];
/// [fieldLimits] are the longest texts the consumer stores per answer field.
final class AiRequest {
  AiRequest({
    required this.slot,
    required this.instructions,
    required this.parts,
    required this.schemaName,
    required this.jsonSchema,
    required this.maxOutputTokens,
    this.fieldLimits = const {},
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
}
