// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/image_check/data/onnx_picture_scorer.dart';
import 'package:material_ui/material_ui.dart';

import 'fixtures/test_photos.dart';
import 'support/parent_gate.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/tapping.dart';

/// The image check on a real device (plan image-check, T4 and T5): the bundled model through
/// the app's own `CheckPictures` on made-up pictures only (the six device photos and the sample
/// pack's drawings, cut-outs and plates from the build): none is flagged and none is left
/// unchecked at 0.8; with the threshold at 0 every picture is flagged, which proves the path
/// from the tensor to the finding without any explicit picture. Then the flow with that forced
/// flag in the running app, through the app's real parent gate: an export ends in "Share
/// anyway", an upload is blocked. Skipped with a message when the build has no model
/// (`python3 scripts/fetch_assets.py`). Times go into the job summary; no picture, score or
/// result is stored or sent.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();

  final summary = <String>[];
  void report(String line) {
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  /// The made-up pictures in the build: the six device photos, then the sample pack's.
  Future<List<PictureToCheck>> madeUpPictures() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final pack = manifest
        .listAssets()
        .where((a) =>
            a.startsWith('assets/samples/drawings/') &&
            (a.endsWith('.png') || a.endsWith('.jpg')) &&
            !a.endsWith('.mask.png'))
        .toList()
      ..sort();
    return [
      for (final MapEntry(:key, :value) in testPhotos.entries)
        PictureToCheck('photos/$key', value),
      for (final asset in pack)
        PictureToCheck(
            asset, (await rootBundle.load(asset)).buffer.asUint8List()),
    ];
  }

  testWidgets(
      'the bundled model flags no made-up picture at 0.8 and every one at 0',
      (tester) async {
    final scorer = OnnxPictureScorer();
    if (!(await tester.runAsync(scorer.available))!) {
      report('image check: SKIPPED, the build carries no image check model '
          '(python3 scripts/fetch_assets.py)');
      markTestSkipped('the build carries no image check model');
      return;
    }
    final pictures = (await tester.runAsync(madeUpPictures))!;
    expect(pictures.length, greaterThan(20));

    // The app's own wiring: the provider's CheckPictures with the bundled model.
    final container = kritzelAppContainer();
    addTearDown(container.dispose);
    final watch = Stopwatch()..start();
    final outcome = (await tester
        .runAsync(() => container.read(checkPicturesProvider)(pictures)))!;
    watch.stop();
    expect(outcome, isA<PicturesClear>(),
        reason: switch (outcome) {
          PicturesFlagged(:final ids) => 'flagged: $ids',
          PicturesNotChecked(:final ids) => 'not checked: $ids',
          PicturesClear() => null,
        });
    report('image check: ${pictures.length} made-up pictures in '
        '${watch.elapsedMilliseconds} ms '
        '(${(watch.elapsedMilliseconds / pictures.length).toStringAsFixed(0)} ms each), '
        'none flagged at 0.8');

    final scores = (await tester
        .runAsync(() => scorer.scores([for (final p in pictures) p.bytes])))!;
    expect(scores.every((s) => s != null), isTrue);
    final highest = scores.whereType<double>().reduce((a, b) => a > b ? a : b);
    expect(highest, lessThan(const ImageCheckRules().flagAt));
    report('image check: highest score ${highest.toStringAsFixed(3)}');

    final forced = CheckPictures(
        [ScoreChecker(scorer, rules: const ImageCheckRules(flagAt: 0))]);
    final photos = pictures.take(testPhotos.length).toList();
    final flagged = (await tester.runAsync(() => forced(photos)))!;
    expect(flagged, isA<PicturesFlagged>());
    expect((flagged as PicturesFlagged).ids, [for (final p in photos) p.id]);
  });

  for (final way in ShareWay.values) {
    testWidgets(
        'the flow with a forced flag through the real parent gate (${way.name})',
        (tester) async {
      const locale = Locale('en');
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      Future<void> waitFor(String what, Finder finder,
          {Duration limit = const Duration(seconds: 30)}) async {
        final clock = Stopwatch()..start();
        while (finder.evaluate().isEmpty) {
          if (clock.elapsed > limit) fail('$what: not within $limit');
          await tester.pump(const Duration(milliseconds: 200));
        }
      }

      final scorer = OnnxPictureScorer();
      final withModel = (await tester.runAsync(scorer.available))!;
      final PictureChecker checker = withModel
          ? ScoreChecker(scorer, rules: const ImageCheckRules(flagAt: 0))
          : const _FlagsEverything();
      report('image check flow (${way.name}): '
          '${withModel ? 'the bundled model at 0' : 'a stand-in (no model)'}');

      await pumpKritzelApp(tester, overrides: [
        pictureCheckersProvider.overrideWithValue([checker]),
      ]);
      await waitFor('start screen', find.byKey(const ValueKey('settings')),
          limit: const Duration(minutes: 2));
      await tester.pumpAndSettle();

      ShareCheckResult? result;
      final pictures = [
        for (final MapEntry(:key, :value) in testPhotos.entries.take(2))
          PictureToCheck('photos/$key', value),
      ];
      final navigator =
          tester.state<NavigatorState>(find.byType(Navigator).first);
      unawaited(navigator.push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => Center(
                    child: FilledButton(
                      key: const ValueKey('imageCheckTryShare'),
                      onPressed: () async => result =
                          await sharePicturesAfterCheck(context, ref,
                              pictures: pictures, way: way),
                      child: const Text('Share'),
                    ),
                  ),
                ),
              ))));
      await waitFor(
          'share button', find.byKey(const ValueKey('imageCheckTryShare')));
      await tester.pumpAndSettle();
      await tapWhenFree(
          tester, find.byKey(const ValueKey('imageCheckTryShare')));
      await waitFor(
          'the warning', find.byKey(const ValueKey('imageCheckWarning')),
          limit: const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNothing,
          reason: 'the warning shows no picture');

      await tapWhenFree(
          tester, find.byKey(const ValueKey('imageCheckGrownUpLooks')));
      await passParentGate(tester);
      await waitFor(
          'the grown-ups\' page', find.byKey(const ValueKey('imageCheckPage')));
      await tester.pumpAndSettle();
      for (final p in pictures) {
        expect(
            find.byKey(ValueKey('imageCheckPicture-${p.id}')), findsOneWidget);
      }
      switch (way) {
        case ShareWay.export:
          await tapWhenFree(
              tester, find.byKey(const ValueKey('imageCheckShareAnyway')));
          await tester.pumpAndSettle();
          expect(result?.after, ShareAfterCheck.allowedByParent);
        case ShareWay.upload:
          expect(find.byKey(const ValueKey('imageCheckShareAnyway')),
              findsNothing);
          expect(find.byKey(const ValueKey('imageCheckUploadBlocked')),
              findsOneWidget);
          await tapWhenFree(
              tester, find.byKey(const ValueKey('imageCheckClose')));
          await tester.pumpAndSettle();
          expect(result?.after, ShareAfterCheck.stopped);
      }
      expect(find.byKey(const ValueKey('imageCheckPage')), findsNothing);
    });
  }
}

/// Flags every picture: the flow's stand-in in a build without the model.
final class _FlagsEverything implements PictureChecker {
  const _FlagsEverything();

  @override
  Future<bool> available() async => true;

  @override
  Future<List<PictureFinding>> check(List<Uint8List> pictures,
          {bool Function()? cancelled,
          void Function(int done)? onProgress}) async =>
      [for (final _ in pictures) PictureFinding.flagged];
}
