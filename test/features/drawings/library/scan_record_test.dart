// SPDX-License-Identifier: AGPL-3.0-or-later

// The scan record at version 3 (plan glow-tags, Decisions 5, 6 and 10; ADR-0026): version 2
// records, unknown fields and words kept, newer records read and never rewritten, the plate's
// light sources, and the family's light words through a rescan, "Ask the AI again" and a review
// save. Fixtures in test/fixtures/drawings/records/.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/analysis_codec.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_lights.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/ids.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/drawings/library/domain/stored_analysis.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags, TagCategory, TagSet;

String fixture(String name) =>
    File('test/fixtures/drawings/records/$name.json').readAsStringSync().trim();

Map<String, Object?> decoded(String json) =>
    jsonDecode(json) as Map<String, Object?>;

DrawingAnalysisRow row(String result, String applied) => DrawingAnalysisRow(
      drawingId: 'room',
      analysedAt: DateTime.utc(2026, 12, 22),
      model: 'm',
      formatVersion: 3,
      language: 'de',
      resultJson: result,
      appliedJson: applied,
    );

/// [stored] written as a row and read back.
StoredAnalysis? again(StoredAnalysis stored) {
  final written = storedAnalysisToRow(const DrawingId('room'), stored);
  return storedAnalysisFromRow(
      row(written.resultJson.value, written.appliedJson.value));
}

/// Every "JPEG" is a 400 × 300 image.
Future<InspectedDrawing> _inspect(Uint8List encoded) async =>
    (width: 400, height: 300, thumbnail: Uint8List.fromList([7, 7]));

Uint8List _jpeg() => Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);

void main() {
  group('codec', () {
    test('version 3', () => expect(analysisRecordVersion, 3));

    test('a version 2 record reads with no light words and is written as 3',
        () {
      final stored = storedAnalysisFromRow(
          row(fixture('scan_result_v2'), fixture('scan_applied_v2')))!;
      final sun = stored.analysis.figures.single;
      expect(sun.name, 'Sonni');
      expect(sun.lightWords, isEmpty);
      expect(sun.tags.prefixed, ['kind:sun', 'form:rayed']);
      expect(stored.analysis.unknown, isEmpty);
      expect(stored.applied.figures.single.fields[FigureField.name],
          const Change(null, 'Sonni'));
      expect(
          isNewerAnalysisRecord(
              row(fixture('scan_result_v2'), fixture('scan_applied_v2'))),
          isFalse);
      // The migration only raises the version when written again.
      final written = storedAnalysisToRow(const DrawingId('room'), stored);
      expect(decoded(written.resultJson.value)['version'], 3);
      expect(decoded(written.appliedJson.value)['version'], 3);
      expect(again(stored)!.analysis.figures.single.tags.prefixed,
          sun.tags.prefixed);
    });

    test(
        'version 3 keeps unknown fields on every object and unknown words, '
        'and writes them back', () {
      final stored = storedAnalysisFromRow(row(
          fixture('scan_result_v3_unknown'),
          fixture('scan_applied_v3_unknown')))!;
      final analysis = stored.analysis;
      expect(analysis.unknown, {'lightsCheckedAt': '2027-01-01'});
      expect(analysis.drawing.unknown, {
        'palette': ['#ffcc00']
      });
      final [sun, window] = analysis.figures;
      expect(sun.unknown, {'glowSpeed': 0.5});
      expect(sun.lightWords, ['sun']);
      expect(sun.glowWords, ['golden']);
      // Unknown words of closed lists read as unknown and are kept as stored.
      expect((window.role, window.sizeClass), (null, null));
      expect(window.colours, [ColourWord.blue]);
      expect(window.extras, {'note': 'kept'});
      expect(window.unknown, {
        'role': 'backdrop',
        'sizeClass': 'giant',
        'colours': ['blue', 'turquoise'],
      });
      expect(window.glowWords, ['optional', 'warm']);
      final applied = stored.applied;
      expect(applied.unknown, {'reviewedBy': 'family'});
      expect(applied.figures.single.unknown, {'pinned': true});
      expect(applied.figures.single.unknownFields, {
        'glowColour': {'before': null, 'after': 'golden'}
      });

      // Written back where they were.
      final written = storedAnalysisToRow(const DrawingId('room'), stored);
      final result = decoded(written.resultJson.value);
      expect(result['lightsCheckedAt'], '2027-01-01');
      expect((result['drawing']! as Map)['palette'], ['#ffcc00']);
      final figures = result['figures']! as List;
      expect((figures.first as Map)['glowSpeed'], 0.5);
      // A newer app's words are back under their own keys.
      final last = figures.last as Map;
      expect([
        last['role'],
        last['sizeClass'],
        last['colours']
      ], [
        'backdrop',
        'giant',
        ['blue', 'turquoise']
      ]);
      expect(last['extras'], {'note': 'kept'});
      // The stored `light` comes back as `lightsource` (plan effects-round-2, T6).
      expect((figures.first as Map)['tags'], {
        'kind': ['sun'],
        'lightsource': ['sun'],
        'glow': ['golden'],
      });
      final appliedJson = decoded(written.appliedJson.value);
      expect(appliedJson['reviewedBy'], 'family');
      final entry = (appliedJson['figures']! as List).single as Map;
      expect(entry['pinned'], true);
      expect((entry['fields']! as Map)['glowColour'],
          {'before': null, 'after': 'golden'});
      // A second round trip changes nothing.
      final second =
          storedAnalysisToRow(const DrawingId('room'), again(stored)!);
      expect(second.resultJson.value, written.resultJson.value);
      expect(second.appliedJson.value, written.appliedJson.value);
    });

    test('a newer record reads as far as it is understood', () {
      final newer = row(
          fixture('scan_result_v4_newer'), fixture('scan_applied_v4_newer'));
      final stored = storedAnalysisFromRow(newer)!;
      final lamp = stored.analysis.figures.single;
      expect(lamp.lightWords, ['lamp']);
      expect(lamp.glowWords, ['warm']);
      expect(lamp.tags.extra, {
        'flicker': ['slow']
      });
      expect(lamp.unknown, {
        'lightCone': [0.4, 0.15, 0.6, 0.5]
      });
      expect(stored.analysis.unknown, {'shadows': true});
      expect(stored.applied.unknown, {
        'lightsApplied': [0]
      });
      expect(stored.unmatchedFindings, [0]);
      expect(isNewerAnalysisRecord(newer), isTrue);
    });

    test('only a broken value reads as no record', () {
      final result = decoded(fixture('scan_result_v3_unknown'));
      String withFigure(Map<String, Object?> change) => jsonEncode({
            ...result,
            'figures': [
              {...(result['figures']! as List).first as Map, ...change}
            ],
          });
      final applied = fixture('scan_applied_v3_unknown');
      expect(storedAnalysisFromRow(row(withFigure({}), applied)), isNotNull);
      for (final broken in [
        {'role': 3},
        {
          'box': [0.2, 0.1, 1.4, 0.3]
        },
        {
          'colours': [7]
        },
        {'tags': 'sun'},
      ]) {
        expect(storedAnalysisFromRow(row(withFigure(broken), applied)), isNull,
            reason: '$broken');
      }
      expect(
          storedAnalysisFromRow(
              row(jsonEncode({...result, 'version': 0}), applied)),
          isNull);
    });
  });

  group('plate lights', () {
    FigureFinding found(NormRect box, List<String> light,
            [List<String> glow = const []]) =>
        FigureFinding(
            box: box,
            tags: TagSet(
                {TagCategory.lightsource: light, TagCategory.glow: glow}));

    test('the light findings no cut figure matches, in the findings\' order',
        () {
      final analysis = DrawingAnalysis(
        formatVersion: 3,
        model: 'm',
        language: 'de',
        drawing: DrawingFindings(),
        figures: [
          found(NormRect(0.7, 0, 1, 0.4), ['sun'], ['golden']),
          FigureFinding(box: NormRect(0.1, 0.5, 0.3, 0.9), what: 'girl'),
          found(NormRect(0.4, 0, 0.55, 0.15), ['lamp']),
          FigureFinding(
              tags: TagSet({
            TagCategory.lightsource: ['star']
          })),
          found(
              NormRect(0.05, 0.3, 0.2, 0.45), ['window'], ['optional', 'warm']),
        ],
      );
      // The girl and the lamp are cut.
      final lights = plateLights(analysis,
          [NormRect(0.1, 0.5, 0.3, 0.9), NormRect(0.41, 0.01, 0.55, 0.16)]);
      expect(lights, [
        DrawingLight(
            box: NormRect(0.7, 0, 1, 0.4),
            light: LightTags('sun', glow: const ['golden']),
            finding: 0),
        DrawingLight(
            box: NormRect(0.05, 0.3, 0.2, 0.45),
            light: LightTags('window', glow: const ['optional', 'warm']),
            finding: 4),
      ]);
      expect(lights.last.optional, isTrue);
      expect(plateLights(analysis, const []).map((l) => l.kind),
          ['sun', 'lamp', 'window'],
          reason: 'a star without a box lights nothing');
      // A light cut out as part of a bigger figure (the cut assist joined the window to the
      // girl) left the plate with it, though the figure matches only the girl one to one.
      expect(
          plateLights(analysis, [NormRect(0, 0.25, 0.35, 0.95)])
              .map((l) => l.kind),
          ['sun', 'lamp'],
          reason: 'code review');
    });
  });

  group('the library', () {
    late Directory temp;
    late DriftDrawingLibrary library;
    late DrawingsDatabase db;
    var tick = 0;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('scan_record_test');
      db = DrawingsDatabase(NativeDatabase.memory());
      library = DriftDrawingLibrary(
        db,
        DrawingFiles(() async => Directory('${temp.path}/drawings')),
        inspect: _inspect,
        clock: () => DateTime.utc(2026, 12, 22).add(Duration(seconds: tick++)),
      );
    });

    tearDown(() async {
      await library.close();
      await temp.delete(recursive: true);
    });

    final lampBox = PixelBox(x: 160, y: 0, width: 60, height: 45);
    final girlBox = PixelBox(x: 40, y: 150, width: 80, height: 120);
    final sunBox = NormRect(0.75, 0, 1, 0.3);

    FigureDraft draft(PixelBox box, {FigureId? id}) => FigureDraft(
          id: id,
          spritePng: Uint8List.fromList([1]),
          maskPng: Uint8List.fromList([1]),
          box: box,
          defaultRole: DefaultRole.movable,
        );

    FigureFinding lamp({List<String> light = const ['lamp']}) => FigureFinding(
          box: NormRect(0.4, 0, 0.55, 0.15),
          what: 'Lampe',
          tags: TagSet({
            TagCategory.lightsource: light,
            TagCategory.glow: ['warm'],
          }),
        );

    DrawingAnalysis analysis(List<FigureFinding> figures) => DrawingAnalysis(
          formatVersion: 3,
          model: 'm',
          language: 'de',
          drawing: DrawingFindings(),
          figures: figures,
        );

    FigureFinding sun() => FigureFinding(
        box: sunBox,
        role: DefaultRole.fixed,
        tags: TagSet({
          TagCategory.lightsource: ['sun'],
        }));

    test('lights: the light sources the plate still shows', () async {
      final drawing = await library.addDrawing(_jpeg());
      expect(await library.lights(drawing.id), isEmpty, reason: 'no record');
      expect(await library.lights(const DrawingId('unknown')), isEmpty);
      final [lampFigure, _] = await library
          .saveFigures(drawing.id, [draft(lampBox), draft(girlBox)]);
      await library.applyAnalysis(drawing.id, analysis([sun(), lamp()]));
      expect(
          [for (final l in await library.lights(drawing.id)) l.kind], ['sun'],
          reason: 'the cut lamp left the plate');
      // Put back into the background: on the plate again.
      await library.putBackIntoBackground(lampFigure.id);
      final lights = await library.lights(drawing.id);
      expect([for (final l in lights) (l.kind, l.glow.join())],
          [('sun', ''), ('lamp', 'warm')]);
      expect(lights.first.box, sunBox);
    });

    test(
        'the family\'s light words stay through a rescan, "Ask the AI again" '
        'and a review save', () async {
      final drawing = await library.addDrawing(_jpeg());
      final [figure] = await library.saveFigures(drawing.id, [draft(lampBox)]);
      await library.applyAnalysis(drawing.id, analysis([lamp()]));
      final ai = (await library.figureMetadata(figure.id))!.description!;
      expect(ai.tags.words[TagCategory.lightsource], ['lamp']);
      // The family makes it a window that glows only when the story says so.
      await library.setFigureDescription(
          figure.id,
          ai.withFieldFrom(
              FigureDescriptionField.tags,
              FigureDescription(
                  tags: ai.tags.withCategoriesFrom(
                      TagSet({
                        TagCategory.lightsource: ['window'],
                        TagCategory.glow: ['optional'],
                      }),
                      TagCategory.lightCategories),
                  source: DescriptionSource.family)));
      List<String> words(FigureDescription d) => [
            for (final tag in d.tags.prefixed)
              if (tag.startsWith('lightsource:') || tag.startsWith('glow:')) tag
          ];
      const family = ['lightsource:window', 'glow:optional'];

      await library.applyAnalysis(drawing.id, analysis([lamp()]));
      expect(words((await library.figureMetadata(figure.id))!.description!),
          family,
          reason: 'a rescan');
      await library.applyFigureAssessment(
          figure.id,
          FigureAssessment(
              formatVersion: 2,
              model: 'm',
              language: 'de',
              finding: FigureFinding(
                  what: 'Lampe',
                  tags: TagSet({
                    TagCategory.lightsource: ['lamp']
                  }))));
      expect(words((await library.figureMetadata(figure.id))!.description!),
          family,
          reason: 'Ask the AI again');
      // A review save keeps the figure in place (schema 13) with its words.
      await library.saveFigures(drawing.id, [draft(lampBox, id: figure.id)]);
      expect(words((await library.figureMetadata(figure.id))!.description!),
          family,
          reason: 'a review save');
    });

    test(
        'a newer record is read but never rewritten by applying or putting back',
        () async {
      final drawing = await library.addDrawing(_jpeg());
      await library.applyAnalysis(drawing.id, analysis([lamp()]));
      final newer = decoded(fixture('scan_result_v4_newer'));
      await (db.update(db.drawingAnalyses)
            ..where((t) => t.drawingId.equals(drawing.id.value)))
          .write(DrawingAnalysesCompanion(
              resultJson: Value(jsonEncode(newer)),
              appliedJson: Value(fixture('scan_applied_v4_newer'))));
      expect((await library.analysis(drawing.id))!.analysis.unknown,
          {'shadows': true});
      expect(
          [for (final l in await library.lights(drawing.id)) l.kind], ['lamp']);
      final [figure] = await library.saveFigures(drawing.id, [draft(lampBox)]);
      expect(await library.applyAnalysisTo(drawing.id, {figure.id: 0}), isNull);
      final stored = await (db.select(db.drawingAnalyses)
            ..where((t) => t.drawingId.equals(drawing.id.value)))
          .getSingle();
      expect(stored.appliedJson, fixture('scan_applied_v4_newer'));
      expect(decoded(stored.resultJson), newer);
      // "Back to the background" still deletes the figure, without rewriting the record
      // (code review).
      await library.putBackIntoBackground(figure.id);
      expect(await library.figure(figure.id), isNull);
      final after = await (db.select(db.drawingAnalyses)
            ..where((t) => t.drawingId.equals(drawing.id.value)))
          .getSingle();
      expect(after.appliedJson, fixture('scan_applied_v4_newer'));
      expect(after.resultJson, stored.resultJson);
    });
  });
}
