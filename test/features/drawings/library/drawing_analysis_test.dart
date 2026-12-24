// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

/// The AI scan's domain types (plan ai-scan-contract, T1).
void main() {
  group('NormRect', () {
    test('rejects values outside 0..1 and an empty box', () {
      expect(() => NormRect(-0.1, 0, 0.5, 0.5), throwsArgumentError);
      expect(() => NormRect(0, 0, 1.1, 0.5), throwsArgumentError);
      expect(() => NormRect(0.5, 0, 0.5, 0.5), throwsArgumentError);
      expect(() => NormRect(0, 0.6, 0.5, 0.5), throwsArgumentError);
      expect(() => NormRect(double.nan, 0, 0.5, 0.5), throwsArgumentError);
    });

    test('sanitized clamps, swaps inverted corners and drops thin boxes', () {
      expect(NormRect.sanitized(-0.2, 0.1, 0.4, 1.3), NormRect(0, 0.1, 0.4, 1));
      expect(
          NormRect.sanitized(0.8, 0.9, 0.2, 0.3), NormRect(0.2, 0.3, 0.8, 0.9));
      expect(NormRect.sanitized(0.2, 0.2, 0.205, 0.8), isNull);
      expect(NormRect.sanitized(0.2, 0.2, 0.8, 0.209), isNull);
      expect(NormRect.sanitized(0.2, 0.2, 0.211, 0.8), isNotNull);
      expect(NormRect.sanitized(1.2, 0.2, 1.5, 0.8), isNull,
          reason: 'clamped to a line at the right edge');
      expect(NormRect.sanitized(double.infinity, 0, 0.5, 0.5), isNull);
    });

    test('iou is 1 for the same box, 0 apart, and the overlap ratio otherwise',
        () {
      final a = NormRect(0, 0, 0.5, 0.5);
      expect(a.iou(a), 1);
      expect(a.iou(NormRect(0.5, 0.5, 1, 1)), 0);
      expect(a.iou(NormRect(0.25, 0, 0.75, 0.5)), closeTo(1 / 3, 1e-9));
    });

    test('toPixels rounds outwards and stays inside the image', () {
      expect(NormRect(0.101, 0.2, 0.499, 0.75).toPixels(100, 40),
          PixelBox(x: 10, y: 8, width: 40, height: 22));
      expect(NormRect(0.999, 0.999, 1, 1).toPixels(100, 100),
          PixelBox(x: 99, y: 99, width: 1, height: 1));
      expect(NormRect(0, 0, 1, 1).toPixels(7, 3),
          PixelBox(x: 0, y: 0, width: 7, height: 3));
    });

    test('toList is x0, y0, x1, y1', () {
      expect(NormRect(0.1, 0.2, 0.3, 0.4).toList(), [0.1, 0.2, 0.3, 0.4]);
    });
  });

  group('NormPoint', () {
    test('rejects values outside 0..1; sanitized clamps', () {
      expect(() => NormPoint(1.2, 0), throwsArgumentError);
      expect(NormPoint.sanitized(1.2, -0.5), NormPoint(1, 0));
      expect(NormPoint.sanitized(double.nan, 0.5), isNull);
    });
  });

  group('TagSet', () {
    test('shows its tags with the category as a prefix, in category order', () {
      final tags = TagSet({
        TagCategory.mood: ['sinister'],
        TagCategory.style: ['elegant', 'wild'],
      });
      expect(tags.prefixed, ['style:elegant', 'style:wild', 'mood:sinister']);
    });

    test(
        'tidies words without losing any: trimmed, duplicates merged, long kept',
        () {
      final tags = TagSet({
        TagCategory.kind: [
          '  big   cat ',
          'Big Cat',
          '',
          '   ',
          'x' * 31,
          '🐉' * 30,
        ],
        TagCategory.pose: const [],
      });
      expect(tags.words, {
        TagCategory.kind: ['big cat', 'x' * 31, '🐉' * 30],
      });
    });

    test('keeps every word, also beyond the 6 asked for, in answer order', () {
      final tags = TagSet({
        TagCategory.theme: [for (var i = 0; i < 9; i++) 'w$i'],
      });
      expect(
          tags.words[TagCategory.theme], [for (var i = 0; i < 9; i++) 'w$i']);
    });

    test('keeps words of unknown categories in extra, after the known ones',
        () {
      final tags = TagSet({
        TagCategory.mood: ['calm'],
      }, extra: {
        'colour': ['red', 'Red'],
        'empty': ['  '],
      });
      expect(tags.extra, {
        'colour': ['red'],
      });
      expect(tags.prefixed, ['mood:calm', 'colour:red']);
      expect(
          TagSet(const {}, extra: {
            'x': ['y']
          }).isEmpty,
          isFalse);
    });

    test('reads the prefix form back, unknown categories and bare words too',
        () {
      final tags = TagSet.fromPrefixed([
        'style:elegant',
        'mood: sinister ',
        'colour:red',
        'no prefix',
        ':empty',
      ]);
      expect(tags.prefixed, [
        'style:elegant',
        'mood:sinister',
        'colour:red',
        'no prefix',
        'empty',
      ]);
      expect(tags.extra, {
        'colour': ['red'],
        '': ['no prefix', 'empty'],
      });
      expect(TagSet.fromPrefixed(tags.prefixed).prefixed, tags.prefixed);
    });

    test('two sets are equal with the same tags in the same order', () {
      final a = TagSet.fromPrefixed(const ['mood:calm', 'theme:x', 'odd']);
      expect(a, TagSet.fromPrefixed(const ['theme:x', 'mood:calm', 'odd']));
      expect(a.hashCode,
          TagSet.fromPrefixed(const ['theme:x', 'mood:calm', 'odd']).hashCode);
      expect(a, isNot(TagSet.fromPrefixed(const ['mood:calm', 'theme:x'])));
      expect(TagSet.fromPrefixed(const ['mood:a', 'mood:b']),
          isNot(TagSet.fromPrefixed(const ['mood:b', 'mood:a'])));
      expect(TagSet.fromPrefixed(const []), TagSet.empty);
    });

    test('the figure and drawing categories are as fixed by the evaluation',
        () {
      // Light and glow: plan glow-tags.
      expect(TagCategory.figureCategories.map((c) => c.name),
          ['kind', 'form', 'mood', 'character', 'pose', 'lightsource', 'glow']);
      expect(TagCategory.drawingCategories.map((c) => c.name),
          ['theme', 'setting', 'style', 'mood', 'technique']);
      expect(TagCategory.byId('style'), TagCategory.style);
      expect(TagCategory.byId('colour'), isNull);
      expect(TagSet.empty.isEmpty, isTrue);
    });
  });

  group('inputs', () {
    test('need an image, a positive size and de or en', () {
      final bytes = Uint8List.fromList([1, 2, 3]);
      expect(
          AnalysisInput(jpeg: bytes, width: 10, height: 10, language: 'de')
              .language,
          'de');
      expect(
          () => AnalysisInput(
              jpeg: Uint8List(0), width: 10, height: 10, language: 'de'),
          throwsArgumentError);
      expect(
          () =>
              AnalysisInput(jpeg: bytes, width: 0, height: 10, language: 'en'),
          throwsArgumentError);
      expect(
          () => PartsInput(image: bytes, width: 5, height: 5, language: 'fr'),
          throwsArgumentError);
    });
  });

  test('the stores hold every text the gateway lets through', () {
    // The scan request gives the gateway the stored limits (architecture review A3).
    expect(scanFieldLimits, {
      'name': FigureLimits.maxNameLength,
      'stageSetTitle': AnalysisLimits.maxTextLength,
      'setting': AnalysisLimits.maxTextLength,
    });
    expect(AnalysisLimits.maxTextLength,
        greaterThan(AnalysisLimits.askedSettingLength));
    expect(AnalysisLimits.askedNameLength, FigureLimits.maxTypedNameLength);
    // A stored name holds every name the AI can return (never cut, owner 2026-12-15).
    expect(FigureLimits.maxNameLength,
        greaterThanOrEqualTo(AnalysisLimits.maxTextLength));
    final long = 'Ä' * AnalysisLimits.maxTextLength;
    expect(normalizeName(long), long);
  });

  test('a finding may have no box and keeps its extras', () {
    final finding = FigureFinding(extras: const {
      'box': [5, 5, 5, 5],
    });
    expect(finding.box, isNull);
    expect(finding.extras['box'], [5, 5, 5, 5]);
    expect(PartFinding().label, isNull);
  });

  test('a finding keeps sameAs empty unless set and its lists unmodifiable',
      () {
    final finding =
        FigureFinding(box: NormRect(0, 0, 0.5, 0.5), colours: [ColourWord.red]);
    expect(finding.sameAs, isNull);
    expect(finding.tags.isEmpty, isTrue);
    expect(() => finding.colours.add(ColourWord.blue), throwsUnsupportedError);
  });
}
