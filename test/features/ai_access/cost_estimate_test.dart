// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';

/// The cost estimate before a send (ADR-0016 item 1): input from the parts, output 0 … cap.
void main() {
  AiRequest request({int images = 1, String text = ''}) => AiRequest(
        slot: AiModelSlot.vision,
        instructions: 'x' * 400, // 100 tokens
        parts: [
          if (text.isNotEmpty) AiText(text),
          for (var i = 0; i < images; i++)
            AiImage(Uint8List.fromList([i]), 'image/png'),
        ],
        schemaName: 's',
        jsonSchema: PortableSchema.object(const {}),
        maxOutputTokens: 1000,
      );

  AiModelInfo model({double? image, double? perRequest}) => AiModelInfo(
        id: 'm',
        name: 'M',
        takesImages: true,
        structuredOutputs: true,
        promptUsdPerToken: 0.000001,
        completionUsdPerToken: 0.000002,
        imageUsdPerImage: image,
        requestUsd: perRequest,
      );

  test('without an image price an image counts as assumed tokens', () {
    final estimate = estimateCost(request(), model());
    final input = (100 + assumedImageTokens) * 0.000001;
    expect(estimate.minUsd, closeTo(input, 1e-12));
    expect(estimate.maxUsd, closeTo(input + 1000 * 0.000002, 1e-12));
  });

  test('a per-image price higher than the assumed tokens is used', () {
    final estimate = estimateCost(request(images: 2), model(image: 0.01));
    expect(estimate.minUsd, closeTo(100 * 0.000001 + 2 * 0.01, 1e-12));
  });

  test('an image price that looks per token falls back to assumed tokens', () {
    final estimate = estimateCost(request(), model(image: 0.000001));
    expect(
        estimate.minUsd, closeTo((100 + assumedImageTokens) * 0.000001, 1e-12));
  });

  test('text parts count by length, a request price is added', () {
    final estimate = estimateCost(
        request(images: 0, text: 'y' * 401), model(perRequest: 0.005));
    // 801 characters → 201 tokens.
    expect(estimate.minUsd, closeTo(201 * 0.000001 + 0.005, 1e-12));
    expect(estimate.maxUsd - estimate.minUsd, closeTo(0.002, 1e-12));
  });

  test('a model fits the vision slot only with images and structured output',
      () {
    expect(model().fits(AiModelSlot.vision), isTrue);
    const textOnly = AiModelInfo(
        id: 't',
        name: 'T',
        takesImages: false,
        structuredOutputs: true,
        promptUsdPerToken: 0,
        completionUsdPerToken: 0);
    const freeform = AiModelInfo(
        id: 'f',
        name: 'F',
        takesImages: true,
        structuredOutputs: false,
        promptUsdPerToken: 0,
        completionUsdPerToken: 0);
    expect(textOnly.fits(AiModelSlot.vision), isFalse);
    expect(freeform.fits(AiModelSlot.vision), isFalse);
    // The story slot needs structured output only (text in).
    expect(textOnly.fits(AiModelSlot.story), isTrue);
    expect(model().fits(AiModelSlot.story), isTrue);
    expect(freeform.fits(AiModelSlot.story), isFalse);
  });

  test('every slot has a typical request for its price', () {
    expect(typicalRequestOf(AiModelSlot.vision), same(typicalVisionRequest));
    final story = typicalRequestOf(AiModelSlot.story);
    expect(story.slot, AiModelSlot.story);
    expect(story.parts.whereType<AiImage>(), isEmpty);
    expect(story.maxOutputTokens, 3500);
  });

  test('a request needs a positive output cap', () {
    expect(
        () => AiRequest(
            slot: AiModelSlot.vision,
            instructions: '',
            parts: const [],
            schemaName: 's',
            jsonSchema: const {'type': 'object'},
            maxOutputTokens: 0),
        throwsArgumentError);
  });
}
