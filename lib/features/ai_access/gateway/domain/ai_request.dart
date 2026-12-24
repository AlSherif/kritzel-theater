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

/// Where a text the request carries comes from (plan language-check, Decision 9): an open [kind]
/// the consumer chooses (`prompt`, `ownLine`, `figureName`, …) and the consumer's [ref] of the
/// place (a figure id, a line id). Opaque to `ai_access`: only the consumer maps it to a place
/// name and a fix. `ai_access` defines only [extraRules] and [unlabelled].
final class AiTextOrigin {
  const AiTextOrigin(this.kind, [this.ref]);

  /// The parent's extra rules of the audience setting (plan audience-setting).
  static const extraRules = AiTextOrigin(extraRulesKind);
  static const extraRulesKind = 'extraRules';

  /// A word the gateway's backstop found in the request's text outside every labelled part (the
  /// consumer's labelling guard keeps this from happening).
  static const unlabelled = AiTextOrigin(unlabelledKind);
  static const unlabelledKind = 'unlabelled';

  final String kind;
  final String? ref;

  @override
  bool operator ==(Object other) =>
      other is AiTextOrigin && other.kind == kind && other.ref == ref;

  @override
  int get hashCode => Object.hash(kind, ref);

  @override
  String toString() => ref == null ? kind : '$kind:$ref';
}

/// A text of the family's (or the story's) the request carries, with its [origin]: also when the
/// consumer splices it into an instruction template, so the gateway's word check can name the
/// place (plan language-check).
final class AiTextPart {
  const AiTextPart(this.text, this.origin);

  final String text;
  final AiTextOrigin origin;

  @override
  String toString() => 'AiTextPart($origin, ${text.length} characters)';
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
/// and its estimate counts it; [repair] builds the repair request. [outgoingText] lists every text
/// the request carries that is not the app's fixed instruction, each with its origin (plan
/// language-check): the gateway's word check names the place of a word it finds.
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
    List<AiTextPart> outgoingText = const [],
  }) : outgoingText = List.unmodifiable(outgoingText) {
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

  /// Every text of the family's or the story's in [instructions] and [parts], labelled with its
  /// origin (plan language-check); the gateway checks them before anything is asked or sent.
  final List<AiTextPart> outgoingText;

  /// This request with other [instructions] and [parts], everything else kept.
  AiRequest copyWith(
          {String? instructions,
          List<AiPart>? parts,
          List<AiTextPart>? outgoingText}) =>
      AiRequest(
        slot: slot,
        instructions: instructions ?? this.instructions,
        parts: parts ?? this.parts,
        schemaName: schemaName,
        jsonSchema: jsonSchema,
        maxOutputTokens: maxOutputTokens,
        fieldLimits: fieldLimits,
        check: check,
        repair: repair,
        outgoingText: outgoingText ?? this.outgoingText,
      );
}
