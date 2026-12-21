// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/metadata_codec.dart';
import 'package:kritzel_theater/features/drawings/library/data/parts_record_codec.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/drawings/library/domain/stored_analysis.dart';

/// The stored records the mouth changed (plan mouths, ADR-0026): the parts record v1 → v2 and
/// the descriptions v2 → v3, on the hand-written fixtures in test/fixtures/drawings/records/.
String fixture(String name) =>
    File('test/fixtures/drawings/records/$name.json').readAsStringSync().trim();

Map<String, Object?> decoded(String json) =>
    jsonDecode(json) as Map<String, Object?>;

FigurePartAnalysisRow row(String result, String before) =>
    FigurePartAnalysisRow(
      figureId: 'fox',
      analysedAt: DateTime.utc(2026, 12, 21),
      model: 'm',
      formatVersion: 1,
      language: 'de',
      resultJson: result,
      beforeJson: before,
    );

void main() {
  group('parts record', () {
    test('a version 1 record reads with no mouth', () {
      final stored = storedPartsFromRow(
          row(fixture('parts_result_v1'), fixture('parts_before_v1')))!;
      expect(stored.result.formatVersion, 1);
      expect(stored.result.mouth, isNull);
      expect(stored.result.parts.single.label, 'Kopf');
      expect(stored.before.single.label, 'Schwanz');
      expect(stored.beforeMouth, isNull);
      expect(stored.unknown, isEmpty);
      expect(
          isNewerPartsRecord(
              row(fixture('parts_result_v1'), fixture('parts_before_v1'))),
          isFalse);
    });

    test('version 2 keeps the mouth and writes it back', () {
      final stored = StoredParts(
        result: FigureParts(
            formatVersion: 2,
            model: 'm',
            language: 'en',
            parts: const [],
            mouth: NormRect(0.4, 0.6, 0.55, 0.7)),
        analysedAt: DateTime.utc(2026, 12, 21),
        beforeMouth: NormRect(0.1, 0.1, 0.2, 0.2),
      );
      final again = storedPartsFromRow(row(encodeFigureParts(stored.result),
          encodePartsBefore(stored.before, mouth: stored.beforeMouth)))!;
      expect(again.result.mouth, NormRect(0.4, 0.6, 0.55, 0.7));
      expect(again.beforeMouth, NormRect(0.1, 0.1, 0.2, 0.2));
      expect(decoded(encodeFigureParts(stored.result))['version'],
          partsRecordVersion);
      expect(partsRecordVersion, 2);
    });

    test('an unknown field is kept and written back unchanged', () {
      final stored = storedPartsFromRow(
          row(fixture('parts_result_v2_unknown'), fixture('parts_before_v1')))!;
      expect(stored.unknown, {
        'eyes': [
          [0.4, 0.1, 0.45, 0.15],
        ],
      });
      expect(
          stored.result.parts.single.extras,
          {
            'pivot': [0.5, 0.3],
          },
          reason: 'a part\'s unknown key is kept with what it couldn\'t map');
      final written =
          decoded(encodeFigureParts(stored.result, unknown: stored.unknown));
      expect(
          written['eyes'], decoded(fixture('parts_result_v2_unknown'))['eyes']);
      expect(written['mouth'], [0.42, 0.22, 0.58, 0.28]);
    });

    test(
        'a newer record reads as far as it is understood and is never replaced',
        () {
      final newer = row(
          fixture('parts_result_v3_newer'), fixture('parts_before_v3_newer'));
      final stored = storedPartsFromRow(newer)!;
      expect(stored.result.mouth, NormRect(0.4, 0.2, 0.6, 0.3));
      expect(stored.unknown, {'teeth': true});
      expect(stored.beforeUnknown, {'eyes': null});
      expect(isNewerPartsRecord(newer), isTrue);
    });

    test('a broken value reads as no record', () {
      final broken = {
        ...decoded(fixture('parts_result_v2_unknown')),
        'mouth': [0.4, 0.2, 1.6, 0.3],
      };
      expect(
          storedPartsFromRow(
              row(jsonEncode(broken), fixture('parts_before_v1'))),
          isNull);
    });
  });

  group('description', () {
    test('a version 2 figure description reads with no mouth', () {
      final d = decodeFigureDescription(fixture('figure_description_v2'), 'ai');
      expect(d.what, 'ein Fuchs');
      expect(d.mouth, isNull);
      expect(d.parts.single.label, 'Schwanz');
      expect(d.editedByFamily, {FigureDescriptionField.what});
      expect(d.unknown, isEmpty);
      final (json, source) = encodeFigureDescription(d);
      expect(decoded(json)['version'], 3);
      expect(decodeFigureDescription(json, source), d);
    });

    test('version 3 keeps the mouth and an unknown field', () {
      final d = decodeFigureDescription(
          fixture('figure_description_v3_unknown'), 'ai');
      expect(d.mouth, NormRect(0.4, 0.6, 0.55, 0.7));
      expect(d.has(FigureDescriptionField.parts), isTrue,
          reason: 'the mouth belongs to the parts field');
      expect(d.unknown, {'voice': 'fox'});
      final (json, _) = encodeFigureDescription(d);
      expect(decoded(json)['voice'], 'fox');
      expect(decoded(json)['mouth'], [0.4, 0.6, 0.55, 0.7]);
    });

    test('a newer figure description reads as far as it is understood', () {
      final json = fixture('figure_description_v4_newer');
      final d = decodeFigureDescription(json, 'family');
      expect(d.what, 'ein Fuchs');
      expect(d.sizeClass, isNull, reason: 'an unknown size is no size');
      expect(d.colours, [ColourWord.orange]);
      expect(d.editedByFamily, {FigureDescriptionField.what});
      expect(d.mouth, NormRect(0.4, 0.6, 0.55, 0.7));
      expect(d.summary, isNull, reason: 'a missing key is empty');
      expect(d.unknown, {
        'glow': {'colour': 'gold'},
      });
      expect(isNewerDescription(json), isTrue);
      expect(isNewerDescription(fixture('figure_description_v3_unknown')),
          isFalse);
    });

    test('a part link a newer version added is left out and kept', () {
      final newer = decoded(fixture('figure_description_v4_newer'));
      newer['parts'] = [
        {
          'label': 'Schwanz',
          'summary': '',
          'box': null,
          'attach': null,
          'attachedTo': null,
          'link': 'glued',
          'extras': <String, Object?>{},
        }
      ];
      final d = decodeFigureDescription(jsonEncode(newer), 'family');
      expect(d.what, 'ein Fuchs', reason: 'the rest still reads');
      expect(d.parts.single.link, isNull);
      expect(d.parts.single.extras['link'], 'glued');
    });

    test('a newer one with a wrong type is still rejected', () {
      final broken = {
        ...decoded(fixture('figure_description_v4_newer')),
        'what': 12,
      };
      expect(() => decodeFigureDescription(jsonEncode(broken), 'family'),
          throwsFormatException);
    });

    test('drawing descriptions: version 2 as it was, version 3 keeps unknowns',
        () {
      final v2 =
          decodeDrawingDescription(fixture('drawing_description_v2'), 'ai');
      expect(v2.setting, 'ein Wald');
      expect(v2.unknown, isEmpty);
      final v3 = decodeDrawingDescription(
          fixture('drawing_description_v3_unknown'), 'ai');
      expect(v3.title, 'Im Wald');
      expect(v3.unknown, {'weather': 'rain'});
      final (json, _) = encodeDrawingDescription(v3);
      expect(decoded(json)['weather'], 'rain');
      expect(decoded(json)['version'], descriptionVersion);
    });

    test('the mouth follows the parts field\'s rules', () {
      final ai = FigureDescription(
          mouth: NormRect(0.4, 0.6, 0.55, 0.7), source: DescriptionSource.ai);
      final family = FigureDescription(
          what: 'fox',
          source: DescriptionSource.family,
          editedByFamily: const {FigureDescriptionField.parts});
      expect(family.mergedWith(ai).mouth, isNull,
          reason: 'the family\'s parts field wins');
      expect(
          FigureDescription(source: DescriptionSource.family)
              .mergedWith(ai)
              .mouth,
          NormRect(0.4, 0.6, 0.55, 0.7));
      expect(ai.changedFields(FigureDescription(source: DescriptionSource.ai)),
          {FigureDescriptionField.parts});
      expect(family.withFieldFrom(FigureDescriptionField.parts, ai).mouth,
          NormRect(0.4, 0.6, 0.55, 0.7));
      expect(ai.withFieldFrom(FigureDescriptionField.what, family).mouth,
          NormRect(0.4, 0.6, 0.55, 0.7),
          reason: 'another field keeps it');
      final kept = decodeFigureDescription(
          fixture('figure_description_v3_unknown'), 'ai');
      expect(kept.withFieldFrom(FigureDescriptionField.what, family).unknown,
          {'voice': 'fox'});
      expect(kept.mergedWith(ai).unknown, {'voice': 'fox'});
    });
  });

  group('undo of the parts field', () {
    test('puts the parts and the mouth back together', () {
      final stored = StoredParts(
        result: FigureParts(
            formatVersion: 2,
            model: 'm',
            language: 'en',
            parts: [PartFinding(label: 'head')],
            mouth: NormRect(0.4, 0.6, 0.55, 0.7)),
        analysedAt: DateTime.utc(2026, 12, 21),
        before: [PartFinding(label: 'tail')],
        beforeMouth: null,
      );
      final current = FigureDescription(
          parts: [PartFinding(label: 'head')],
          mouth: NormRect(0.4, 0.6, 0.55, 0.7),
          source: DescriptionSource.ai);
      expect(stored.canUndo(current), isTrue);
      final undone = stored.undone(current);
      expect(undone.parts.single.label, 'tail');
      expect(undone.mouth, isNull);
      expect(stored.canRedo(undone), isTrue);
      expect(stored.redone(undone).mouth, NormRect(0.4, 0.6, 0.55, 0.7));
      final withoutMouth = FigureDescription(
          parts: [PartFinding(label: 'head')], source: DescriptionSource.ai);
      expect(stored.canUndo(withoutMouth), isFalse,
          reason: 'the family removed the mouth: no longer the AI\'s answer');
      expect(stored.firstBefore(current).mouth, isNull);
      expect(stored.firstBefore(withoutMouth).parts.single.label, 'head');
    });
  });
}
