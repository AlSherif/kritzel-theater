// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';
import 'dart:typed_data';

import 'ai_request.dart';
import 'ai_result.dart';
import 'portable_schema.dart';

/// A model a provider offers, with what it accepts and its prices in USD.
final class AiModelInfo {
  const AiModelInfo({
    required this.id,
    required this.name,
    required this.takesImages,
    required this.structuredOutputs,
    required this.promptUsdPerToken,
    required this.completionUsdPerToken,
    this.imageUsdPerImage,
    this.requestUsd,
    this.jsonMode = false,
    this.contextTokens,
  });

  final String id;
  final String name;

  /// Whether it accepts images as input.
  final bool takesImages;

  /// Whether it supports a strict JSON Schema as the response format.
  final bool structuredOutputs;

  /// Whether it takes a response format at all (JSON mode: `json_object`), the gateway's way for
  /// a model without [structuredOutputs] (plan provider-port, D3).
  final bool jsonMode;

  /// Its context window in tokens, when the provider names it.
  final int? contextTokens;
  final double promptUsdPerToken;
  final double completionUsdPerToken;

  /// The provider's image input price, when it names one. OpenRouter's reference calls it the
  /// "cost per image input" without saying whether per image or per image token (its values
  /// often equal the token price), so the estimate takes the higher of this price and
  /// [assumedImageTokens] input tokens per image.
  final double? imageUsdPerImage;

  /// A fixed price per request, when the provider names one.
  final double? requestUsd;

  /// Whether the model can serve [slot] ([SlotRequirements]).
  bool fits(AiModelSlot slot) => SlotRequirements.of(slot).accepts(this);
}

/// What a slot needs of a model, in one place (plan provider-port): what the model picker may
/// offer and what the gateway sends to. Image input for [AiModelSlot.vision]; a structured
/// answer (a strict JSON Schema, or JSON mode with the gateway's checks) for [AiModelSlot.vision]
/// and [AiModelSlot.story], none for [AiModelSlot.writer], which answers in plain text (plan
/// writer-slot); for every slot at least [minContextTokens] of context (the largest request,
/// about 12,000 tokens with four pictures, plus the largest output cap, 16,000); a model that
/// names no context passes.
final class SlotRequirements {
  const SlotRequirements(
      {required this.images,
      required this.minContextTokens,
      this.structured = true});

  /// The requirements of [slot].
  factory SlotRequirements.of(AiModelSlot slot) => switch (slot) {
        AiModelSlot.vision =>
          const SlotRequirements(images: true, minContextTokens: 32000),
        AiModelSlot.story =>
          const SlotRequirements(images: false, minContextTokens: 32000),
        AiModelSlot.writer => const SlotRequirements(
            images: false, minContextTokens: 32000, structured: false),
      };

  /// Whether the slot sends images.
  final bool images;

  /// Whether the slot's requests want a structured answer (a strict schema or JSON mode).
  final bool structured;

  /// The smallest context window the slot's requests fit in.
  final int minContextTokens;

  /// Whether [model] meets them, for the picker to offer it; with [allowsFreeModels] false (a
  /// provider whose definition allows no free models) a `…:free` model never does.
  bool accepts(AiModelInfo model, {bool allowsFreeModels = true}) =>
      sendable(model, allowsFreeModels: allowsFreeModels) &&
      (model.contextTokens == null || model.contextTokens! >= minContextTokens);

  /// Whether the gateway may send to [model]: what the request can't do without (images where
  /// the slot sends them, a structured or JSON answer where the slot wants one, no free model
  /// where none is allowed).
  /// The context minimum is only for what the picker offers: a model a parent chose earlier,
  /// with a smaller context, keeps working, and a request that doesn't fit comes back as the
  /// provider's own failure.
  bool sendable(AiModelInfo model, {bool allowsFreeModels = true}) =>
      (!images || model.takesImages) &&
      (!structured || model.structuredOutputs || model.jsonMode) &&
      (allowsFreeModels || !model.id.endsWith(':free'));
}

/// Input tokens an image is assumed to cost (a typical figure for a downscaled photo; the real
/// count shows in the usage afterwards).
const assumedImageTokens = 1500;

/// Characters per token for the estimate of a text's input tokens (a common rule of thumb).
const charactersPerToken = 4;

/// The cost of [request] on [model]: its input (text by length; each image by the higher of the
/// model's image price and [assumedImageTokens] input tokens; a fixed request price) plus no
/// output up to [AiRequest.maxOutputTokens] output tokens.
CostEstimate estimateCost(AiRequest request, AiModelInfo model) {
  var textCharacters = request.instructions.length;
  var images = 0;
  for (final part in request.parts) {
    switch (part) {
      case AiText(:final text):
        textCharacters += text.length;
      case AiImage():
        images++;
    }
  }
  final textTokens = (textCharacters / charactersPerToken).ceil();
  final byTokens = assumedImageTokens * model.promptUsdPerToken;
  final perImage = model.imageUsdPerImage == null
      ? byTokens
      : max(model.imageUsdPerImage!, byTokens);
  final input = textTokens * model.promptUsdPerToken +
      images * perImage +
      (model.requestUsd ?? 0);
  return CostEstimate(
    minUsd: input,
    maxUsd: input + request.maxOutputTokens * model.completionUsdPerToken,
  );
}

/// A typical vision request for the price shown next to a model, sized like the AI scan of a
/// drawing as measured on 2026-12-16 (docs/evaluations/ai-scan.md: about 3,000–4,700 input and
/// 1,000–2,500 output tokens): one image, about 1,500 tokens of instructions and 2,000 output
/// tokens.
final typicalVisionRequest = AiRequest(
  slot: AiModelSlot.vision,
  instructions: 'x' * 6000,
  parts: [AiImage(Uint8List(0), 'image/jpeg')],
  schemaName: 'typical',
  jsonSchema: PortableSchema.object(const {}),
  maxOutputTokens: 2000,
);

/// A typical story request for the price shown next to a model, sized like the story modifiers
/// spike's stories (docs/evaluations/story-modifiers.md: instructions and input of about 12,000
/// characters, a median of 2,800–3,600 output tokens with the reasoning): text only, 12,000
/// characters and 3,500 output tokens.
final typicalStoryRequest = AiRequest(
  slot: AiModelSlot.story,
  instructions: 'x' * 12000,
  parts: const [],
  schemaName: 'typical',
  jsonSchema: PortableSchema.object(const {}),
  maxOutputTokens: 3500,
);

/// A typical writer request for the price shown next to a model, sized like round 1 of the
/// story-quality evaluation's plan-and-play calls (docs/evaluations/story-quality.md, "Round 1";
/// 2026-12-27): about 2,000 input tokens (8,000 characters) and an answer of about 1,000 tokens
/// (3,600 characters of plan and play). Text only. A model that reasons before it answers pays
/// for that too (the default stager reasons about 2,500 tokens at low effort, Gemini 3.8 Flash
/// none), which the price doesn't show: it is the price of the writing itself.
final typicalWriterRequest = AiRequest.text(
  slot: AiModelSlot.writer,
  instructions: 'x' * 8000,
  parts: const [],
  maxOutputTokens: 1000,
  maxAnswerCharacters: 12000,
);

/// The typical request of [slot], for the prices the AI settings show.
AiRequest typicalRequestOf(AiModelSlot slot) => switch (slot) {
      AiModelSlot.vision => typicalVisionRequest,
      AiModelSlot.story => typicalStoryRequest,
      AiModelSlot.writer => typicalWriterRequest,
    };
