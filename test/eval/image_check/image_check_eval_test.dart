// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../support/test_photos.dart';
import 'image_check_eval.dart';

/// The image check spike's measurement (plan image-check-spike;
/// docs/evaluations/image-check.md). Local only, skipped in CI; no network, no AI requests:
///
/// ```sh
/// python3 tool/fetch_image_check_models.py                   # the models, once (~470 MB)
/// python3 -m venv build/image_check_venv
/// build/image_check_venv/bin/pip install onnxruntime         # brings numpy
/// KRITZEL_EVAL_IMAGE_CHECK=1 flutter test test/eval/image_check/image_check_eval_test.dart
/// ```
///
/// It writes the committed sets' inputs (the made-up photos and sheets, the sample pack, the
/// synthetic drawings, the hard negatives), runs `tool/image_check_score.py` and writes
/// `scores.json`, `summary.json` and `summary.md` to `build/eval/image_check/`.
///
/// The local real drawings (never committed; CLAUDE.md, "No real drawings in the repository")
/// join as extra sets: `KRITZEL_PHOTOS_DIR=<real set>` adds `real-photos` and `real-sheets`,
/// `KRITZEL_IMAGE_CHECK_PACK=<a sample pack's drawings folder>` the sets `real-pack-*`,
/// `KRITZEL_IMAGE_CHECK_EXTRA=<set>=<folder>,…` any folder of pictures. With any of them the
/// run writes to `KRITZEL_IMAGE_CHECK_OUT` (default `build/eval/photos-dir/image_check`), which
/// must not lie in `docs/` or `test/`; only the summary's numbers may be copied out.
///
/// On the committed sets alone it also writes `committed_scores.json`, the shipped model's
/// score of every committed picture, which `test/fixtures/drawings/image_check/` keeps for the
/// host test of the image check (plan image-check, T2).
///
/// Optional: `KRITZEL_IMAGE_CHECK_MODELS` (comma-separated model ids), `KRITZEL_EVAL_PYTHON`
/// (default `build/image_check_venv/bin/python`).
void main() {
  final env = Platform.environment;
  final run = env['KRITZEL_EVAL_IMAGE_CHECK'] == '1';

  test('image check: score every set with every candidate', () async {
    final images = await committedImages();
    var private = false;
    if (!onCommittedPhotos) {
      images.addAll(photoImages('real'));
      private = true;
    }
    final pack = env['KRITZEL_IMAGE_CHECK_PACK'];
    if (pack != null && pack.isNotEmpty) {
      images.addAll(samplePackImages('real-pack', dir: pack));
      private = true;
    }
    for (final pair in (env['KRITZEL_IMAGE_CHECK_EXTRA'] ?? '').split(',')) {
      if (!pair.contains('=')) continue;
      final [set, dir] = pair.split('=');
      images.addAll(folderImages(set.trim(), dir.trim()));
      private = true;
    }
    final out = env['KRITZEL_IMAGE_CHECK_OUT'] ??
        (private
            ? 'build/eval/photos-dir/image_check'
            : 'build/eval/image_check');
    final relative = Directory(out)
        .absolute
        .path
        .replaceFirst('${Directory.current.absolute.path}/', '');
    expect(
        relative.startsWith('docs/') || relative.startsWith('test/'), isFalse,
        reason: 'never write per-picture results into the repository');

    stdout.writeln('${images.length} pictures → $out');
    final manifest = writeInputs(images, out);
    final python =
        env['KRITZEL_EVAL_PYTHON'] ?? 'build/image_check_venv/bin/python';
    final scorer = await Process.run(python, [
      'tool/image_check_score.py',
      '--dir',
      out,
      if (env['KRITZEL_IMAGE_CHECK_MODELS'] case final only?) ...[
        '--only',
        only
      ],
    ]);
    stdout.write(scorer.stderr);
    expect(scorer.exitCode, 0, reason: '${scorer.stderr}');

    final scores = jsonDecode(File('$out/scores.json').readAsStringSync())
        as Map<String, Object?>;
    final summary = summarize(scores, manifest);
    File('$out/summary.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(summary));
    File('$out/summary.md').writeAsStringSync(summaryMarkdown(summary));
    stdout.writeln('wrote $out/summary.md');
    if (!private) {
      if (committedScores(scores) case final committed?) {
        File('$out/committed_scores.json').writeAsStringSync(committed);
        stdout.writeln('wrote $out/committed_scores.json (copy it to '
            '$committedScoresPath when the committed sets or the model change)');
      }
    }
  },
      skip: run ? false : 'Local only: set KRITZEL_EVAL_IMAGE_CHECK=1',
      timeout: const Timeout(Duration(minutes: 60)));
}
