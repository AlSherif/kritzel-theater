// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../domain/drawing_analyzer.dart';
import 'parts_request.dart';
import 'scan_request.dart';

/// The per-drawing parts request (plan mouths, Decision 10): the straightened picture as the
/// scan sends it, plus its actors' boxes (and names) as text, in; per actor its parts and mouth,
/// boxes as fractions of the whole picture (mapped to each figure's own image on the device,
/// `drawing_parts_response.dart`). One request instead of one per figure: the per-request
/// overhead is paid once and the one-tap gate's bound is exact. The same part and mouth fields
/// as the per-figure request ([partFieldsText], [mouthFieldText]).

/// The schema's name for the provider.
const drawingPartsSchemaName = 'drawing_parts';

/// The answer's token cap: one figure's cap ([partsMaxOutputTokens]) with room for more
/// figures. A cut answer (`finish_reason: length`) is invalid output.
const drawingPartsMaxOutputTokens = 16000;

/// The request for the drawing [jpeg] (prepared like a scan's: long side ≤ [scanMaxLongSide])
/// with its [actors], in [language].
AiRequest drawingPartsRequest(
        Uint8List jpeg, String language, List<PartsActor> actors) =>
    AiRequest(
      slot: AiModelSlot.vision,
      instructions: drawingPartsInstructions(language),
      parts: [
        AiImage(jpeg, 'image/jpeg'),
        AiText(drawingPartsActorsText(actors))
      ],
      outgoingText: [
        for (final (i, actor) in actors.indexed)
          ...figureTextParts(name: actor.name, what: actor.what, ref: '$i'),
      ],
      schemaName: drawingPartsSchemaName,
      jsonSchema: drawingPartsSchema,
      maxOutputTokens: drawingPartsMaxOutputTokens,
    );

/// The text part listing [actors], numbered from 1: each box as fractions of the picture and,
/// when known, its name and what it is.
String drawingPartsActorsText(List<PartsActor> actors) {
  String n(double v) => v.toStringAsFixed(3);
  String? trimmed(String? text) =>
      text == null || text.trim().isEmpty ? null : text.trim();
  final lines = [
    for (final (i, actor) in actors.indexed)
      [
        '${i + 1}: box [${n(actor.box.x0)}, ${n(actor.box.y0)}, '
            '${n(actor.box.x1)}, ${n(actor.box.y1)}]',
        if (trimmed(actor.name) case final name?) 'called "$name"',
        if (trimmed(actor.what) case final what?) 'it is: $what',
      ].join(', '),
  ];
  return 'The figures (number: the box around it as fractions of the picture, '
      '[x0, y0, x1, y1]):\n${lines.join('\n')}';
}

/// The instructions for [language] (in English; the gateway adds its kid-safe preamble).
String drawingPartsInstructions(String language) {
  final name = languageNames[language] ??
      (throw ArgumentError.value(language, 'language', 'must be de or en'));
  return '''
The image shows a child's drawing. The text after it lists figures in it, each with a number and the box around it. For each listed figure, look only at that figure inside its box. ${partsWhatToList()}

Answer one entry in "figures" per listed figure, in the listed order:
- figure: the figure's number from the list.
- parts: its parts.
- mouth: see below.

${partFieldsText('the whole picture (not of the figure\'s box)')}

${mouthFieldText('the whole picture')}

Write every label and summary in $name. Describe only what is drawn.''';
}

/// The strict JSON schema of the answer, in the portable subset (see [partsSchema]).
final Map<String, Object?> drawingPartsSchema = PortableSchema.object({
  'figures': PortableSchema.list(PortableSchema.object({
    'figure': PortableSchema.integer,
    'parts': PortableSchema.list(partSchema),
    'mouth': numberList,
  })),
});
