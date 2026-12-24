// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/figure_assessment_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/scan_unknowns.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';

/// The per-figure assessment's request and parser (plan ask-the-ai-again, T1), on recorded
/// answers in test/fixtures/ai_scan/.
Map<String, Object?> answer(String name) =>
    jsonDecode(File('test/fixtures/ai_scan/$name.json').readAsStringSync())
        as Map<String, Object?>;

FigureAssessment assessment(String name) => parseFigureAssessment(answer(name),
    model: 'test/model', costUsd: 0.0004, language: 'de');

void main() {
  final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF]);

  group('request', () {
    test('one image on the vision slot, then the name and what as text', () {
      final request =
          figureAssessmentRequest(jpeg, 'de', name: ' Hoppel ', what: 'Hase');
      expect(request.slot, AiModelSlot.vision);
      expect(request.schemaName, 'figure_assessment');
      expect(request.maxOutputTokens, figureAssessmentMaxOutputTokens);
      expect(request.parts.first, isA<AiImage>());
      expect(request.parts.whereType<AiText>().single.text,
          'The figure is called "Hoppel". It is: Hase.');
      expect(request.fieldLimits, {'name': FigureLimits.maxNameLength});
      expect(figureAssessmentRequest(jpeg, 'en').parts, hasLength(1));
    });

    test('asks the scan\'s figure fields without the box and the colours', () {
      final properties = figureAssessmentSchema['properties']! as Map;
      expect(properties.keys.toSet(), {
        for (final key in scanFigureProperties.keys)
          if (key != 'box' && key != 'colours') key,
      });
      for (final key in properties.keys) {
        expect(properties[key], scanFigureProperties[key], reason: key);
      }
      expect(figureAssessmentSchema['additionalProperties'], isFalse);
      expect((figureAssessmentSchema['required']! as List).toSet(),
          properties.keys.toSet());
    });

    test('the instructions carry the scan\'s field lines and the name rule',
        () {
      final text = figureAssessmentInstructions('de');
      expect(text, contains(figureFieldLines(box: false, colours: false)));
      expect(text, isNot(contains('- box:')));
      expect(text, isNot(contains('- colours:')));
      expect(text, contains('written exactly the same way'));
      expect(text, contains('German'));
      expect(figureAssessmentInstructions('en'), contains('English'));
      expect(() => figureAssessmentInstructions('fr'), throwsArgumentError);
      // The scan keeps every field line.
      expect(scanInstructions('en'), contains(figureFieldLines()));
      expect(figureFieldLines().split('\n'), hasLength(11));
    });

    test('the figure input checks its image and language', () {
      expect(
          () => FigureInput(
              image: Uint8List(0), width: 1, height: 1, language: 'de'),
          throwsArgumentError);
      expect(
          () => FigureInput(image: jpeg, width: 1, height: 1, language: 'fr'),
          throwsArgumentError);
    });
  });

  group('parser', () {
    test('reads a complete answer', () {
      final result = assessment('assessment_valid');
      expect(result.formatVersion, figureAssessmentFormatVersion);
      expect(result.model, 'test/model');
      expect(result.costUsd, 0.0004);
      expect(result.language, 'de');
      final finding = result.finding;
      expect(finding.box, isNull);
      expect(finding.colours, isEmpty);
      expect(finding.name, 'Hoppel');
      expect(finding.role, DefaultRole.actor);
      expect(finding.makesSounds, isTrue);
      expect(finding.orientation, FigureOrientation.sideRight);
      expect(finding.sizeClass, SizeClass.small);
      expect(finding.what, 'Hase mit Krone');
      expect(finding.summary, startsWith('Ein brauner Hase'));
      expect(finding.tags.prefixed,
          containsAll(['kind:animal', 'kind:hare', 'pose:standing']));
      expect(result.extras, isEmpty);
    });

    test('reads the light and glow words (format 2, plan glow-tags)', () {
      expect(figureAssessmentFormatVersion, 2);
      final result = assessment('assessment_light');
      expect(result.formatVersion, 2);
      expect(result.finding.tags.words[TagCategory.lightsource], ['lamp']);
      expect(result.finding.tags.words[TagCategory.glow], ['optional', 'warm']);
      expect(assessmentUnknownsOf(result), isEmpty);
      // The schema asks them like the scan's.
      final tags = ((figureAssessmentSchema['properties']! as Map)['tags']!
          as Map)['properties']! as Map;
      expect(tags.keys, containsAll(['light', 'glow']));
    });

    test('keeps what it can\'t map, a box and colours as written', () {
      final result = assessment('assessment_extras');
      final finding = result.finding;
      expect(finding.name, isNull, reason: '"" is no name');
      expect(finding.role, isNull);
      expect(finding.makesSounds, isNull);
      expect(finding.orientation, FigureOrientation.top(45));
      expect(finding.sizeClass, isNull);
      expect(finding.box, isNull, reason: 'never applied');
      expect(finding.colours, isEmpty, reason: 'measured on the device');
      expect(result.extras, {
        'role': 'villain',
        'makesSounds': 'loud',
        'light': 'glows',
        'box': [0.1, 0.1, 0.9, 0.9],
        'colours': ['green'],
      });
      expect(finding.tags.extra, {
        'sparkle': ['glitter']
      });
    });

    test('an answer without any asked field is invalid output', () {
      expect(
          () => parseFigureAssessment(const {'figures': []},
              model: 'm', language: 'de'),
          throwsA(isA<AnalysisInvalidOutput>()));
    });
  });
}
