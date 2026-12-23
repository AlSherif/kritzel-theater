// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_metadata.dart'
    show measureDrawingSync;
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_segmenter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/cut_assist.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../support/test_photos.dart';
import '../support/sync_cutter.dart';
import 'story_effects_inventory.dart';
import 'story_eval.dart' show inputsById;
import 'story_spike_records.dart' show mapStory, storyOut;
import 'story_inputs.dart';
import 'story_modifiers.dart';

/// The developer player's bundle (plan story-generation-spike, Decision 8): the recorded story
/// answers (`docs/evaluations/story-generation/raw/`) mapped to format v2 (plan
/// script-format-change, T6; no requests) with the images they need, built
/// offline from the test photos the way the app builds them (presort, cut assist with the
/// recorded scan answers, cut-outs, plates with the figures painted out). Local only: its
/// pictures are never committed. Opt-in (it cuts six photos):
///
/// ```sh
/// KRITZEL_STORY_BUNDLE=1 flutter test test/eval/story_player_bundle_test.dart
/// ```
///
/// Writes `build/eval/story-player/` (`index.json`, `stories/`, `figures/`, `plates/`); see
/// `tool/story_player_main.dart` for how to watch the stories. For the effects spike (plan
/// effects-spike, T3) `index.json` also holds each plate's main colours (`palettes`, measured by
/// `drawings`' own code) and per story the stage wishes of its answer (`effects`, from the
/// effects inventory), which the player's story overlay plays; the effect steps the stage plays
/// itself since format v2.
const bundleDir = 'build/eval/story-player';

void main() {
  final run = Platform.environment['KRITZEL_STORY_BUNDLE'] == '1';

  test('the developer player\'s bundle', () async {
    final out = Directory(bundleDir);
    if (out.existsSync()) out.deleteSync(recursive: true);
    final photos = {for (final p in loadInputPhotos()) p.name: p};
    final truths = {for (final t in loadTruth()) t.name: t};

    // The stories: every recorded answer (`raw/`) mapped afresh to format v2 (plan
    // script-format-change, T6: no requests), so the stage plays its effects, transformations,
    // sizes and journeys itself; the figures and plates they use; per story its stage wishes.
    final inputs = inputsById(buildInputs(photos.values.toList()));
    // The story modifiers spike's answers come too (plan story-modifiers-spike, Decision 6),
    // under `stories/modifiers/`, tagged with their tone, genre and seed.
    final prompts = {
      for (final p in [
        ...storyPrompts,
        ...modifierPrompts(ModifierRun.values.toSet()),
      ])
        p.id: p,
    };
    final effects = <String, Object?>{};
    final stories = <Map<String, Object?>>[];
    final figuresUsed = <String>{};
    final platesUsed = <String>{};
    final needsBefore = <String, int>{}, needsNow = <String, int>{};
    for (final (answer, folder) in [
      for (final a in readAnswers('$storyOut/raw')) (a, ''),
      if (Directory('$modifiersOut/raw').existsSync())
        for (final a in readAnswers('$modifiersOut/raw')) (a, 'modifiers/'),
    ]) {
      final draft = answer.story;
      final prompt = prompts[answer.prompt];
      if (answer.failed || draft == null || prompt == null) continue;
      final mapped = mapStory(draft, inputs[prompt.input]!);
      if (mapped.problems.isNotEmpty ||
          validateScript(mapped.script) is! ValidScript) {
        continue;
      }
      for (final (from, into) in [
        (answer.needs, needsBefore),
        (mapped.needs, needsNow),
      ]) {
        for (final MapEntry(:key, :value) in from.entries) {
          into[key] = (into[key] ?? 0) + value;
        }
      }
      final script = mapped.script;
      final relative =
          '$folder${answer.file.replaceAll('.json', '.story.json')}';
      final now = DateTime.utc(2026, 12, 19);
      final story = Story(
        id: StoryId(relative
            .replaceAll('.story.json', '')
            .replaceAll(RegExp(r'[^A-Za-z0-9_.-]+'), '-')),
        title: draft.title.isEmpty ? answer.prompt : draft.title,
        language: answer.language,
        createdAt: now,
        updatedAt: now,
        tags: [
          'model:${answer.model}',
          'flow:${answer.flow}',
          'prompt:${answer.prompt}',
          if (prompt.tone case final t?) 'tone:${t.id}',
          if (prompt.genre case final g?) 'genre:${g.id}',
          if (prompt.seed case final s?) 'seed:${s.id}',
        ],
        content: ScriptedStory(script),
      );
      figuresUsed.addAll(story.figures.map((f) => f.id));
      for (final scene in script.scenes) {
        for (final backdrop in [
          scene.backdrop,
          if (scene.travel case final travel?) travel.tile,
        ]) {
          if (backdrop case ImageBackdrop(:final drawing)) {
            platesUsed.add(drawing.id);
          }
        }
      }
      File('$bundleDir/stories/$relative')
        ..createSync(recursive: true)
        ..writeAsStringSync(
            const JsonEncoder.withIndent(' ').convert(encodeStory(story)));
      // The stage plays the effect steps itself now; the overlay keeps only the stage wishes
      // (what format v2 still can't hold), to watch how they would look.
      final wishes = wishesOf(answer);
      final played = [
        for (final scene in script.scenes)
          for (final step in scene.timeline)
            for (final s in step is TogetherStep ? step.steps : [step])
              if (s is StageEffectStep ||
                  s is FigureEffectStep ||
                  s is TransformStep)
                s,
      ];
      effects['stories/$relative'] = [
        for (final (i, scene) in script.scenes.indexed)
          {
            'scene': i,
            'plate': switch (scene.backdrop) {
              ImageBackdrop(:final drawing) => drawing.id,
              _ => null,
            },
            'transitionSeconds':
                scene.transition.duration.inMilliseconds / 1000,
            'steps': const <Object?>[],
            'wishes': [
              for (final w in wishes.where((w) => w.scene == i))
                {'text': w.text, 'kinds': w.kinds},
            ],
          },
      ];
      stories.add({
        'file': 'stories/$relative',
        'title': story.title,
        'language': story.language,
        'tags': story.tags,
        'effects': played.length,
        'wishes': wishes.length,
      });
    }
    // ignore: avoid_print
    print(
        'Format needs of these stories as recorded (format v1): $needsBefore; '
        'in format v2: $needsNow');

    // Per photo: the cut-outs matched to the recorded findings, as the review makes them.
    final cutter = SyncCutter();
    final figures = <String, Object?>{};
    final cuts = <String, Map<int, FigureCut>>{};
    final sheets = <String, Uint8List>{};
    for (final photo in photos.values) {
      final drawing = truths[photo.name]!.straightened();
      sheets[photo.name] = drawing;
      final image = prepareSync(drawing);
      final local = figuresFromCandidates(segmentSync(drawing),
          drawingWidth: photo.width,
          drawingHeight: photo.height,
          width: image.width,
          height: image.height);
      final findings = photo.analysis.figures;
      final all = List.generate(findings.length, (i) => i);
      final assisted = withFindings(
          await assistCut(local, findings, all, image: image, cutter: cutter),
          findings,
          all,
          width: image.width,
          height: image.height);
      final matched = [
        for (final f in assisted)
          if (f.ai case final ai?) (ai.finding, f.mask),
      ];
      // Stand-in for the family's review: holes inside a cut close (a split part can miss an
      // unpainted face); the cuts are otherwise as the cut assist makes them.
      final cutOut =
          cutOutSync(drawing, [for (final m in matched) _withoutHoles(m.$2)]);
      final byFinding = cuts[photo.name] = {};
      for (final (i, (finding, _)) in matched.indexed) {
        if (cutOut[i] case final cut?) byFinding[finding] = cut;
      }
      for (final MapEntry(key: finding, value: cut) in byFinding.entries) {
        final id = '${photo.name}/$finding';
        final orientation = findings[finding].orientation;
        final file = 'figures/${photo.name}__$finding.png';
        File('$bundleDir/$file')
          ..createSync(recursive: true)
          ..writeAsBytesSync(cut.spritePng);
        figures[id] = {
          'file': file,
          'view': orientation?.view.name ?? 'side',
          'heading': orientation?.headingDeg ?? 0,
        };
      }
    }

    // The plates: the photo with its taken-out figures and the cast painted ones painted out.
    final plates = <String, String>{};
    final palettes = <String, Object?>{};
    for (final ref in platesUsed) {
      final parts = ref.split(':');
      final photo = photos[parts[1]]!;
      final removed = {
        for (final f in photo.figures)
          if (f.takenOut) f.finding,
        if (parts.length > 2) ...parts[2].split(',').map(int.parse),
      };
      final actors = [
        for (final finding in removed)
          if (cuts[photo.name]![finding] case final cut?)
            (box: cut.box, maskPng: cut.maskPng),
      ];
      final file =
          'plates/${ref.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')}.jpg';
      final jpeg = removeActorsSync(sheets[photo.name]!, actors);
      File('$bundleDir/$file')
        ..createSync(recursive: true)
        ..writeAsBytesSync(jpeg);
      plates[ref] = file;
      palettes[ref] = [
        for (final c in measureDrawingSync(jpeg).colours)
          {'argb': c.argb, 'share': c.share},
      ];
    }

    final missing = figuresUsed.where((f) => !figures.containsKey(f)).toList();
    File('$bundleDir/index.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'stories': stories,
      'figures': figures,
      'plates': plates,
      'palettes': palettes,
      'effects': effects,
      'missingFigures': missing,
    }));
    // ignore: avoid_print
    print('${stories.length} stories, ${figures.length} figures, '
        '${plates.length} plates; figures without a cut-out (shown as '
        'placeholders): ${missing.join(', ')}');
    expect(stories, isNotEmpty);
  },
      skip: storyInputsSkip ??
          (!Directory('$storyOut/raw').existsSync()
              // The recorded story answers were written on the real drawings and left the
              // repository (plan replace-real-drawings); the owner keeps them locally in
              // `samples/eval-records/`.
              ? 'No recorded story answers in $storyOut/raw'
              : run
                  ? false
                  : 'Set KRITZEL_STORY_BUNDLE=1 (local, cuts six photos)'),
      timeout: const Timeout(Duration(minutes: 10)));
}

/// [mask] with every hole inside its outer outlines filled.
Mask _withoutHoles(Mask mask) {
  final mat = cv.Mat.zeros(mask.height, mask.width, cv.MatType.CV_8UC1);
  try {
    mat.data.setAll(0, mask.pixels);
    final (contours, hierarchy) =
        cv.findContours(mat, cv.RETR_EXTERNAL, cv.CHAIN_APPROX_SIMPLE);
    cv.drawContours(mat, contours, -1, cv.Scalar.all(255), thickness: -1);
    hierarchy.dispose();
    return Mask(mask.width, mask.height, Uint8List.fromList(mat.data));
  } finally {
    mat.dispose();
  }
}
