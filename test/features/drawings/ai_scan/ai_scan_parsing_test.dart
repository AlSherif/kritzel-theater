// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/answer_reading.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/parts_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/parts_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/scan_unknowns.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory;

/// The AI scan's and the parts request's requests and parsers (plan ai-scan-contract, T2), on
/// hand-written answers in test/fixtures/ai_scan/.
Map<String, Object?> answer(String name) =>
    jsonDecode(File('test/fixtures/ai_scan/$name.json').readAsStringSync())
        as Map<String, Object?>;

DrawingAnalysis scan(String name, {BoxConvention? convention}) =>
    parseScan(answer(name),
        model: 'test/model',
        costUsd: 0.001,
        language: 'de',
        convention: convention);

FigureParts parts(String name) =>
    parseParts(answer(name), model: 'test/model', language: 'en');

/// Every schema node of [schema] (maps with a `type`), with its path.
Iterable<(String, Map<String, Object?>)> schemaNodes(Object? schema,
    [String path = r'$']) sync* {
  if (schema is Map<String, Object?>) {
    if (schema.containsKey('type')) yield (path, schema);
    for (final MapEntry(:key, :value) in schema.entries) {
      yield* schemaNodes(value, '$path.$key');
    }
  } else if (schema is List) {
    for (final (i, item) in schema.indexed) {
      yield* schemaNodes(item, '$path[$i]');
    }
  }
}

void main() {
  final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF]);

  group('scan request', () {
    test('one JPEG image, the vision slot, the schema and the token cap', () {
      final request = scanRequest(jpeg, 'de');
      expect(request.slot, AiModelSlot.vision);
      expect(request.parts, hasLength(1));
      final image = request.parts.single as AiImage;
      expect(image.bytes, jpeg);
      expect(image.mimeType, 'image/jpeg');
      expect(request.schemaName, 'drawing_analysis');
      expect(request.jsonSchema, same(scanSchema));
      expect(request.maxOutputTokens, 12000);
      // The stored limits go to the gateway (architecture review A3).
      expect(request.fieldLimits, {
        'name': FigureLimits.maxNameLength,
        'stageSetTitle': AnalysisLimits.maxTextLength,
        'setting': AnalysisLimits.maxTextLength,
      });
      expect(scanFormatVersion, 3);
    });

    test(
        'lights (plan glow-tags): sky bodies as fixed figures, the light and '
        'glow words listed', () {
      final text = scanInstructions('en');
      // The sky-body sentence sits next to the family's words.
      expect(text, contains(scanLightsParagraph));
      expect(text.indexOf('LIGHTS:'),
          lessThan(text.indexOf("THE FAMILY'S WORDS")));
      expect(scanLightsParagraph, contains('sun, moon and star'));
      expect(scanLightsParagraph, contains('"fixed"'));
      // Every light and glow word the scan asks is named in the figure's lines (the
      // assessment's too); the glow words plan effects-round-2 added are not asked yet (Q2).
      for (final category in TagCategory.lightCategories) {
        for (final word in scanTagWords(category)!) {
          expect(figureFieldLines(), contains('"$word"'), reason: word);
          expect(
              figureFieldLines(box: false, colours: false), contains('"$word"'),
              reason: word);
        }
      }
    });

    test('reads light and glow words: a sun, a rainbow, a wand, a window', () {
      final analysis = scan('scan_lights');
      expect(analysis.formatVersion, 3);
      final [sun, rainbow, wand, window, girl] = analysis.figures;
      List<String> lights(FigureFinding f) => [
            for (final tag in f.tags.prefixed)
              if (tag.startsWith('lightsource:') || tag.startsWith('glow:')) tag
          ];
      expect(sun.role, DefaultRole.fixed);
      expect(lights(sun), ['lightsource:sun', 'glow:golden']);
      expect(rainbow.role, DefaultRole.fixed);
      expect(lights(rainbow), ['lightsource:rainbow', 'glow:changing']);
      // A fixed word written loosely becomes its id.
      expect(
          lights(wand), ['lightsource:magic', 'glow:optional', 'glow:purple']);
      expect(
          lights(window), ['lightsource:window', 'glow:optional', 'glow:warm']);
      expect(lights(girl), isEmpty);
      // The app uses every word now: nothing for the note on what it doesn't use.
      expect(scanUnknownsOf(analysis), isEmpty);
    });

    test('a hint goes as one text part after the image (plan one-tap-story)',
        () {
      final request = scanRequest(jpeg, 'de', hint: '  Die Katze heißt Mimi ');
      expect(request.parts, hasLength(2));
      expect(request.parts.first, isA<AiImage>());
      final text = (request.parts.last as AiText).text;
      expect(text, contains('"""\nDie Katze heißt Mimi\n"""'));
      expect(text, contains('The family wrote'));
      // Blank or no hint: the image alone.
      expect(scanRequest(jpeg, 'de', hint: '   ').parts, hasLength(1));
      expect(scanRequest(jpeg, 'de').parts, hasLength(1));
      // The instructions say how to use the family's words.
      expect(scanInstructions('en'), contains("THE FAMILY'S WORDS"));
      expect(scanInstructions('en'), contains('Never add a figure'));
    });

    test('the analysis input keeps a trimmed hint and refuses a long one', () {
      AnalysisInput input(String? hint) => AnalysisInput(
          jpeg: jpeg, width: 10, height: 10, language: 'de', hint: hint);
      expect(input(' Mimi ').hint, 'Mimi');
      expect(input('  ').hint, isNull);
      expect(input(null).hint, isNull);
      expect(input('a' * maxScanHintLength).hint, hasLength(maxScanHintLength));
      expect(() => input('a' * (maxScanHintLength + 1)), throwsArgumentError);
      expect(input('x').withHint('y').hint, 'y');
    });

    test(
        'tags in English: fixed lists as enums in the schema, open words as '
        'text', () {
      final figureTags = ((((scanSchema['properties']! as Map)['figures']!
          as Map)['items']! as Map)['properties']! as Map)['tags']! as Map;
      final drawingTags = (((scanSchema['properties']! as Map)['drawing']!
          as Map)['properties']! as Map)['tags']! as Map;
      Object? items(Map tags, TagCategory category) =>
          ((tags['properties']! as Map)[scanTagKey(category)]! as Map)['items'];
      for (final (tags, categories) in [
        (figureTags, TagCategory.figureCategories),
        (drawingTags, TagCategory.drawingCategories),
      ]) {
        for (final category in categories) {
          expect(
              items(tags, category),
              category.fixedWords == null
                  ? {'type': 'string'}
                  : {'type': 'string', 'enum': scanTagWords(category)},
              reason: category.name);
        }
      }
      // The scan keeps its wire key `light` and its glow words (plan effects-round-2, Q2).
      expect((figureTags['properties']! as Map).keys,
          containsAll(['light', 'glow']));
      expect((figureTags['properties']! as Map).keys,
          isNot(contains('lightsource')));
      expect(scanTagWords(TagCategory.glow), isNot(contains('yellow')));
      expect([
        for (final category in TagCategory.values)
          if (category.fixedWords == null) category.name,
      ], [
        'kind',
        'theme',
        'setting'
      ]);
      expect(scanInstructions('de'), contains('every tag word in English'));
    });

    test('the fixed tag words are ids: lowercase, no spaces, no duplicates',
        () {
      for (final category in TagCategory.values) {
        final words = category.fixedWords ?? const <String>[];
        expect(words.toSet(), hasLength(words.length), reason: category.name);
        for (final word in words) {
          expect(word, matches(RegExp(r'^[a-z]+(_[a-z]+)*$')),
              reason: category.name);
          expect(category.fixedWordOf(word), word);
        }
      }
      expect(TagCategory.form.fixedWordOf(' Heart shaped '), 'heart_shaped');
      expect(TagCategory.form.fixedWordOf('fluffy'), isNull);
      expect(TagCategory.kind.fixedWordOf('cat'), isNull);
    });

    test('asks for text in the app language and for boxes in 0..1', () {
      expect(scanInstructions('de'), contains('in German'));
      expect(scanInstructions('en'), contains('in English'));
      expect(scanInstructions('en'), contains('[x0, y0, x1, y1]'));
      expect(() => scanInstructions('fr'), throwsArgumentError);
    });

    test('the schema is strict: every object closed, every property required',
        () {
      void check(Object? node, String path) {
        if (node is Map<String, Object?>) {
          if (node['type'] == 'object') {
            final properties = node['properties']! as Map<String, Object?>;
            expect(node['additionalProperties'], isFalse, reason: path);
            expect((node['required']! as List).toSet(), properties.keys.toSet(),
                reason: path);
          }
          node.forEach((key, value) => check(value, '$path.$key'));
        } else if (node is List) {
          for (final item in node) {
            check(item, path);
          }
        }
      }

      check(scanSchema, r'$');
      check(partsSchema, r'$');
    });

    test(
        'both schemas use only the portable subset: no union types, no null, '
        'no length, count or number limits', () {
      // Anthropic rejects maxLength/minLength, number limits and array limits beyond minItems
      // 0/1 and allows few union types; Gemini drops length limits; null in an enum differs.
      const unportable = {
        'maxLength',
        'minLength',
        'maxItems',
        'minItems',
        'minimum',
        'maximum',
        'multipleOf',
        'pattern',
        'oneOf',
        'anyOf',
        'not',
      };
      for (final schema in [scanSchema, partsSchema]) {
        final nodes = schemaNodes(schema).toList();
        expect(nodes.length, greaterThan(10));
        for (final (path, node) in nodes) {
          expect(node['type'], isA<String>(), reason: '$path: one type');
          expect(node.keys.toSet().intersection(unportable), isEmpty,
              reason: path);
          if (node['enum'] case final List values) {
            expect(values, everyElement(isA<String>()), reason: path);
          }
        }
      }
    });

    test('the limits asked for are in the instructions', () {
      final scan = scanInstructions('en');
      for (final limit in [
        'At most 24',
        'at most 40 characters',
        'at most 300 characters',
        'at most 60 characters',
        'at most 150 characters',
        'up to 6 per category',
        'at most 30 characters: kind',
        'up to 3 main colours',
      ]) {
        expect(scan, contains(limit));
      }
      final parts = partsInstructions('en');
      for (final limit in [
        'At most 8',
        'at most 30 characters',
        'at most 150 characters'
      ]) {
        expect(parts, contains(limit));
      }
    });

    test('"unknown", "" and a top heading of 0 elsewhere mean "not known"', () {
      final analysis = parseScan({
        'figures': [
          {
            'box': [0, 0, 0.5, 0.5],
            'what': 'ball',
            'name': '',
            'role': 'unknown',
            'view': 'front',
            'heading': 0,
            'sizeClass': 'unknown',
            'makesSounds': false,
          },
          {
            'box': [0, 0, 0.5, 0.5],
            'view': 'unknown',
            'heading': 0,
          },
        ],
      }, model: 'm', language: 'en');
      final ball = analysis.figures.first;
      expect(ball.name, isNull);
      expect(ball.role, isNull);
      expect(ball.sizeClass, isNull);
      expect(ball.orientation, FigureOrientation.front);
      expect(ball.extras, isEmpty);
      expect(analysis.figures[1].orientation, isNull);
      expect(analysis.figures[1].extras, isEmpty);
    });

    test('the request fits the gateway limits', () {
      final request = scanRequest(jpeg, 'en');
      final text = request.instructions.length;
      expect(text, lessThan(20000));
    });
  });

  group('scan parser', () {
    test('reads a valid answer', () {
      final analysis = scan('scan_valid');
      expect(analysis.formatVersion, scanFormatVersion);
      expect(analysis.model, 'test/model');
      expect(analysis.costUsd, 0.001);
      expect(analysis.language, 'de');
      expect(analysis.drawing.title, 'Der Hase im Gehege');
      expect(analysis.drawing.stageSetTitle, 'Im Tiergehege');
      expect(analysis.drawing.setting, 'ein Gehege mit Zaun');
      expect(analysis.drawing.tags.prefixed, [
        'style:playful',
        'mood:cheerful',
        'theme:animals',
        'setting:zoo',
        'technique:felt_pen',
      ]);
      expect(analysis.figures, hasLength(3));
      final hare = analysis.figures[0];
      expect(hare.box, NormRect(0.1, 0.2, 0.3, 0.5));
      expect(hare.name, 'Hoppel');
      expect(hare.what, 'Hase');
      expect(hare.role, DefaultRole.actor);
      expect(hare.makesSounds, isTrue);
      expect(hare.orientation, FigureOrientation.sideLeft);
      expect(hare.sizeClass, SizeClass.small);
      expect(hare.colours, [ColourWord.brown, ColourWord.white]);
      expect(hare.summary, 'Ein brauner Hase mit langen Ohren.');
      expect(hare.tags.words[TagCategory.character], ['curious']);
      expect(hare.tags.words[TagCategory.kind], ['animal', 'hare']);
      expect(hare.sameAs, isNull);
      expect(analysis.figures[1].orientation, FigureOrientation.top(90));
      expect(analysis.figures[1].role, DefaultRole.movable);
      expect(analysis.figures[2].name, isNull);
      expect(analysis.figures[2].orientation, FigureOrientation.none);
      expect(analysis.figures[2].sizeClass, SizeClass.huge);
    });

    test('keeps extra fields and tags of other categories', () {
      final analysis = scan('scan_extra_fields');
      expect(analysis.figures, hasLength(3));
      final hare = analysis.figures[0];
      expect(hare.extras, {'confidence': 0.8});
      expect(hare.tags.extra, {
        'colour': ['braun'],
      });
      expect(hare.tags.prefixed, contains('colour:braun'));
      expect(analysis.drawing.tags.words[TagCategory.kind], ['picture'],
          reason: 'a figure category on the drawing is kept');
      expect(analysis.drawing.extras, {'notes': 'extra'});
      expect(analysis.extras, {'confidence': 0.9});
    });

    test('clamps and swaps boxes; keeps figures without a usable box', () {
      final analysis = scan('scan_boxes');
      expect(analysis.figures.map((f) => f.what),
          ['inverted', 'out of range', 'too thin', 'three numbers', 'no box']);
      expect(analysis.figures[0].box, NormRect(0.2, 0.1, 0.4, 0.5));
      expect(analysis.figures[0].extras['box'], [0.4, 0.5, 0.2, 0.1]);
      expect(analysis.figures[1].box, NormRect(0, 0.9, 0.3, 1));
      expect(analysis.figures[1].extras['box'], [-0.1, 0.9, 0.3, 1.2]);
      expect(analysis.figures[2].box, isNull);
      expect(analysis.figures[2].extras['box'], [0.5, 0.5, 0.505, 0.9]);
      expect(analysis.figures[3].box, isNull);
      expect(analysis.figures[3].extras['box'], [0.1, 0.2, 0.3]);
      expect(analysis.figures[4].box, isNull);
      expect(analysis.figures[4].extras, isEmpty);
      expect(analysis.extras['figures'], ['not an object']);
    });

    test('a box as asked keeps no raw copy', () {
      expect(scan('scan_valid').figures.every((f) => f.extras.isEmpty), isTrue);
    });

    test('unknown enum values are kept as written, known colours merged', () {
      final analysis = scan('scan_unknown_enums');
      final dragon = analysis.figures[0];
      expect(dragon.role, isNull);
      expect(dragon.orientation, isNull);
      expect(dragon.sizeClass, isNull);
      expect(dragon.makesSounds, isNull);
      expect(dragon.colours, [
        ColourWord.red,
        ColourWord.blue,
        ColourWord.green,
        ColourWord.black,
      ]);
      expect(dragon.extras, {
        'role': 'villain',
        'view': 'diagonal',
        'heading': 45,
        'sizeClass': 'gigantic',
        'makesSounds': 'yes',
        'colours': ['turquoise'],
      });
      // A fixed list's word written loosely becomes its id; one outside the list is kept.
      expect(dragon.tags.words[TagCategory.form], ['heart_shaped', 'fluffy']);
      expect(dragon.tags.words[TagCategory.pose], ['arms_out']);
      final boat = analysis.figures[1];
      expect(boat.orientation, isNull, reason: 'a top view without a heading');
      expect(boat.extras, {'view': 'top'});
      expect(analysis.drawing.title, 'A   very\nlong day',
          reason: 'only trimmed');
      expect(analysis.drawing.stageSetTitle, isNull);
      expect(analysis.drawing.extras, {'stageSetTitle': 7});
      expect(analysis.drawing.setting, isNull);
      expect(analysis.drawing.tags.isEmpty, isTrue);
    });

    test('an answer without a figures list is invalid output', () {
      expect(
          () => scan('scan_no_figures'), throwsA(isA<AnalysisInvalidOutput>()));
      expect(
          () =>
              parseScan(const {'figures': 'none'}, model: 'm', language: 'en'),
          throwsA(isA<AnalysisInvalidOutput>()));
    });

    test('an answer without a drawing object keeps empty drawing findings', () {
      final analysis =
          parseScan(const {'figures': []}, model: 'm', language: 'en');
      expect(analysis.figures, isEmpty);
      expect(analysis.drawing.title, isNull);
      expect(analysis.drawing.tags.isEmpty, isTrue);
      expect(analysis.extras, isEmpty);
      expect(
          parseScan(const {'figures': [], 'drawing': 'a cat'},
                  model: 'm', language: 'en')
              .extras,
          {'drawing': 'a cat'});
    });

    test('a 0–1000 answer is read per axis, or as the model\'s convention', () {
      // An axis with a value above 1.5 is in thousandths (Gemini 3.1 Flash Lite).
      final unit = scan('scan_thousand');
      expect(unit.figures.map((f) => f.box),
          [NormRect(0.1, 0.2, 0.3, 0.5), NormRect(0.8, 0, 1, 0.2)]);
      expect(unit.figures.first.extras, isEmpty);
      final mixed = parseScan({
        'figures': [
          {
            'box': [0.026, 145, 0.194, 0.62],
          },
          {
            'box': [1, 200, 300, 1],
          },
        ],
      }, model: 'm', language: 'en');
      expect(mixed.figures.first.box, NormRect(0.026, 0.145, 0.194, 0.62));
      expect(mixed.figures.first.extras, isEmpty);
      // The one value it can't tell apart: a 1 is read as the far edge.
      expect(mixed.figures.last.box, NormRect(0.3, 0.2, 1, 1));
      expect(mixed.figures.last.extras['box'], [1, 200, 300, 1]);
      final scaled = scan('scan_thousand', convention: BoxConvention.thousand);
      expect(scaled.figures.map((f) => f.box),
          [NormRect(0.1, 0.2, 0.3, 0.5), NormRect(0.8, 0, 1, 0.2)]);
      expect(scaled.figures.first.extras, isEmpty);
      final yFirst =
          scan('scan_thousand', convention: BoxConvention.thousandYFirst);
      expect(yFirst.figures.first.box, NormRect(0.2, 0.1, 0.5, 0.3));
      expect(boxConventionOf('test/model'), BoxConvention.unit);
    });

    test('texts over the asked length are kept whole', () {
      final analysis = parseScan({
        'figures': [
          {
            'box': [0, 0, 1, 1],
            'name': 'N' * 45,
            'summary': 'S' * 320,
          }
        ],
        'drawing': {'title': '🐉' * 70},
      }, model: 'm', language: 'en');
      expect(analysis.figures.single.name, 'N' * 45);
      expect(analysis.figures.single.summary, 'S' * 320);
      expect(analysis.drawing.title, '🐉' * 70);
    });

    test('keeps every figure, also beyond the 24 asked for', () {
      final analysis = parseScan({
        'figures': [
          for (var i = 0; i < 30; i++)
            {
              'box': [0, 0, 0.5, 0.5],
              'what': '$i',
            },
        ],
      }, model: 'm', language: 'en');
      expect(analysis.figures, hasLength(30));
    });
  });

  group('parts request', () {
    test('one image, then the known name and what as text', () {
      final request = partsRequest(jpeg, 'en', name: 'Hoppel', what: 'rabbit');
      expect(request.slot, AiModelSlot.vision);
      expect(request.schemaName, 'figure_parts');
      expect(request.maxOutputTokens, 12000);
      expect(request.jsonSchema, same(partsSchema));
      expect(request.fieldLimits, isEmpty,
          reason: 'the parts are stored whole: the default applies');
      expect((request.parts[0] as AiImage).mimeType, 'image/jpeg');
      expect((request.parts[1] as AiText).text,
          'The figure is called "Hoppel". It is: rabbit.');
      expect(partsRequest(jpeg, 'de').parts, hasLength(1));
      expect(partsFigureText(what: 'rabbit'), 'The figure is: rabbit.');
      expect(partsFigureText(name: ' '), isNull);
      expect(partsInstructions('de'), contains('in German'));
      expect(partsFormatVersion, 2);
    });

    test('asks for the mouth in its own field of the same answer (plan mouths)',
        () {
      final instructions = partsInstructions('en');
      expect(instructions, contains('mouth: [x0, y0, x1, y1]'));
      expect(instructions, contains('[] if no mouth is drawn'));
      expect(instructions, contains('the mouth (it has its own field'),
          reason: 'the mouth is not one of the parts');
      final properties = partsSchema['properties']! as Map<String, Object?>;
      expect(properties.keys, containsAll(['parts', 'mouth']));
      expect(partsSchema['required'], containsAll(['parts', 'mouth']));
    });
  });

  group('parts parser', () {
    test('reads a valid answer', () {
      final figure = parts('parts_valid');
      expect(figure.formatVersion, partsFormatVersion);
      expect(figure.language, 'en');
      expect(figure.parts.map((p) => p.label),
          ['Kopf', 'Krone', 'linker Arm', 'Zauberstab']);
      expect(figure.parts.map((p) => p.attachedTo), [null, 0, null, 2]);
      expect(figure.parts.map((p) => p.link),
          [PartLink.joint, PartLink.worn, PartLink.joint, PartLink.held]);
      expect(figure.parts[0].attach, NormPoint(0.5, 0.35));
      expect(figure.parts[0].summary, 'Ein runder Kopf mit Krone.');
      expect(figure.parts[1].box, NormRect(0.35, 0, 0.65, 0.1));
    });

    test('breaks a cycle and a link to itself, keeping the links as written',
        () {
      final figure = parts('parts_cycle');
      expect(figure.parts.map((p) => p.attachedTo), [null, 0, 1, null]);
      expect(figure.parts[0].extras, {'attachedTo': 1});
      expect(figure.parts[3].extras, {'attachedTo': 3});
      expect(figure.parts[1].extras, isEmpty);
    });

    test('a link to a missing part becomes null; points are clamped; all kept',
        () {
      final figure = parts('parts_missing_parent');
      expect(figure.parts.map((p) => p.attachedTo), [null, 0]);
      expect(figure.parts[0].extras, {'attachedTo': 5});
      expect(figure.parts[1].attach, NormPoint(1, 0));
      expect(figure.parts[1].link, isNull, reason: 'unknown link kind');
      expect(figure.parts[1].extras, {
        'attach': [1.4, -0.2],
        'link': 'hat',
      });
    });

    test('reads the mouth beside the parts (plan mouths)', () {
      final figure = parts('parts_mouth');
      expect(figure.mouth, NormRect(0.42, 0.22, 0.58, 0.28));
      expect(figure.parts.map((p) => p.label), ['Kopf']);
      expect(figure.extras, isEmpty);
    });

    test('[] or no field is no mouth, and nothing is kept', () {
      final none = parts('parts_no_mouth');
      expect(none.mouth, isNull);
      expect(none.extras, isEmpty);
      final older = parts('parts_valid');
      expect(older.mouth, isNull, reason: 'an answer without the field');
      expect(older.extras, isEmpty);
    });

    test('a wrong mouth box is clamped and kept as written, like a part\'s',
        () {
      final figure = parts('parts_wrong_mouth');
      expect(figure.mouth, NormRect(0.42, 0.28, 0.58, 1));
      expect(figure.extras, {
        'mouth': [0.58, 0.28, 0.42, 1.2],
      });
      final unusable = parseParts({
        'parts': <Object?>[],
        'mouth': [0.5, 0.5, 0.5, 0.5],
      }, model: 'm', language: 'en');
      expect(unusable.mouth, isNull);
      expect(
          unusable.extras,
          {
            'mouth': [0.5, 0.5, 0.5, 0.5],
          },
          reason: 'a box it can\'t use is kept, never dropped');
      final notABox = parseParts({
        'parts': <Object?>[],
        'mouth': 'smiling',
      }, model: 'm', language: 'en');
      expect(notABox.mouth, isNull);
      expect(notABox.extras, {'mouth': 'smiling'});
    });

    test('keeps parts without a box or label', () {
      final figure = parts('parts_no_box');
      expect(figure.parts.map((p) => p.label), ['wing', 'leg', null, 'ear']);
      expect(
          figure.parts.map((p) => p.box == null), [true, false, false, false]);
      expect(figure.parts.map((p) => p.attachedTo), [null, 0, null, 1]);
    });

    test('entries that are no objects go to the extras; links re-indexed', () {
      final figure = parseParts({
        'parts': [
          'a tail',
          {
            'label': 'head',
            'box': [0, 0, 0.5, 0.5],
          },
          {
            'label': 'hat',
            'box': [0, 0, 0.5, 0.2],
            'attachedTo': 1,
          },
          {
            'label': 'bow',
            'box': [0, 0, 0.1, 0.1],
            'attachedTo': 0,
          },
        ],
        'note': 'n',
      }, model: 'm', language: 'en');
      expect(figure.parts.map((p) => p.label), ['head', 'hat', 'bow']);
      expect(figure.parts.map((p) => p.attachedTo), [null, 0, null]);
      expect(figure.parts[2].extras, {'attachedTo': 0});
      expect(figure.extras, {
        'note': 'n',
        'parts': ['a tail'],
      });
    });

    test('-1 is the body and [] an unknown attach point, kept as such', () {
      final figure = parseParts({
        'parts': [
          {
            'label': 'arm',
            'summary': '',
            'box': [0, 0, 0.5, 0.5],
            'attach': <Object?>[],
            'attachedTo': -1,
            'link': 'unknown',
          },
          {
            'label': 'hand',
            'box': [0, 0, 0.2, 0.2],
            'attach': [0.1, 0.1],
            'attachedTo': -2,
          },
        ],
      }, model: 'm', language: 'en');
      final arm = figure.parts.first;
      expect(arm.attach, isNull);
      expect(arm.attachedTo, isNull);
      expect(arm.link, isNull);
      expect(arm.summary, isNull);
      expect(arm.extras, isEmpty);
      expect(figure.parts[1].attachedTo, isNull);
      expect(figure.parts[1].extras, {'attachedTo': -2});
    });

    test('an answer without a parts list is invalid output', () {
      expect(
          () => parseParts(const {'figures': []}, model: 'm', language: 'en'),
          throwsA(isA<AnalysisInvalidOutput>()));
    });

    test('keeps every part, also beyond the 8 asked for', () {
      final figure = parseParts({
        'parts': [
          for (var i = 0; i < 10; i++)
            {
              'label': 'p$i',
              'box': [0, 0, 0.5, 0.5],
              'attachedTo': i == 9 ? 0 : null,
            },
        ],
      }, model: 'm', language: 'en');
      expect(figure.parts, hasLength(10));
      expect(figure.parts.last.attachedTo, 0);
    });
  });
}
