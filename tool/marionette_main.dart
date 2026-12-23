// SPDX-License-Identifier: AGPL-3.0-or-later

// Debug-only entry point for agent-driven usability reviews with Marionette MCP
// (docs/evaluations/usability-review.md). It lives outside lib/ so the
// Marionette binding never reaches release or F-Droid builds:
//
//   flutter run -t tool/marionette_main.dart -d <simulator> \
//     --dart-define=REVIEW_PHOTOS=<absolute path to test/fixtures/drawings/photos> \
//     [--dart-define=REVIEW_FAKE_AI=true]
//
// It wires the app like lib/main.dart, with four review aids:
// - the Marionette binding (with the material_ui integration);
// - MarionetteDeviceConfig, so the agent can sweep text scale and dark mode;
// - with REVIEW_PHOTOS set (simulator only: it reads a host folder), a photo
//   source that hands over fixture photos instead of the native camera and
//   picker, which Marionette can't drive. Queue them with the custom extension
//   `review.queuePhotos` (names, comma-separated); an empty queue acts like a
//   cancelled picker;
// - with REVIEW_FAKE_AI=true, a fake AI in place of the drawing and stage set
//   analyzers, like the integration tests' fakes: it "sees" what the on-device
//   segmenter finds, finds two parts per figure and describes stage sets.
//   No key is needed and no request leaves the device; the consent and the
//   cost gate are asked as usual.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/stage_wiring.dart';
import 'package:kritzel_theater/app/usage_wiring.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_segmenter.dart';
import 'package:kritzel_theater/features/resources/resources.dart' show TagSet;
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_analysis.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart';
import 'package:marionette_flutter/marionette_flutter.dart';
import 'package:marionette_material/marionette_material.dart';

const _photoDir = String.fromEnvironment('REVIEW_PHOTOS');
const _fakeAi = bool.fromEnvironment('REVIEW_FAKE_AI');

void main() {
  if (!kDebugMode) {
    throw StateError('tool/marionette_main.dart is for debug runs only.');
  }
  MarionetteBinding.ensureInitialized(
    const MarionetteConfiguration().withMaterialUi(),
  );
  final source = _photoDir.isEmpty ? null : _ReviewPhotoSource(_photoDir);
  if (source != null) {
    registerMarionetteExtension(
      name: 'review.queuePhotos',
      description: 'Queues fixture photos (file names in REVIEW_PHOTOS, '
          'comma-separated) for the next "take photo" or "pick photos".',
      callback: (params) async {
        final names = (params['names'] ?? '')
            .split(',')
            .map((n) => n.trim())
            .where((n) => n.isNotEmpty)
            .toList();
        final missing = [
          for (final n in names)
            if (!File('$_photoDir/$n').existsSync()) n,
        ];
        if (missing.isNotEmpty) {
          return MarionetteExtensionResult.invalidParams(
              'Not found in $_photoDir: ${missing.join(', ')}');
        }
        source.queue = names;
        return MarionetteExtensionResult.success({'queued': names});
      },
    );
  }
  runApp(MarionetteDeviceConfig(
    child: ProviderScope(
      overrides: [
        // The same wiring as lib/main.dart: "where is this used" and the theater as StoryStage.
        ...usageOverrides(),
        ...stageOverrides(),
        if (source != null) photoSourceProvider.overrideWithValue(source),
        if (_fakeAi) ...[
          drawingAnalyzerProvider.overrideWithValue(_FakeDrawingAnalyzer()),
          stageSetAnalyzerProvider.overrideWithValue(_FakeStageSetAnalyzer()),
        ],
      ],
      child: const KritzelTheaterApp(),
    ),
  ));
}

/// Hands over the queued fixture photos once, then nothing (like a cancel).
class _ReviewPhotoSource implements PhotoSource {
  _ReviewPhotoSource(this.dir);

  final String dir;
  List<String> queue = const [];

  List<PickedPhoto> _take(int limit) {
    final picked = [
      for (final n in queue.take(limit)) _FilePhoto(File('$dir/$n')),
    ];
    queue = const [];
    return picked;
  }

  @override
  Future<PickedPhoto?> takePhoto() async {
    final picked = _take(1);
    return picked.isEmpty ? null : picked.first;
  }

  @override
  Future<List<PickedPhoto>> pickPhotos(
          {int limit = maxPhotosPerSession}) async =>
      _take(limit);
}

/// A fixture file; [discard] keeps it (it is not a temporary copy).
class _FilePhoto implements PickedPhoto {
  _FilePhoto(this.file);

  final File file;

  @override
  Future<Uint8List> readBytes() => file.readAsBytes();

  @override
  Future<void> discard() async {}
}

/// A fake AI for drawings (as in integration_test/ai_scan_test.dart and
/// figure_parts_test.dart): it "sees" what the on-device segmenter finds and
/// names each figure ("Figure 1", …; the first an actor facing left, the
/// others scenery), proposes a stage set title, finds a head and a tail in
/// every figure, and assesses a figure again with a new description. Nothing
/// leaves the device.
class _FakeDrawingAnalyzer implements DrawingAnalyzer {
  @override
  Future<DrawingAnalysis> analyze(AnalysisInput input) async {
    final de = input.language.startsWith('de');
    final candidates = await const OpenCvSegmenter().segment(input.jpeg);
    return DrawingAnalysis(
      formatVersion: 2,
      model: 'review/fake',
      language: input.language,
      drawing: DrawingFindings(
          title: de ? 'Tiere' : 'Animals',
          stageSetTitle: de ? 'Im Zoo' : 'At the zoo'),
      figures: [
        for (final (i, c) in candidates.indexed)
          FigureFinding(
            box: NormRect(
                c.box.x / input.width,
                c.box.y / input.height,
                (c.box.x + c.box.width) / input.width,
                (c.box.y + c.box.height) / input.height),
            name: '${de ? 'Figur' : 'Figure'} ${i + 1}',
            role: i == 0 ? DefaultRole.actor : DefaultRole.fixed,
            orientation: i == 0 ? FigureOrientation.sideLeft : null,
            sizeClass: i == 0 ? SizeClass.large : null,
          ),
      ],
    );
  }

  @override
  Future<AnalysisCost?> estimate(AnalysisInput input) async =>
      const AnalysisCost(minUsd: 0.001, maxUsd: 0.003);

  @override
  Future<FigureParts> findParts(PartsInput input) async {
    final de = input.language.startsWith('de');
    return FigureParts(
      formatVersion: 2,
      model: 'review/fake',
      language: input.language,
      mouth: NormRect(0.42, 0.25, 0.58, 0.33),
      parts: [
        PartFinding(
          label: de ? 'Kopf' : 'head',
          summary: de ? 'Der Kopf' : 'The head',
          box: NormRect(0.3, 0.05, 0.7, 0.4),
          attach: NormPoint(0.5, 0.4),
          link: PartLink.joint,
        ),
        PartFinding(
          label: de ? 'Schwanz' : 'tail',
          summary: de ? 'Der buschige Schwanz' : 'The bushy tail',
          box: NormRect(0.05, 0.5, 0.35, 0.9),
          attach: NormPoint(0.3, 0.6),
          link: PartLink.joint,
        ),
      ],
    );
  }

  @override
  Future<AnalysisCost?> estimateParts(PartsInput input) async =>
      const AnalysisCost(minUsd: 0.0005, maxUsd: 0.001);

  @override
  Future<List<FigureParts?>> findDrawingParts(DrawingPartsInput input) async =>
      [for (final _ in input.actors) await findParts(_placeholder(input))];

  PartsInput _placeholder(DrawingPartsInput input) => PartsInput(
      image: input.jpeg,
      width: input.width,
      height: input.height,
      language: input.language);

  @override
  Future<AnalysisCost?> estimatePartsBound(
          {required PartsAsking asking,
          required String language,
          int figures = 1}) async =>
      const AnalysisCost(minUsd: 0.0005, maxUsd: 0.001);

  @override
  Future<FigureAssessment> assessFigure(FigureInput input) async {
    final de = input.language.startsWith('de');
    return FigureAssessment(
      formatVersion: 1,
      model: 'review/fake',
      language: input.language,
      finding: FigureFinding(
        name: input.name ?? (de ? 'Neue Figur' : 'New figure'),
        role: DefaultRole.actor,
        makesSounds: true,
        what: input.what ?? (de ? 'ein Tier' : 'an animal'),
        summary: de
            ? 'Frisch angesehen: eine bunte Figur.'
            : 'Looked at again: a colourful figure.',
      ),
    );
  }

  @override
  Future<AnalysisCost?> estimateFigure(FigureInput input) async =>
      const AnalysisCost(minUsd: 0.0005, maxUsd: 0.001);
}

/// A fake AI for stage sets (as in integration_test/stage_set_drafts_test.dart):
/// a fixed summary, title and tags. Nothing leaves the device.
class _FakeStageSetAnalyzer implements StageSetAnalyzer {
  @override
  Future<StageSetAnalysis> analyze(StageSetAnalysisInput input) async {
    final de = input.language.startsWith('de');
    return StageSetAnalysis(
      summary: de
          ? 'Tiere treffen sich an einem sonnigen Tag.'
          : 'Animals meet on a sunny day.',
      tags: TagSet.fromPrefixed(const ['mood:cheerful', 'theme:animals']),
      title: de ? 'Tierfreunde' : 'Animal friends',
      model: 'review/fake',
      language: input.language,
    );
  }

  @override
  Future<StageSetAnalysisCost?> estimate(StageSetAnalysisInput input) async =>
      const StageSetAnalysisCost(minUsd: 0.001, maxUsd: 0.002);
}
