// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/metadata_codec.dart';
import 'package:kritzel_theater/features/drawings/library/domain/colours.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

Uint8List _pixels(List<((int, int, int), int)> runs) => Uint8List.fromList([
      for (final ((r, g, b), count) in runs)
        for (var i = 0; i < count; i++) ...[r, g, b],
    ]);

void main() {
  group('colour words', () {
    // The table the words are checked against: typical crayon and paint colours.
    const table = <(int, int, int), ColourWord>{
      (230, 30, 30): ColourWord.red,
      (160, 20, 30): ColourWord.red,
      (250, 130, 20): ColourWord.orange,
      (255, 225, 30): ColourWord.yellow,
      (40, 170, 60): ColourWord.green,
      (20, 90, 40): ColourWord.green,
      (150, 220, 120): ColourWord.green,
      (30, 80, 210): ColourWord.blue,
      (135, 206, 235): ColourWord.blue,
      (20, 30, 100): ColourWord.blue,
      (130, 50, 170): ColourWord.purple,
      (200, 150, 230): ColourWord.purple,
      (245, 140, 190): ColourWord.pink,
      (230, 50, 140): ColourWord.pink,
      (120, 75, 35): ColourWord.brown,
      (10, 10, 10): ColourWord.black,
      (40, 40, 40): ColourWord.black,
      (128, 128, 128): ColourWord.grey,
      (190, 190, 190): ColourWord.grey,
      (255, 255, 255): ColourWord.white,
      (240, 240, 235): ColourWord.white,
    };
    for (final MapEntry(key: (r, g, b), value: word) in table.entries) {
      test('($r, $g, $b) is ${word.name}', () {
        expect(colourWordOf(labOf(r, g, b)), word);
      });
    }

    test('Lab of white, black and pure red', () {
      final white = labOf(255, 255, 255);
      expect(white.l, closeTo(100, 0.01));
      expect(white.a.abs() + white.b.abs(), lessThan(0.01));
      expect(labOf(0, 0, 0).l, closeTo(0, 0.01));
      final red = labOf(255, 0, 0);
      expect(red.l, closeTo(53.24, 0.05));
      expect(red.a, closeTo(80.09, 0.05));
      expect(red.b, closeTo(67.20, 0.05));
      expect(lightnessOf(255, 0, 0), closeTo(red.l, 1e-9));
    });
  });

  group('main colours', () {
    test('none for no pixels', () {
      expect(mainColours(Uint8List(0)), isEmpty);
    });

    test('one uniform colour is one colour with the whole share', () {
      final colours = mainColours(_pixels([((220, 30, 30), 500)]));
      expect(colours, [
        ColourShare(argb: 0xFFDC1E1E, share: 1, word: ColourWord.red),
      ]);
    });

    test('three colours by share, a small fourth dropped', () {
      final colours = mainColours(_pixels([
        ((30, 80, 210), 500),
        ((230, 30, 30), 300),
        ((255, 225, 30), 150),
        ((40, 170, 60), 50), // 5 %: below the 8 % floor
      ]));
      expect([for (final c in colours) c.word],
          [ColourWord.blue, ColourWord.red, ColourWord.yellow]);
      expect(colours.first.share, closeTo(0.5, 0.06));
      final total = colours.fold<double>(0, (sum, c) => sum + c.share);
      expect(total, lessThanOrEqualTo(1));
    });

    test('is deterministic', () {
      final pixels = _pixels([
        ((30, 80, 210), 120),
        ((35, 85, 205), 120),
        ((230, 30, 30), 90),
        ((250, 250, 250), 70),
      ]);
      expect(mainColours(pixels), mainColours(pixels));
    });
  });

  group('metadata codec', () {
    final look = MeasuredLook(
      colours: [
        ColourShare(argb: 0xFFDC1E1E, share: 0.7, word: ColourWord.red),
        ColourShare(argb: 0xFF1E50D2, share: 0.25, word: ColourWord.blue),
      ],
      brightness: 48.5,
      areaShare: 0.04,
      heightShare: 0.3,
    );
    final drawing = MeasuredDrawing(
      colours: [
        ColourShare(argb: 0xFF101010, share: 1, word: ColourWord.black)
      ],
      brightness: 91,
      paperArgb: 0xFFFAF8F0,
      inkShare: 0.06,
    );

    test('round trips measured sections, writing every key', () {
      final json = encodeMeasuredLook(look);
      expect(
          (jsonDecode(json) as Map).keys,
          unorderedEquals(
              ['colours', 'brightness', 'areaShare', 'heightShare']));
      expect(decodeMeasuredLook(json, measuredVersion), look);
      expect(
          decodeMeasuredDrawing(
              encodeMeasuredDrawing(drawing), measuredVersion),
          drawing);
    });

    test('round trips descriptions with their source (version 3)', () {
      final figure = FigureDescription(
        what: 'Fuchs mit buschigem Schwanz',
        summary: 'Ein kleiner Fuchs, der lacht.',
        sizeClass: SizeClass.small,
        tags: TagSet({
          TagCategory.kind: ['animal', 'fox'],
          TagCategory.mood: ['cheerful'],
        }, extra: {
          'weather': ['sunny'],
          '': ['bare'],
        }),
        colours: [ColourWord.orange, ColourWord.white],
        parts: [
          PartFinding(
            label: 'Schwanz',
            summary: 'buschig',
            box: NormRect(0.6, 0.4, 1, 0.8),
            attach: NormPoint(0.62, 0.5),
            link: PartLink.joint,
            extras: const {'stiff': true},
          ),
          PartFinding(label: 'Ohr', attachedTo: 0),
        ],
        source: DescriptionSource.ai,
        editedByFamily: {FigureDescriptionField.what},
      );
      final (json, source) = encodeFigureDescription(figure);
      expect(source, 'ai');
      expect(jsonDecode(json)['version'], descriptionVersion);
      expect(jsonDecode(json)['editedByFamily'], ['what']);
      final decoded = decodeFigureDescription(json, source);
      expect(decoded, figure);
      expect(decoded.tags.extra, {
        'weather': ['sunny'],
        '': ['bare'],
      });
      expect(decoded.parts.first.extras, {'stiff': true});
      final sheet = DrawingDescription(
        title: 'Im Wald',
        summary: 'Freunde im Wald.',
        tags: TagSet({
          TagCategory.theme: ['forest', 'friends'],
          TagCategory.mood: ['cheerful'],
        }),
        stageSetTitle: 'Der Wald',
        setting: 'ein Wald im Herbst',
        source: DescriptionSource.family,
        editedByFamily: DrawingDescriptionField.values.toSet(),
      );
      final (sheetJson, sheetSource) = encodeDrawingDescription(sheet);
      expect(decodeDrawingDescription(sheetJson, sheetSource), sheet);
    });

    test('keeps a text of any length the AI can return', () {
      final long = 'ä' * 1000;
      final figure = FigureDescription(
          what: long, summary: long, source: DescriptionSource.ai);
      final (json, source) = encodeFigureDescription(figure);
      expect(decodeFigureDescription(json, source).summary, long);
    });

    test('migrates version 1 descriptions', () {
      final figure = decodeFigureDescription(
          jsonEncode({
            'version': 1,
            'what': 'a fox',
            'category': 'animal',
            'attributes': ['bushy tail', 'small'],
            'colours': ['orange'],
            'editedByFamily': false,
          }),
          'ai');
      expect(figure.what, 'a fox');
      expect(figure.tags.prefixed,
          ['kind:animal', 'form:bushy tail', 'form:small']);
      expect(figure.colours, [ColourWord.orange]);
      expect(figure.parts, isEmpty);
      expect(figure.summary, isNull);
      expect(figure.editedByFamily, isEmpty);
      final edited = decodeFigureDescription(
          jsonEncode({
            'version': 1,
            'what': null,
            'category': null,
            'attributes': <String>[],
            'colours': <String>[],
            'editedByFamily': true,
          }),
          'family');
      expect(edited.tags.isEmpty, isTrue);
      expect(edited.editedByFamily, FigureDescriptionField.values.toSet());
      expect(edited.source, DescriptionSource.family);

      final sheet = decodeDrawingDescription(
          jsonEncode({
            'version': 1,
            'title': 'In the forest',
            'themes': ['forest', 'friends'],
            'style': 'scribbly',
            'mood': 'cheerful',
            'editedByFamily': true,
          }),
          'family');
      expect(sheet.title, 'In the forest');
      expect(sheet.tags.prefixed, [
        'style:scribbly',
        'mood:cheerful',
        'theme:forest',
        'theme:friends',
      ]);
      expect(sheet.editedByFamily, DrawingDescriptionField.values.toSet());
      // Stored again, it is a section of the current version.
      final (json, source) = encodeDrawingDescription(sheet);
      expect(jsonDecode(json)['version'], descriptionVersion);
      expect(decodeDrawingDescription(json, source), sheet);
    });

    test('rejects unknown and missing keys and unknown words of measurements',
        () {
      final json = jsonDecode(encodeMeasuredLook(look)) as Map<String, Object?>;
      expect(() => decodeMeasuredLook(jsonEncode({...json, 'mood': 'x'}), 1),
          throwsFormatException);
      expect(
          () => decodeMeasuredLook(
              jsonEncode({...json}..remove('brightness')), 1),
          throwsFormatException);
      expect(
          () => decodeMeasuredLook(
              jsonEncode({
                ...json,
                'colours': [
                  {'argb': 1, 'share': 0.5, 'word': 'teal'},
                ],
              }),
              1),
          throwsFormatException);
      expect(
          () =>
              decodeMeasuredLook(encodeMeasuredLook(look), measuredVersion + 1),
          throwsFormatException);
      expect(
          () => decodeMeasuredLook(jsonEncode({...json, 'brightness': 120}), 1),
          throwsFormatException);
      final (description, source) = encodeFigureDescription(
          FigureDescription(source: DescriptionSource.family));
      final newer = {
        ...(jsonDecode(description) as Map<String, Object?>),
        'version': descriptionVersion + 1,
      };
      // A newer description reads as far as it is understood (ADR-0026, plan mouths; the
      // fixtures in stored_records_test.dart).
      expect(decodeFigureDescription(jsonEncode(newer), source).source,
          DescriptionSource.family);
      expect(() => decodeFigureDescription(description, 'robot'),
          throwsFormatException);
    });

    test('a row reads an unreadable section as absent and keeps the other', () {
      final (description, source) = encodeFigureDescription(
          FigureDescription(what: 'a fox', source: DescriptionSource.ai));
      final row = FigureMetadataRow(
        figureId: 'fox',
        measuredJson: encodeMeasuredLook(look),
        measuredVersion: measuredVersion + 1,
        descriptionJson: description,
        descriptionSource: source,
        updatedAt: DateTime.utc(2026, 12, 10),
      );
      final metadata = figureMetadataFromRow(row);
      expect(metadata.measured, isNull);
      expect(metadata.description!.what, 'a fox');
      expect(needsMeasuring(row.measuredJson, row.measuredVersion), isFalse,
          reason: 'a newer measurement is left alone');
      expect(needsMeasuring(row.measuredJson, measuredVersion - 1), isTrue);
      expect(needsMeasuring(null, null), isTrue);
    });
  });
}
