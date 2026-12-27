// SPDX-License-Identifier: AGPL-3.0-or-later

import 'ai_request.dart';
import 'image_metadata.dart';
import 'portable_schema.dart';

/// At most this many images per request (a scan sends one cropped photo).
const maxImagesPerRequest = 4;

/// At most this many bytes per image (a cropped, downscaled photo is far smaller; a raw camera
/// photo is not).
const maxImageBytes = 2 * 1024 * 1024;

/// At most this many characters of text per request: the consumer's instructions and the text
/// parts together (the kid-safe preamble is not counted). 20,000 until plan effects-round-2
/// (T10), whose effect menu and rules took the story writer's largest requests past it.
const maxTextCharacters = 22000;

/// Throws an [ArgumentError] when [request] is beyond the limits, before anything is sent: the
/// limits stop accidental raw-photo or bulk sends, an image must carry no metadata (EXIF, XMP,
/// IPTC: [imageMetadataOf]; the consumers' encoders drop it, plan privacy-and-store-texts, and the
/// privacy policy promises it), and its schema must keep to the portable subset
/// ([checkPortableSchema]; a text request has none); all are consumer bugs, not user errors.
void checkRequestLimits(AiRequest request) {
  if (!request.isText) checkPortableSchema(request.jsonSchema);
  var images = 0;
  var characters = request.instructions.length;
  for (final part in request.parts) {
    switch (part) {
      case AiImage(:final bytes):
        images++;
        if (bytes.length > maxImageBytes) {
          throw ArgumentError.value(bytes.length, 'image bytes',
              'more than $maxImageBytes bytes in one image');
        }
        final metadata = imageMetadataOf(bytes);
        if (metadata.isNotEmpty) {
          throw ArgumentError.value(
              metadata.map((m) => m.name).join(', '),
              'image metadata',
              'an image sent to the AI must carry no metadata; re-encode it');
        }
      case AiText(:final text):
        characters += text.length;
    }
  }
  if (images > maxImagesPerRequest) {
    throw ArgumentError.value(
        images, 'images', 'more than $maxImagesPerRequest images');
  }
  if (characters > maxTextCharacters) {
    throw ArgumentError.value(
        characters, 'text', 'more than $maxTextCharacters characters');
  }
}
