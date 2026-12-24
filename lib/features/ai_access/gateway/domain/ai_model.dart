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
  });

  final String id;
  final String name;

  /// Whether it accepts images as input.
  final bool takesImages;

  /// Whether it supports a strict JSON Schema as the response format.
  final bool structuredOutputs;
  final double promptUsdPerToken;
  final double completionUsdPerToken;

  /// The provider's image input price, when it names one. OpenRouter's reference calls it the
  /// "cost per image input" without saying whether per image or per image token (its values
  /// often equal the token price), so the estimate takes the higher of this price and
  /// [assumedImageTokens] input tokens per image.
  final double? imageUsdPerImage;

  /// A fixed price per request, when the provider names one.
  final double? requestUsd;

  /// Whether the model can serve [slot].
  bool fits(AiModelSlot slot) => switch (slot) {
        AiModelSlot.vision => takesImages && structuredOutputs,
        AiModelSlot.story => structuredOutputs,
      };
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

/// The typical request of [slot], for the prices the AI settings show.
AiRequest typicalRequestOf(AiModelSlot slot) => switch (slot) {
      AiModelSlot.vision => typicalVisionRequest,
      AiModelSlot.story => typicalStoryRequest,
    };
