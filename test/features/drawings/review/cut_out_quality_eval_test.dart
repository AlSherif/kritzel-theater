// SPDX-License-Identifier: AGPL-3.0-or-later

// The cut-out quality spike (plan cut-out-quality-spike): the whole-figure check
// (`test/support/real_photos.dart`, README "Whole-figure check") on the 18 actors of the six real
// photos, for today's paths (Decision 4) and the measured improvements (Decisions 5, 6). Offline:
// recorded scan answers, recorded hint answers and masks a promptable model wrote beforehand
// (`build/eval/cut-out/sam/`, skipped when missing). The table goes to
// `build/eval/cut-out/check.md` and, by hand, into `docs/evaluations/cut-out-quality.md`.
//
// `KRITZEL_EVAL_DETAILS=1` also writes the working images, the prompts for the model
// (`build/eval/cut-out/prompts.json`), overlays of the region points and of each path's masks.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart'
    show NormRect;
import 'package:kritzel_theater/features/drawings/review/domain/cut_assist.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart'
    show DefaultRole;
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';

import '../../../eval/cut_out/cut_out_paths.dart';
import '../../../eval/cut_out/hints.dart';
import '../../../eval/cut_out/overlays.dart';
import '../../../eval/cut_out/repair.dart';
import '../../../eval/cut_out/sam_masks.dart';
import '../../../support/real_photos.dart';

final _details = Platform.environment['KRITZEL_EVAL_DETAILS'] == '1';

/// Every model, repair and hints answer (`KRITZEL_EVAL_DETAILS=1` or `KRITZEL_CUT_OUT_ALL=1`);
/// otherwise (`flutter test`, CI) today's paths with the default model and the recommended
/// repair, to keep the suite fast.
final _all = _details || Platform.environment['KRITZEL_CUT_OUT_ALL'] == '1';

/// One measured path: a label and per actor (`photo/actor`) the check.
typedef MeasuredPath = ({String label, Map<String, WholeFigure> results});

void main() {
  final truths = loadTruth();
  final defaultMissing =
      truths.any((t) => recordedScan(recordedModels.first.dir, t.name) == null);

  test(
      'whole-figure check on the real photos: today\'s paths and the measured repairs',
      () async {
    final paths = <String, Map<String, WholeFigure>>{};
    // The items (props and scenery): height and clean only, reported.
    final itemPaths = <String, Map<String, WholeFigure>>{};
    // Per path and actor: how much the mask takes beyond the figure (spillOf).
    final spill = <String, Map<String, ({double area, double outside})>>{};
    final trace = <String>[];
    final prompts = <String, Object?>{};

    for (final truth in truths) {
      final run = SheetRun.of(truth);
      final w = run.image.width, h = run.image.height;
      if (_details) {
        File('$cutOutBuildDir/work/${truth.name}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(run.image.bytes);
        regionOverlay(run, '$cutOutBuildDir/regions/${truth.name}.jpg');
        for (final a in truth.actors) {
          // The owls' lower points, enlarged (owner, 2026-12-19: "I can't see the bottom one").
          if (a.name == 'owl') {
            regionZoom(
                run, a, '$cutOutBuildDir/regions/${truth.name}__owl-lower.jpg');
          }
        }
      }
      final others = truth.actors;
      final everyone = [...truth.actors, ...truth.items];
      // This photo's mask per path and actor (for the overlays).
      final shown = <String, Map<TruthActor, Mask?>>{};
      void put(String path, TruthActor a, Mask? mask) {
        if (a is TruthItem) {
          (itemPaths[path] ??= {})['${truth.name}/${a.name}'] =
              checkWholeFigure(a, everyone, mask);
          return;
        }
        (paths[path] ??= {})['${truth.name}/${a.name}'] =
            checkWholeFigure(a, others, mask);
        if (spillOf(a, mask) case final s?) {
          (spill[path] ??= {})['${truth.name}/${a.name}'] = s;
        }
        (shown[path] ??= {})[a] = mask;
      }

      // (i) The local presort alone (offline, no tap).
      final localMasks = [for (final f in run.local) f.mask];
      for (final a in everyone) {
        put('(i) local presort', a,
            pickFor(a, a is TruthItem ? everyone : others, localMasks));
      }
      // (ii) Seed taps: A one per actor, B also one per merged background element.
      for (final (label, background) in [
        ('(ii) taps A', false),
        ('(ii) taps B', true),
      ]) {
        final masks = run.tapped(background: background);
        for (final a in truth.actors) {
          put(label, a, pickFor(a, others, masks));
        }
      }
      // (iii) The cut assist with each model's recorded answers: the figure matched to the
      // actor's finding (what the review names and saves), and (iv) its saved sprite.
      for (final (m, model) in recordedModels.indexed) {
        if (m != 0 && !_all) continue;
        final analysis = recordedScan(model.dir, truth.name);
        if (analysis == null) continue;
        final assisted = await run.assisted(analysis);
        final findings = analysis.figures;
        for (final a in everyone) {
          final j = findingFor(a, findings);
          final figure = j == null
              ? null
              : assisted.where((f) => f.ai?.finding == j).firstOrNull;
          put('(iii) assist, ${model.label}', a, figure?.mask);
          // (a) Repairs on each model's figure (Decision 5).
          for (final (label, repair)
              in repairs(run, findings, j, assisted, all: _all)) {
            put('(a) $label${m == 0 ? '' : ', ${model.label}'}', a,
                figure == null ? null : repair(figure));
          }
          if (m == 0 && a is TruthItem && a.name == 'house' && _details) {
            // The owner's "tiny house, half cut" (F5): items have no region points, so look.
            final repair =
                repairs(run, findings, j, assisted, all: false).firstOrNull?.$2;
            cutOutStrip(
                run,
                [
                  ('today', figure?.mask),
                  (
                    'repaired',
                    figure == null || repair == null ? null : repair(figure)
                  ),
                ],
                '$cutOutBuildDir/cut-outs/${truth.name}__house.jpg');
          }
          if (m != 0 || a is TruthItem) continue;
          // The default model's sprite, at the drawing's full size (checked there, not shown).
          final sprite = figure == null ? null : run.sprite(figure.mask);
          final spriteCheck = checkWholeFigure(a, others, sprite);
          (paths['(iv) sprite, ${model.label}'] ??=
              {})['${truth.name}/${a.name}'] = spriteCheck;
          // The recommended repair's sprite (what the stage would show after the fix).
          final repair =
              repairs(run, findings, j, assisted, all: false).firstOrNull?.$2;
          final repaired =
              figure == null || repair == null ? null : repair(figure);
          (paths['(iv) sprite, recommended repair, ${model.label}'] ??=
                  {})['${truth.name}/${a.name}'] =
              checkWholeFigure(
                  a, others, repaired == null ? null : run.sprite(repaired));
          if (_details) {
            final sam = samMasks(truth, a, w, h)
                .where((v) => v.$1 == 'effsam-s-box')
                .firstOrNull
                ?.$2;
            cutOutStrip(
                run,
                [
                  ('today', figure?.mask),
                  ('repaired', repaired),
                  if (sam != null) ('EfficientSAM-S', sam),
                ],
                '$cutOutBuildDir/cut-outs/${truth.name}__${truth.actors.indexOf(a)}.jpg');
          }
          final box = j == null ? null : findings[j].box;
          final boxCheck = box == null
              ? null
              : checkWholeFigure(a, others, boxMask(box, w, h, grown: true));
          trace.add('| ${truth.name} | ${a.name} | '
              '${j == null ? 'not found' : '$j ${findings[j].name}'} | '
              '${boxCheck == null ? '–' : _coverage(boxCheck)} | '
              '${figure == null ? '–' : provenance(figure, run.local)} | '
              '${checkWholeFigure(a, others, figure?.mask).reason} | '
              '${spriteCheck.reason} | ${_lostTo(a, figure, assisted, findings, run)} |');
          prompts['${truth.name}/${truth.actors.indexOf(a)}'] = {
            'photo': truth.name,
            'actor': a.name,
            'seed': [a.seed.x, a.seed.y],
            'size': [w, h],
            'answers': <String, Object?>{
              'default': {
                'box': box?.toList(),
                'others': [
                  for (final (k, f) in findings.indexed)
                    if (k != j && f.box != null) f.box!.toList(),
                ],
              },
            },
          };
          // (b) Masks a promptable model wrote beforehand (Decision 6).
          for (final (label, mask)
              in _all ? samMasks(truth, a, w, h) : const <(String, Mask?)>[]) {
            put('(b) $label', a, mask);
            if (label.endsWith('-seed')) continue;
            for (final (repair, fix)
                in modelRepairs(run, findings, j, assisted)) {
              put('(b) $label, $repair', a, mask == null ? null : fix(mask));
            }
          }
        }
      }
      // (a) with the new scan hints (the paid variant): the cut assist with the variant's own
      // answer (its boxes), then the repairs with its head and lowest points.
      for (final model
          in _all ? hintModels : const <({String dir, String label})>[]) {
        final recorded = recordedHints(model.dir, truth.name);
        if (recorded == null) continue;
        final assisted = await run.assisted(recorded.scan);
        final findings = recorded.scan.figures;
        final hinted = {
          for (final MapEntry(:key, :value) in recorded.hints.entries)
            key: value
        };
        for (final a in everyone) {
          final j = findingFor(a, findings);
          final figure = j == null
              ? null
              : assisted.where((f) => f.ai?.finding == j).firstOrNull;
          if (prompts['${truth.name}/${truth.actors.indexOf(a)}']
              case {'answers': final Map<String, Object?> answers}
              when a is! TruthItem) {
            answers['hints-${model.dir}'] = {
              'box': j == null ? null : findings[j].box?.toList(),
              'head': [hinted[j]?.head.x, hinted[j]?.head.y],
              'lowest': [hinted[j]?.lowest.x, hinted[j]?.lowest.y],
              'others': [
                for (final (k, f) in findings.indexed)
                  if (k != j && f.box != null) f.box!.toList(),
              ],
            };
          }
          put('(iii) assist, hints answer, ${model.label}', a, figure?.mask);
          for (final (label, repair) in repairs(run, findings, j, assisted,
              hints: hinted, all: _all)) {
            put('(a) $label, hints answer, ${model.label}', a,
                figure == null ? null : repair(figure));
          }
          if (a is TruthItem) continue;
          for (final (label, mask)
              in samMasks(truth, a, w, h, prefix: 'hints-${model.dir}')) {
            put('(b) $label', a, mask);
            for (final (repair, fix)
                in modelRepairs(run, findings, j, assisted)) {
              put('(b) $label, $repair', a, mask == null ? null : fix(mask));
            }
          }
        }
      }
      if (_details) {
        for (final MapEntry(key: path, value: masks) in shown.entries) {
          final slug = path
              .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')
              .replaceAll(RegExp(r'^-|-$'), '');
          actorsOverlay(
              run, masks, '$cutOutBuildDir/paths/$slug/${truth.name}.jpg');
        }
      }
    }
    if (_details) {
      File('$cutOutBuildDir/prompts.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(prompts));
    }

    // A repair has nothing to repair where no finding matched: no figure.
    for (final (results, keys) in [
      (
        paths,
        [
          for (final t in truths)
            for (final a in t.actors) '${t.name}/${a.name}'
        ]
      ),
      (
        itemPaths,
        [
          for (final t in truths)
            for (final i in t.items) '${t.name}/${i.name}'
        ]
      ),
    ]) {
      for (final MapEntry(key: path, value: byKey) in results.entries) {
        if (!path.startsWith('(a)')) continue;
        for (final k in keys) {
          byKey.putIfAbsent(k, WholeFigure.missing);
        }
      }
    }
    final ordered = [
      for (final MapEntry(:key, :value) in paths.entries)
        (label: key, results: value),
    ];
    final report = [
      '## Summary',
      '',
      summaryTable(ordered, itemPaths, spill),
      '',
      '## Per actor',
      '',
      perActorTable(truths, ordered),
      '',
      '## Items (height and clean only)',
      '',
      itemTable(itemPaths),
      '',
      '## Default model: where the pixels go',
      '',
      '| Photo | Actor | Finding | AI box (grown) | Figure made by | Assist figure | Sprite | Lost region points are in |',
      '| --- | --- | --- | --- | --- | --- | --- | --- |',
      ...trace,
    ].join('\n');
    File('$cutOutBuildDir/check.md')
      ..createSync(recursive: true)
      ..writeAsStringSync('$report\n');
    // ignore: avoid_print
    print(report);

    final actors = truths.fold(0, (n, t) => n + t.actors.length);
    for (final p in ordered) {
      expect(p.results, hasLength(actors), reason: p.label);
    }
  },
      skip: defaultMissing
          ? 'the default model\'s recorded answers are missing ($recordedDir)'
          : false,
      timeout: const Timeout(Duration(minutes: 5)));
}

/// Counts per path: pass, and each part of the check.
String summaryTable(
    List<MeasuredPath> paths,
    Map<String, Map<String, WholeFigure>> items,
    Map<String, Map<String, ({double area, double outside})>> spill) {
  String median(Iterable<double> values) {
    final v = values.toList()..sort();
    return v.isEmpty ? '–' : '${(100 * v[v.length ~/ 2]).round()} %';
  }

  final rows = [
    '| Path | Pass | Head | Middle | Lower | Height | Clean | Box IoU ≥ 0.6 | '
        'Area / box (median) | Outside the box (median) | '
        'Items: height and clean | Items: height | Items: clean |',
    '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |',
  ];
  for (final p in paths) {
    final r = p.results.values;
    int n(bool Function(WholeFigure) f) => r.where(f).length;
    final all = r.length;
    rows.add('| ${p.label} | **${n((c) => c.pass)}/$all** | '
        '${n((c) => c.found && c.head != false)}/$all | '
        '${n((c) => c.found && c.middle != false)}/$all | '
        '${n((c) => c.found && c.lower != false)}/$all | '
        '${n((c) => c.found && c.height)}/$all | '
        '${n((c) => c.found && c.clean)}/$all | '
        '${n((c) => c.iou >= acceptableIou)}/$all | '
        '${median(spill[p.label]?.values.map((s) => s.area) ?? const [])} | '
        '${median(spill[p.label]?.values.map((s) => s.outside) ?? const [])} | '
        '${switch (items[p.label]) {
      null => '– | – | –',
      final i => () {
          final v = i.values;
          int k(bool Function(WholeFigure) f) => v.where(f).length;
          return '${k((c) => c.pass)}/${v.length} | '
              '${k((c) => c.found && c.height)}/${v.length} | '
              '${k((c) => c.found && c.clean)}/${v.length}';
        }(),
    }} |');
  }
  return rows.join('\n');
}

/// Per actor and path: ✓ or what fails.
String perActorTable(List<TruthPhoto> truths, List<MeasuredPath> paths) {
  final rows = [
    '| Actor | ${paths.map((p) => p.label).join(' | ')} |',
    '| --- |${' --- |' * paths.length}',
  ];
  for (final t in truths) {
    for (final a in t.actors) {
      final key = '${t.name}/${a.name}';
      rows.add('| $key | ${[
        for (final p in paths)
          switch (p.results[key]) {
            null => '–',
            final c when c.pass => '✓',
            final c => c.reason,
          }
      ].join(' | ')} |');
    }
  }
  return rows.join('\n');
}

/// Per item and path (the paths with items), pass or the reason.
String itemTable(Map<String, Map<String, WholeFigure>> items) {
  // The default model's paths only (the others are in the summary).
  final paths = items.keys
      .where((p) => !['free', 'Haiku', 'hints'].any(p.contains))
      .toList();
  final keys = {for (final p in items.values) ...p.keys}.toList()..sort();
  return [
    '| Item | ${paths.join(' | ')} |',
    '| --- |${' --- |' * paths.length}',
    for (final k in keys)
      '| $k | ${[
        for (final p in paths)
          switch (items[p]![k]) {
            null => '–',
            final c when c.height && c.clean => '✓',
            final c => c.reason,
          }
      ].join(' | ')} |',
  ].join('\n');
}

/// A [w] × [h] mask set inside [box] (0..1; [grown] by the cut assist's growth).
Mask boxMask(NormRect box, int w, int h, {bool grown = false}) {
  final b = (grown ? grownBox(box) : box).toPixels(w, h);
  final mask = Mask.empty(w, h);
  for (var y = b.y; y < b.y + b.height; y++) {
    mask.pixels.fillRange(y * w + b.x, y * w + b.x + b.width, 255);
  }
  return mask;
}

/// What a box misses of the figure (regions and height; other figures inside don't count).
String _coverage(WholeFigure c) {
  final r = [
    if (c.head == false) 'head',
    if (c.middle == false) 'middle',
    if (c.lower == false) 'lower',
    if (!c.top) 'top',
    if (!c.bottom) 'bottom',
  ];
  return r.isEmpty ? 'holds all' : 'misses ${r.join(', ')}';
}

/// Where the region points [figure] misses went: the figure of the cut assist holding each
/// (another finding's, a leftover without a finding, or none).
String _lostTo(TruthActor a, ReviewFigure? figure, List<ReviewFigure> assisted,
    List<FigureFinding> findings, SheetRun run) {
  final r = a.regions;
  if (r == null || figure == null) return '–';
  final lost = [
    for (final (name, p) in [
      ('head', r.head),
      ('middle', r.middle),
      ('lower', r.lower)
    ])
      if (!holdsNear(figure.mask, p, radius: WholeFigureRules.regionRadius))
        (name, p),
  ];
  if (lost.isEmpty) return '–';
  return [
    for (final (name, p) in lost)
      '$name: ${[
        for (final f in assisted)
          if (!identical(f, figure) && holdsNear(f.mask, p))
            switch (f.ai) {
              final ai? => 'finding ${ai.finding} ${findings[ai.finding].name}',
              null => 'leftover ${provenance(f, run.local)}'
                  '${f.defaultRole == DefaultRole.fixed ? ' (background)' : ''}',
            }
      ].join(', ').ifEmpty('no figure')}'
  ].join('; ');
}

extension on String {
  String ifEmpty(String other) => this.isEmpty ? other : this;
}
