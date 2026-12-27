// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

/// A model slot: a capability a consumer asks for, never a consumer feature (ADR-0016 item 6).
/// The parent picks one model per slot; the defaults are in `assets/ai_access/models.json`.
enum AiModelSlot {
  /// Image and text in, structured JSON out.
  vision,

  /// Text in, structured JSON out: a long answer. Since ADR-0038 the stager, which turns a
  /// finished play into the script format (and, until the pipeline ships, writes the whole story
  /// in one call; plan script-author).
  story,

  /// Text in, text out: the playwright that plans and writes the story as a play (ADR-0038,
  /// plan writer-slot). No structured answer is required of its model.
  writer,
}

/// How a request wants its answer (ADR-0038 decision 5, plan writer-slot): a JSON object
/// matching the request's schema ([structured], every request before the writer pipeline), or
/// plain text capped at [AiRequest.maxAnswerCharacters] ([text]). Both kinds go through the same
/// gateway steps: preamble, word check, consent, limits, cost, `data_collection: deny`, the
/// cut-off resend, the output check and the consumer's check with one repair.
enum AiAnswerKind { structured, text }

/// The field a text answer travels in through the gateway: the answer is the one-field object
/// `{"text": …}` wherever an answer is kept as an object ([AiResult.json], a failure's `answer`,
/// `otherAnswer` and `flaggedAnswer`), and [AiResult.text] reads it. [textOfAnswer] reads it
/// from a kept answer.
const textAnswerField = 'text';

/// The text of a kept text answer (`{"text": …}`), or null for any other object.
String? textOfAnswer(Map<String, Object?>? answer) =>
    switch (answer?[textAnswerField]) { final String text => text, _ => null };

/// The consumer's pure check of a text answer, the text kind's [AnswerCheck].
typedef TextCheck = AnswerVerdict Function(String text);

/// The consumer's repair request for a text answer with [problems], the text kind's
/// [RepairRequest].
typedef TextRepair = AiRequest Function(String text, List<String> problems);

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

/// One completion: the consumer's [instructions] (system message), the user message [parts], and
/// for a structured request ([AiRequest.new]) the JSON Schema the answer must match (strict),
/// capped at [maxOutputTokens]; a text request ([AiRequest.text]) has no schema and a character
/// cap instead;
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
  })  : kind = AiAnswerKind.structured,
        maxAnswerCharacters = null,
        outgoingText = List.unmodifiable(outgoingText) {
    _checkCommon();
    if (jsonSchema.isEmpty) {
      throw ArgumentError.value(jsonSchema, 'jsonSchema',
          'a structured request needs a schema (use AiRequest.text for text)');
    }
  }

  /// A text request (ADR-0038 decision 5): the answer is plain text of at most
  /// [maxAnswerCharacters] Unicode code points. No schema and no field limits: the cap is the
  /// one limit, and an answer over it is refused, never cut (owner, 2026-12-15; ADR-0038 P4); ask
  /// in the [instructions] for well under it (about a third: plan writer-slot, Decision 5).
  /// [check] reads the text; [repair] builds the repair request from it. The gateway also asks
  /// a cut-off or unreadable text once more without a [check], and its estimate counts that send.
  AiRequest.text({
    required this.slot,
    required this.instructions,
    required this.parts,
    required this.maxOutputTokens,
    required int this.maxAnswerCharacters,
    TextCheck? check,
    TextRepair? repair,
    List<AiTextPart> outgoingText = const [],
  })  : kind = AiAnswerKind.text,
        schemaName = '',
        jsonSchema = const {},
        fieldLimits = const {},
        check = check == null
            ? null
            : ((answer) => check(textOfAnswer(answer) ?? '')),
        repair = repair == null
            ? null
            : ((answer, problems) =>
                repair(textOfAnswer(answer) ?? '', problems)),
        outgoingText = List.unmodifiable(outgoingText) {
    _checkCommon();
    if (maxAnswerCharacters! <= 0) {
      throw ArgumentError.value(
          maxAnswerCharacters, 'maxAnswerCharacters', 'must be positive');
    }
  }

  AiRequest._copy(AiRequest from,
      {required this.instructions,
      required this.parts,
      required List<AiTextPart> outgoingText})
      : slot = from.slot,
        kind = from.kind,
        schemaName = from.schemaName,
        jsonSchema = from.jsonSchema,
        maxOutputTokens = from.maxOutputTokens,
        maxAnswerCharacters = from.maxAnswerCharacters,
        fieldLimits = from.fieldLimits,
        check = from.check,
        repair = from.repair,
        outgoingText = List.unmodifiable(outgoingText);

  void _checkCommon() {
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

  /// What the answer is: a JSON object or plain text.
  final AiAnswerKind kind;

  /// The schema's name for the provider (letters, digits, `_` and `-`); empty for a text request.
  final String schemaName;

  /// The JSON Schema of a structured answer; empty for a text request.
  final Map<String, Object?> jsonSchema;
  final int maxOutputTokens;

  /// The longest text answer, in Unicode code points; null for a structured request.
  final int? maxAnswerCharacters;

  /// Whether the answer is plain text.
  bool get isText => kind == AiAnswerKind.text;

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

  /// This request with other [instructions] and [parts], everything else (its kind included)
  /// kept.
  AiRequest copyWith(
          {String? instructions,
          List<AiPart>? parts,
          List<AiTextPart>? outgoingText}) =>
      AiRequest._copy(
        this,
        instructions: instructions ?? this.instructions,
        parts: parts ?? this.parts,
        outgoingText: outgoingText ?? this.outgoingText,
      );
}
