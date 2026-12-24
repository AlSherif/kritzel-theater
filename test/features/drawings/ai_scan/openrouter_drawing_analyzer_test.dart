// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/openrouter_drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/imaging/opencv_ai_image.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

/// A gateway that records its requests and answers from fields.
final class _FakeGateway implements AiGateway {
  final requests = <AiRequest>[];
  final estimates = <AiRequest>[];
  Map<String, Object?> json = const {'figures': []};
  AiFailure? failure;
  CostEstimate? cost;

  @override
  Future<AiResult> complete(AiRequest request) async {
    requests.add(request);
    if (failure case final failure?) throw failure;
    return AiResult(
        json: json,
        model: 'google/answering-model',
        usage: const AiUsage(inputTokens: 10, outputTokens: 5, costUsd: 0.002));
  }

  @override
  Future<CostEstimate?> estimate(AiRequest request) async {
    estimates.add(request);
    return cost;
  }
}

/// An encoded image of [width] × [height] with noise (hard to compress) in [channels] channels;
/// with 4 channels, a transparent frame around an opaque red square in the middle.
Uint8List _image(int width, int height,
    {int channels = 3, String ext = '.jpg'}) {
  final random = math.Random(7);
  final bytes = Uint8List(width * height * channels);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * channels;
      if (channels == 4) {
        final inside = x > width / 4 &&
            x < width * 3 / 4 &&
            y > height / 4 &&
            y < height * 3 / 4;
        bytes.setAll(i, inside ? [0, 0, 255, 255] : [0, 0, 0, 0]);
      } else {
        for (var c = 0; c < channels; c++) {
          bytes[i + c] = random.nextInt(256);
        }
      }
    }
  }
  final type = switch (channels) {
    4 => cv.MatType.CV_8UC4,
    1 => cv.MatType.CV_8UC1,
    _ => cv.MatType.CV_8UC3,
  };
  final mat = cv.Mat.zeros(height, width, type);
  mat.data.setAll(0, bytes);
  final (ok, encoded) = cv.imencode(ext, mat);
  mat.dispose();
  expect(ok, isTrue);
  return encoded;
}

Uint8List _sentImage(AiRequest request) =>
    request.parts.whereType<AiImage>().single.bytes;

({int width, int height}) _size(Uint8List jpeg) {
  final mat = cv.imdecode(jpeg, cv.IMREAD_COLOR);
  final size = (width: mat.cols, height: mat.rows);
  mat.dispose();
  return size;
}

/// The mean BGR colour of a region of [jpeg].
List<double> _mean(Uint8List jpeg, cv.Rect rect) {
  final mat = cv.imdecode(jpeg, cv.IMREAD_COLOR);
  final region = mat.region(rect);
  final mean = cv.mean(region);
  region.dispose();
  mat.dispose();
  return [mean.val1, mean.val2, mean.val3];
}

void main() {
  late _FakeGateway gateway;
  late OpenRouterDrawingAnalyzer analyzer;
  setUp(() {
    gateway = _FakeGateway();
    analyzer = OpenRouterDrawingAnalyzer(gateway);
  });

  AnalysisInput drawing(int width, int height) => AnalysisInput(
      jpeg: _image(width, height),
      width: width,
      height: height,
      language: 'de');

  group('analyze', () {
    test('sends one scaled JPEG on the vision slot with the scan schema',
        () async {
      gateway.json = {
        'figures': [
          {
            'box': [0.1, 0.1, 0.4, 0.6],
            'what': 'Hase',
          },
        ],
        'drawing': {'title': 'Tiere'},
      };
      final analysis = await analyzer.analyze(drawing(3000, 2000));
      final request = gateway.requests.single;
      expect(request.slot, AiModelSlot.vision);
      expect(request.schemaName, 'drawing_analysis');
      expect(request.parts, hasLength(1));
      final image = request.parts.single as AiImage;
      expect(image.mimeType, 'image/jpeg');
      expect(_size(image.bytes), (width: 1280, height: 853));
      expect(image.bytes.length, lessThanOrEqualTo(2 * 1024 * 1024));
      expect(analysis.model, 'google/answering-model');
      expect(analysis.costUsd, 0.002);
      expect(analysis.language, 'de');
      expect(analysis.figures.single.what, 'Hase');
      expect(analysis.drawing.title, 'Tiere');
    });

    test('never enlarges a small drawing and keeps a tall one upright',
        () async {
      await analyzer.analyze(drawing(600, 400));
      expect(
          _size(_sentImage(gateway.requests.last)), (width: 600, height: 400));
      await analyzer.analyze(drawing(1000, 2600));
      expect(
          _size(_sentImage(gateway.requests.last)), (width: 492, height: 1280));
    });

    test('an image stays under 2 MB: the quality is lowered when needed', () {
      // Noise at 1280 × 1280 (the scan's largest) is about 1.2 MB at quality 85; at
      // 2000 × 2000 it is about 3 MB, so the encoder has to lower the quality.
      expect(aiImageSync(_image(1280, 1280), maxLongSide: 1280).length,
          lessThanOrEqualTo(aiMaxImageBytes));
      final jpeg = aiImageSync(_image(2000, 2000), maxLongSide: 2000);
      expect(jpeg.length, lessThanOrEqualTo(aiMaxImageBytes));
      expect(_size(jpeg), (width: 2000, height: 2000));
    });

    test('maps every gateway failure to its analysis failure', () async {
      const cases = <AiFailure, Type>{
        AiNotConnected(): AnalysisNotConnected,
        AiNoConsent(): AnalysisNoConsent,
        AiInvalidKey(): AnalysisInvalidKey,
        AiNoCredit(): AnalysisNoCredit,
        AiRateLimited(): AnalysisRateLimited,
        AiOffline(): AnalysisOffline,
        AiProviderUnavailable(): AnalysisProviderUnavailable,
        AiModelUnsupported(): AnalysisModelUnsupported,
        AiInvalidOutput(): AnalysisInvalidOutput,
      };
      final input = drawing(200, 100);
      for (final MapEntry(key: failure, value: expected) in cases.entries) {
        gateway.failure = failure;
        await expectLater(
            analyzer.analyze(input),
            throwsA(isA<AnalysisFailure>()
                .having((f) => f.runtimeType, 'type', expected)));
        await expectLater(
            analyzer.findParts(PartsInput(
                image: input.jpeg, width: 200, height: 100, language: 'en')),
            throwsA(isA<AnalysisFailure>()
                .having((f) => f.runtimeType, 'type', expected)));
      }
    });

    test('the free models\' daily limit keeps its reset time', () async {
      final resets = DateTime.utc(2026, 12, 17);
      gateway.failure = AiRateLimited(dailyLimitResetsAt: resets);
      await expectLater(
          analyzer.analyze(drawing(200, 100)),
          throwsA(isA<AnalysisRateLimited>()
              .having((f) => f.dailyLimitResetsAt, 'resets', resets)));
    });

    test('a busy free model stays busy (plan provider-port)', () async {
      gateway.failure = const AiRateLimited(freeModelBusy: true);
      await expectLater(
          analyzer.analyze(drawing(200, 100)),
          throwsA(isA<AnalysisRateLimited>()
              .having((f) => f.freeModelBusy, 'busy', isTrue)));
    });

    test('an unreadable answer is invalid output', () async {
      gateway.json = const {'objects': []};
      await expectLater(analyzer.analyze(drawing(200, 100)),
          throwsA(isA<AnalysisInvalidOutput>()));
    });
  });

  group('estimate', () {
    test('passes the gateway estimate through, or null', () async {
      final input = drawing(200, 100);
      expect(await analyzer.estimate(input), isNull);
      gateway.cost = const CostEstimate(minUsd: 0.001, maxUsd: 0.004);
      final cost = await analyzer.estimate(input);
      expect((cost!.minUsd, cost.maxUsd), (0.001, 0.004));
      expect(gateway.estimates.last.schemaName, 'drawing_analysis');

      final parts = PartsInput(
          image: _image(300, 300, channels: 4, ext: '.png'),
          width: 300,
          height: 300,
          language: 'en');
      final partsCost = await analyzer.estimateParts(parts);
      expect((partsCost!.minUsd, partsCost.maxUsd), (0.001, 0.004));
      expect(gateway.estimates.last.schemaName, 'figure_parts');
      expect(gateway.requests, isEmpty, reason: 'an estimate sends nothing');
    });

    test('an estimate and the request that follows prepare the image once',
        () async {
      var prepared = 0;
      final counting = OpenRouterDrawingAnalyzer(gateway,
          prepare: (image, {required maxLongSide, onWhite = false}) async {
        prepared++;
        return image;
      });
      final input = drawing(200, 100);
      await counting.estimate(input);
      await counting.analyze(input);
      expect(prepared, 1);
    });

    test(
        'an image that can\'t be prepared is AnalysisImageUnusable, sends '
        'nothing, and is prepared anew on the next try', () async {
      var attempts = 0;
      final failing = OpenRouterDrawingAnalyzer(gateway,
          prepare: (image, {required maxLongSide, onWhite = false}) async {
        attempts++;
        if (attempts == 1) throw StateError('too large');
        return image;
      });
      final input = drawing(200, 100);
      await expectLater(
          failing.analyze(input), throwsA(isA<AnalysisImageUnusable>()));
      expect(gateway.requests, isEmpty);
      await failing.analyze(input);
      expect(attempts, 2);
      await expectLater(
          OpenRouterDrawingAnalyzer(gateway).findParts(PartsInput(
              image: Uint8List.fromList([1, 2, 3]),
              width: 1,
              height: 1,
              language: 'en')),
          throwsA(isA<AnalysisImageUnusable>()));
    });
  });

  group('findParts', () {
    test('sends the figure on white, at most 768 px, with name and what',
        () async {
      gateway.json = {
        'parts': [
          {
            'label': 'arm',
            'box': [0, 0, 0.5, 0.5],
            'attachedTo': null,
          },
        ],
      };
      final sprite = _image(1200, 800, channels: 4, ext: '.png');
      final parts = await analyzer.findParts(PartsInput(
          image: sprite,
          width: 1200,
          height: 800,
          language: 'en',
          name: 'Hoppel',
          what: 'rabbit'));
      final request = gateway.requests.single;
      expect(request.slot, AiModelSlot.vision);
      expect(request.schemaName, 'figure_parts');
      final jpeg = _sentImage(request);
      expect(_size(jpeg), (width: 768, height: 512));
      expect(jpeg.length, lessThanOrEqualTo(2 * 1024 * 1024));
      // The transparent frame is white, the opaque square stays red (BGR).
      final corner = _mean(jpeg, cv.Rect(0, 0, 100, 60));
      expect(corner, everyElement(greaterThan(245)));
      final middle = _mean(jpeg, cv.Rect(334, 206, 100, 100));
      expect(middle[2], greaterThan(235));
      expect(middle[0], lessThan(20));
      expect(middle[1], lessThan(20));
      expect(request.parts.whereType<AiText>().single.text,
          'The figure is called "Hoppel". It is: rabbit.');
      expect(parts.parts.single.label, 'arm');
      expect(parts.model, 'google/answering-model');
      expect(parts.costUsd, 0.002);
    });

    test('an opaque JPEG figure is sent as it is, scaled', () async {
      gateway.json = const {'parts': []};
      final parts = await analyzer.findParts(PartsInput(
          image: _image(400, 900), width: 400, height: 900, language: 'de'));
      expect(_size(_sentImage(gateway.requests.single)),
          (width: 341, height: 768));
      expect(gateway.requests.single.parts, hasLength(1));
      expect(parts.parts, isEmpty);
    });

    test('a gray image is sent in colour', () {
      final jpeg = aiImageSync(_image(50, 40, channels: 1, ext: '.png'),
          maxLongSide: 768, onWhite: true);
      expect(_size(jpeg), (width: 50, height: 40));
    });

    test('bytes that are no image are an argument error', () {
      expect(() => aiImageSync(Uint8List.fromList([1, 2, 3]), maxLongSide: 10),
          throwsArgumentError);
    });
  });

  group('assessFigure (plan ask-the-ai-again)', () {
    test('sends the figure on white, at most 768 px, with name and what',
        () async {
      gateway.json = {
        'what': 'Hase',
        'name': 'Hoppel',
        'role': 'actor',
        'makesSounds': true,
        'view': 'front',
        'heading': 0,
        'sizeClass': 'small',
        'summary': 'Ein Hase.',
        'tags': {
          'kind': ['animal'],
        },
        'wings': 2,
      };
      final sprite = _image(1200, 800, channels: 4, ext: '.png');
      final assessment = await analyzer.assessFigure(FigureInput(
          image: sprite,
          width: 1200,
          height: 800,
          language: 'de',
          name: 'Hoppel',
          what: 'Hase'));
      final request = gateway.requests.single;
      expect(request.slot, AiModelSlot.vision);
      expect(request.schemaName, 'figure_assessment');
      final jpeg = _sentImage(request);
      expect(_size(jpeg), (width: 768, height: 512));
      // The transparent frame is white.
      expect(
          _mean(jpeg, cv.Rect(0, 0, 100, 60)), everyElement(greaterThan(245)));
      expect(request.parts.whereType<AiText>().single.text,
          'The figure is called "Hoppel". It is: Hase.');
      expect(assessment.finding.name, 'Hoppel');
      expect(assessment.finding.summary, 'Ein Hase.');
      expect(assessment.extras, {'wings': 2}, reason: 'kept, never dropped');
      expect(assessment.model, 'google/answering-model');
      expect(assessment.costUsd, 0.002);
      expect(assessment.language, 'de');
    });

    test('a cut or unreadable answer is invalid output; failures map',
        () async {
      final input = FigureInput(
          image: _image(300, 300), width: 300, height: 300, language: 'en');
      // A cut answer (`finish_reason: length`) reaches the analyzer as the gateway's invalid
      // output.
      gateway.failure = const AiInvalidOutput();
      await expectLater(
          analyzer.assessFigure(input), throwsA(isA<AnalysisInvalidOutput>()));
      gateway.failure = const AiNoCredit();
      await expectLater(
          analyzer.assessFigure(input), throwsA(isA<AnalysisNoCredit>()));
      gateway
        ..failure = null
        ..json = const {'figures': []};
      await expectLater(
          analyzer.assessFigure(input), throwsA(isA<AnalysisInvalidOutput>()));
    });

    test('an estimate and the request that follows prepare the image once',
        () async {
      var prepared = 0;
      final counting = OpenRouterDrawingAnalyzer(gateway,
          prepare: (image, {required maxLongSide, onWhite = false}) async {
        prepared++;
        expect(maxLongSide, 768);
        expect(onWhite, isTrue);
        return image;
      });
      gateway
        ..cost = const CostEstimate(minUsd: 0.0001, maxUsd: 0.004)
        ..json = const {'what': 'Hase'};
      final input = FigureInput(
          image: _image(300, 300), width: 300, height: 300, language: 'en');
      final cost = await counting.estimateFigure(input);
      expect((cost!.minUsd, cost.maxUsd), (0.0001, 0.004));
      expect(gateway.estimates.single.schemaName, 'figure_assessment');
      await counting.assessFigure(input);
      expect(prepared, 1);
    });
  });

  test('the provider builds the analyzer on the AI gateway', () {
    final container = ProviderContainer(
        overrides: [aiGatewayProvider.overrideWithValue(_FakeGateway())]);
    addTearDown(container.dispose);
    expect(container.read(drawingAnalyzerProvider),
        isA<OpenRouterDrawingAnalyzer>());
  });
}
