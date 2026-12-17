// SPDX-License-Identifier: AGPL-3.0-or-later

// The cut assist (plan ai-cut-assist) measured offline on the six real photos: the local presort
// alone against the presort with the AI scan's recorded answers (`docs/evaluations/ai-scan/`, no
// network). Actors and items at ideal (box IoU ≥ 0.7) and acceptable (≥ 0.6), each without
// holding another actor's or item's seed (`test/support/real_photos.dart`). The table goes to
// `build/eval/cut-assist.md` and, by hand, into `docs/evaluations/ai-scan.md` ("Cut assist").

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_segmenter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/cut_assist.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/finding_match.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../support/real_photos.dart';

/// The recorded answers measured: the confirmed default first (asserted), then the other
/// recommended models (reported).
const _answers = [
  (
    dir: 'meta-muse-ember-1.1-minimal',
    label: '`meta/muse-ember-1.1` @minimal (default)'
  ),
  (
    dir: 'meta-muse-ember-1.1-free-minimal',
    label: '`meta/muse-ember-1.1:free` @minimal (round 2)'
  ),
  (
    dir: 'anthropic-claude-haiku-5.5-medium',
    label: '`anthropic/claude-haiku-5.5` @medium'
  ),
];

const _answersDir = 'docs/evaluations/ai-scan';

/// `KRITZEL_EVAL_DETAILS=1`: also a line per finding and figure, and overlays in
/// `build/eval/cut-assist/` (the default model's).
final _details = Platform.environment['KRITZEL_EVAL_DETAILS'] == '1';

/// [OpenCvFigureCutter] on the test's isolate (the same code, without the isolate hop).
final class _SyncCutter implements FigureCutter {
  @override
  Future<ReviewImage> prepare(Uint8List drawing,
          {int maxLongSide = reviewLongSide}) async =>
      prepareSync(drawing, maxLongSide: maxLongSide);

  @override
  Future<Mask> refineEdge(ReviewImage image, Mask mask) async =>
      refineEdgeSync(image, mask);

  @override
  Future<List<Mask>> separate(
          ReviewImage image, Mask figure, List<MaskPoint> seeds,
          {List<int>? groups}) async =>
      separateSync(image, figure, seeds, groups: groups);

  @override
  Future<Mask?> cutInBox(ReviewImage image, NormRect box) async =>
      cutInBoxSync(image, box);

  @override
  Future<List<FigureCut?>> cutOut(Uint8List drawing, List<Mask> workMasks) =>
      throw UnimplementedError();

  @override
  Future<Mask> readMask(Uint8List png) => throw UnimplementedError();
}

/// Counts at ideal and acceptable for actors and items.
final class _Counts {
  _Counts();

  _Counts.of(Map<String, double> actors, Map<String, double> items) {
    add(actors, items);
  }

  int actorsIdeal = 0,
      actorsAcceptable = 0,
      itemsIdeal = 0,
      itemsAcceptable = 0;
  int figures = 0, foundByAi = 0;

  void add(Map<String, double> actors, Map<String, double> items) {
    actorsIdeal += actors.values.where((s) => s >= idealIou).length;
    actorsAcceptable += actors.values.where((s) => s >= acceptableIou).length;
    itemsIdeal += items.values.where((s) => s >= idealIou).length;
    itemsAcceptable += items.values.where((s) => s >= acceptableIou).length;
  }

  void addAll(_Counts other) {
    actorsIdeal += other.actorsIdeal;
    actorsAcceptable += other.actorsAcceptable;
    itemsIdeal += other.itemsIdeal;
    itemsAcceptable += other.itemsAcceptable;
    figures += other.figures;
    foundByAi += other.foundByAi;
  }
}

DrawingAnalysis? _recorded(String dir, String photo) {
  final file = File('$_answersDir/$dir/$photo.json');
  if (!file.existsSync()) return null;
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final raw = json['raw'];
  if (raw is! Map<String, dynamic>) return null;
  return parseScan(raw,
      model: (json['answeredBy'] ?? json['model']) as String, language: 'de');
}

void main() {
  final truths = loadTruth();
  final missing = [
    for (final a in _answers)
      for (final t in truths)
        if (!File('$_answersDir/${a.dir}/${t.name}.json').existsSync())
          '${a.dir}/${t.name}',
  ];
  final defaultMissing =
      missing.any((m) => m.startsWith('${_answers.first.dir}/'));

  test(
      'cut assist on the real photos: more actors acceptable than the presort alone, '
      'no photo loses one (default model; other recommended models reported)',
      () async {
    final cutter = _SyncCutter();
    final lines = <String>[];
    final totals = <String, _Counts>{'presort': _Counts()};
    final perPhoto = <String, Map<String, Map<String, double>>>{};
    // Per photo and run ('presort', '<dir>', '<dir> no join'): the counts.
    final counts = <String, Map<String, _Counts>>{};
    for (final truth in truths) {
      final drawing = truth.straightened();
      final size = cv.imdecode(drawing, cv.IMREAD_COLOR);
      final image = prepareSync(drawing);
      final local = figuresFromCandidates(segmentSync(drawing),
          drawingWidth: size.cols,
          drawingHeight: size.rows,
          width: image.width,
          height: image.height);
      size.dispose();
      List<Mask> masks(List<ReviewFigure> figures) =>
          [for (final f in figures) f.mask];
      final before = acceptableScores(truth, masks(local));
      final beforeItems = acceptableScores(truth, masks(local), items: true);
      totals['presort']!
        ..add(before, beforeItems)
        ..figures += local.length;
      perPhoto[truth.name] = {'presort': before};
      counts[truth.name] = {'presort': _Counts.of(before, beforeItems)};
      lines.add('${truth.name} presort: '
          '${before.map((k, v) => MapEntry(k, v.toStringAsFixed(2)))}');
      for (final a in _answers) {
        final analysis = _recorded(a.dir, truth.name);
        if (analysis == null) continue;
        final unjoined = await assistCut(local, analysis.figures,
            List.generate(analysis.figures.length, (i) => i),
            image: image, cutter: cutter, join: false);
        final noJoin = acceptableScores(truth, masks(unjoined));
        final noJoinItems =
            acceptableScores(truth, masks(unjoined), items: true);
        (totals['${a.dir} no join'] ??= _Counts())
          ..add(noJoin, noJoinItems)
          ..figures += unjoined.length
          ..foundByAi += unjoined.where((f) => f.foundByAi).length;
        counts[truth.name]!['${a.dir} no join'] =
            _Counts.of(noJoin, noJoinItems);
        perPhoto[truth.name]!['${a.dir} no join'] = noJoin;
        final watch = Stopwatch()..start();
        final assisted = await assistCut(local, analysis.figures,
            List.generate(analysis.figures.length, (i) => i),
            image: image, cutter: cutter);
        final ms = watch.elapsedMilliseconds;
        if (_details && a == _answers.first) {
          _overlay(truth, image, local, assisted, analysis,
              'build/eval/cut-assist/${truth.name}.png', lines);
        }
        final after = acceptableScores(truth, masks(assisted));
        final afterItems =
            acceptableScores(truth, masks(assisted), items: true);
        (totals[a.dir] ??= _Counts())
          ..add(after, afterItems)
          ..figures += assisted.length
          ..foundByAi += assisted.where((f) => f.foundByAi).length;
        perPhoto[truth.name]![a.dir] = after;
        counts[truth.name]![a.dir] = _Counts.of(after, afterItems);
        lines.add('${truth.name} ${a.dir} (${assisted.length} figures, '
            '${assisted.where((f) => f.foundByAi).length} found by the AI, $ms ms): '
            '${after.map((k, v) => MapEntry(k, v.toStringAsFixed(2)))}');
      }
    }
    // ignore: avoid_print
    lines.forEach(print);

    final actors = truths.fold(0, (n, t) => n + t.actors.length);
    final items = truths.fold(0, (n, t) => n + t.items.length);
    String row(String label, _Counts c) =>
        '| $label | ${c.actorsIdeal}/$actors | ${c.actorsAcceptable}/$actors | '
        '${c.itemsIdeal}/$items | ${c.itemsAcceptable}/$items | ${c.figures} | '
        '${c.foundByAi} |';
    final table = [
      '| Proposals | Actors ideal (≥ $idealIou) | Actors acceptable (≥ $acceptableIou) | '
          'Items ideal | Items acceptable | Figures proposed | Found by the AI |',
      '| --- | --- | --- | --- | --- | --- | --- |',
      row('Local presort alone', totals['presort']!),
      for (final a in _answers) ...[
        if (totals['${a.dir} no join'] case final c?)
          row('Cut assist without the join, ${a.label}', c),
        if (totals[a.dir] case final c?)
          row('Cut assist with the join, ${a.label}', c),
      ],
    ];
    // Per model and photo: presort → assist without the join → with the join.
    final perModel = [
      for (final a in _answers) ...[
        '',
        '${a.label}, per photo (presort → without the join → with the join):',
        '',
        '| Photo | Actors acceptable | Actors ideal | Items acceptable | Items ideal |',
        '| --- | --- | --- | --- | --- |',
        for (final MapEntry(key: photo, value: runs) in counts.entries)
          if ((runs['presort'], runs['${a.dir} no join'], runs[a.dir])
              case (final p?, final n?, final j?))
            '| $photo | ${[
              for (final f in <int Function(_Counts)>[
                (c) => c.actorsAcceptable,
                (c) => c.actorsIdeal,
                (c) => c.itemsAcceptable,
                (c) => c.itemsIdeal,
              ])
                '${f(p)} → ${f(n)} → ${f(j)}'
            ].join(' | ')} |',
      ],
    ];
    final perPhotoTable = [
      '| Photo | Presort alone | ${[
        for (final a in _answers) a.label
      ].join(' | ')} |',
      '| --- | --- |${' --- |' * _answers.length}',
      for (final MapEntry(key: photo, value: runs) in perPhoto.entries)
        '| $photo | ${[
          for (final run in ['presort', for (final a in _answers) a.dir])
            if (runs[run] case final s?)
              '${s.values.where((v) => v >= acceptableIou).length}/${s.length}'
            else
              '–'
        ].join(' | ')} |',
    ];
    final report = [
      'Rules: box growth ${CutAssistRules.boxGrowth}, ink dilation '
          '${CutAssistRules.inkDilation} px, min share ${CutAssistRules.minBoxShare}, '
          '${CutAssistRules.maxFullSides} full sides at ${CutAssistRules.fullSideShare}, '
          'merge cover ${CutAssistRules.mergeCoverShare}, merge from '
          '${CutAssistRules.mergeMinFindings} finding(s), join inside '
          '${CutAssistRules.joinInsideShare}, IoU ${CutAssistRules.joinMinIou}, gain '
          '${CutAssistRules.joinMinGain}, split part IoU ${CutAssistRules.minSplitIou}',
      '',
      ...table,
      '',
      'Acceptable actors per photo (with the join):',
      '',
      ...perPhotoTable,
      ...perModel,
      if (missing.isNotEmpty) ...['', 'Missing answers: ${missing.join(', ')}'],
    ].join('\n');
    File('build/eval/cut-assist.md')
      ..createSync(recursive: true)
      ..writeAsStringSync('$report\n');
    // ignore: avoid_print
    print(report);

    final assisted = totals[_answers.first.dir]!;
    expect(assisted.actorsAcceptable,
        greaterThan(totals['presort']!.actorsAcceptable),
        reason: 'the assist must raise the acceptable actors');
    // Measured with the own-area seeds (plan scan-follow-ups, 2026-12-17): a change to the
    // assist must not fall below them.
    expect(assisted.actorsAcceptable, greaterThanOrEqualTo(17),
        reason: 'measured 17 of 18 acceptable actors');
    expect(assisted.itemsAcceptable, greaterThanOrEqualTo(20),
        reason: 'measured 20 of 36 acceptable items');
    // The join makes no photo worse (owner, 2026-12-17: the stop condition per photo).
    for (final MapEntry(key: photo, value: runs) in counts.entries) {
      final without = runs['${_answers.first.dir} no join']!,
          joined = runs[_answers.first.dir]!;
      expect(joined.actorsAcceptable,
          greaterThanOrEqualTo(without.actorsAcceptable),
          reason: '$photo: the join loses an acceptable actor');
      expect(
          joined.itemsAcceptable, greaterThanOrEqualTo(without.itemsAcceptable),
          reason: '$photo: the join loses an acceptable item');
    }
    for (final MapEntry(key: photo, value: runs) in perPhoto.entries) {
      final before = runs['presort']!, after = runs[_answers.first.dir]!;
      for (final actor in before.keys) {
        if (before[actor]! >= acceptableIou) {
          expect(after[actor], greaterThanOrEqualTo(acceptableIou),
              reason: '$photo/$actor was acceptable before the assist');
        }
      }
    }
  },
      skip: defaultMissing
          ? 'the recorded answers of the default model are missing '
              '($_answersDir/${_answers.first.dir}; plan ai-scan-contract)'
          : false,
      timeout: const Timeout(Duration(minutes: 5)));
}

/// An overlay to judge the result by eye (local only, not checked in): the local figures in grey,
/// the AI-found ones in red, the AI's boxes in green with their index and name, the expected
/// actors in yellow; and a line per figure.
void _overlay(
    TruthPhoto truth,
    ReviewImage image,
    List<ReviewFigure> local,
    List<ReviewFigure> assisted,
    DrawingAnalysis analysis,
    String path,
    List<String> lines) {
  final picture = cv.imdecode(image.bytes, cv.IMREAD_COLOR);
  final w = image.width, h = image.height;
  void outline(Mask mask, cv.Scalar colour, int thickness) {
    final mat = cv.Mat.zeros(h, w, cv.MatType.CV_8UC1);
    mat.data.setAll(0, mask.pixels);
    final (contours, hierarchy) =
        cv.findContours(mat, cv.RETR_EXTERNAL, cv.CHAIN_APPROX_SIMPLE);
    cv.drawContours(picture, contours, -1, colour, thickness: thickness);
  }

  cv.Rect rect(double x0, double y0, double x1, double y1) => cv.Rect(
      (x0 * w).round(),
      (y0 * h).round(),
      ((x1 - x0) * w).round(),
      ((y1 - y0) * h).round());
  for (final a in truth.actors) {
    cv.rectangle(picture, rect(a.box.x0, a.box.y0, a.box.x1, a.box.y1),
        cv.Scalar(0, 220, 255),
        thickness: 2);
  }
  for (final f in assisted) {
    outline(
        f.mask,
        f.foundByAi ? cv.Scalar(0, 0, 255) : cv.Scalar(140, 140, 140),
        f.foundByAi ? 2 : 1);
  }
  for (final (i, f) in analysis.figures.indexed) {
    final b = f.box;
    if (b == null) continue;
    cv.rectangle(picture, rect(b.x0, b.y0, b.x1, b.y1), cv.Scalar(0, 170, 0));
    cv.putText(
        picture,
        '$i',
        cv.Point((b.x0 * w).round() + 2, (b.y0 * h).round() + 14),
        cv.FONT_HERSHEY_SIMPLEX,
        0.5,
        cv.Scalar(0, 120, 0),
        thickness: 1);
  }
  File(path).createSync(recursive: true);
  cv.imwrite(path, picture);
  for (final (i, f) in analysis.figures.indexed) {
    final b = f.box;
    final shown = assisted.where((r) => r.ai?.finding == i).toList();
    lines.add('  finding $i ${f.name} (${f.role?.name}) '
        '${b == null ? 'no box' : b.toList().map((v) => v.toStringAsFixed(2)).join(',')} → '
        '${shown.isEmpty ? 'none' : shown.map((r) => '${r.foundByAi ? 'AI-cut' : 'local'} '
            '${normalizedBox(r.mask.bounds!, w, h).toList().map((v) => v.toStringAsFixed(2)).join(',')}').join('; ')}');
  }
  for (final f in local) {
    lines.add('  local ${f.key} ${f.defaultRole.name} '
        '${normalizedBox(f.mask.bounds!, w, h).toList().map((v) => v.toStringAsFixed(2)).join(',')}'
        '${assisted.any((r) => r.key == f.key && identical(r.mask, f.mask)) ? '' : ' (split)'}');
  }
}
