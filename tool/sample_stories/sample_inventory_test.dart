// SPDX-License-Identifier: AGPL-3.0-or-later

// The figure scale inventory of the lights round (its report, section 6; `scale_inventory.py`)
// re-run on the sample pack as built (plan figure-balancing, pack 3): every figure height as a
// share of the stage height, from the stories' placements, enter steps and scale steps and the
// stage sets' placed figures. A developer check, run from the repository root, offline:
//
//   flutter test tool/sample_stories/sample_inventory_test.dart

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show StageFrame;
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart'
    show FigureHeightLimits;

const _base = StageFrame.figureHeightShare;

Map<String, Object?> _read(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;

double _quantile(List<double> sorted, double p) =>
    sorted[math.min(sorted.length - 1, (p * sorted.length).floor())];

void main() {
  const root = 'assets/samples';
  final manifest = _read('$root/manifest.json');

  test('the sample pack\'s figure heights keep the balancing limits', () {
    final placements = <({String where, double height})>[];
    final steps = <({String where, double written, double played})>[];
    final ratios = <double>[];
    for (final id in (manifest['stories']! as List).cast<String>()) {
      final story = _read('$root/stories/$id.story.json')['story']! as Map;
      final script = (story['content']! as Map)['script']! as Map;
      for (final (i, scene)
          in (script['scenes']! as List).cast<Map<String, Object?>>().indexed) {
        final sizes = <String, double>{};
        final heights = <double>[];
        for (final p
            in (scene['onStage']! as List).cast<Map<String, Object?>>()) {
          final scale = (p['scale']! as num).toDouble();
          sizes[p['role']! as String] = scale;
          heights.add(scale * _base);
          placements.add((where: '$id/$i/${p['role']}', height: scale * _base));
        }
        void walk(List<Object?> timeline) {
          for (final step in timeline.cast<Map<String, Object?>>()) {
            switch (step['type']) {
              case 'together':
                walk(step['steps']! as List);
              case 'enter':
                final scale = (step['scale']! as num).toDouble();
                sizes[step['role']! as String] = scale;
                heights.add(scale * _base);
                placements.add((
                  where: '$id/$i/${step['role']} enters',
                  height: scale * _base
                ));
              case 'scale':
                // The size to take, relative to the base size (as the stage plays it).
                final role = step['role']! as String;
                final written = (step['factor']! as num).toDouble();
                sizes[role] = written;
                steps.add((
                  where: '$id/$i/$role',
                  written: written * _base,
                  played:
                      FigureHeightLimits.sizeFactor(written, baseShare: _base) *
                          _base,
                ));
            }
          }
        }

        walk(scene['timeline']! as List);
        if (heights.isNotEmpty) {
          ratios.add(heights.reduce(math.max) / heights.reduce(math.min));
        }
      }
    }
    final screens = <({String where, String role, double height})>[];
    for (final id in (manifest['stageSets']! as List).cast<String>()) {
      final set = _read('$root/stories/$id.stage_set.json');
      for (final screen
          in (set['screens']! as List).cast<Map<String, Object?>>()) {
        for (final f
            in (screen['figures']! as List).cast<Map<String, Object?>>()) {
          screens.add((
            where: '${screen['id']}/${f['figure']}',
            role: f['role']! as String,
            height: (f['scale']! as num).toDouble() * _base,
          ));
        }
      }
    }

    final all = [
      for (final p in placements) p.height,
      for (final s in steps) s.played,
      for (final s in screens) s.height,
    ]..sort();
    final sortedRatios = [...ratios]..sort();
    String f(double v) => v.toStringAsFixed(2);
    stdout
      ..writeln('Placements: ${placements.length} in the stories, '
          '${steps.length} scale steps, ${screens.length} in the stage sets')
      ..writeln('Height as a share of the stage: min ${f(all.first)}, '
          'p10 ${f(_quantile(all, 0.1))}, median ${f(_quantile(all, 0.5))}, '
          'p90 ${f(_quantile(all, 0.9))}, max ${f(all.last)}')
      ..writeln('Under 0.10: ${all.where((h) => h < 0.10).length}; '
          'over 1.0: ${all.where((h) => h > 1.0).length}')
      ..writeln('Tallest ÷ smallest role per scene: '
          'median ${f(_quantile(sortedRatios, 0.5))}, '
          'p90 ${f(_quantile(sortedRatios, 0.9))}, max ${f(sortedRatios.last)}');
    for (final s in steps) {
      stdout.writeln('Scale step ${s.where}: written ${f(s.written)}, '
          'played ${f(s.played)}');
    }
    for (final s in screens.where((s) => s.height < 0.06)) {
      stdout.writeln('Stage set ${s.role} ${s.where}: ${f(s.height)} '
          '(drawn so small; a prop is never shrunk under 0.06 and never enlarged)');
    }

    // The stories: every placement between 0.06 and 1.0, every scale step as the stage plays it
    // within its limits.
    for (final p in placements) {
      expect(p.height, inInclusiveRange(0.06, 1.0), reason: p.where);
    }
    for (final s in steps) {
      expect(s.played, inInclusiveRange(0.10 - 1e-9, 1.0 + 1e-9),
          reason: s.where);
    }
    // The stage sets: actors between 0.12 and 0.46 (no `huge` actor in the pack), props and
    // scenery never taller than 0.46 and never over 1.0.
    for (final s in screens) {
      if (s.role == 'actor') {
        expect(s.height, inInclusiveRange(0.12 - 1e-9, 0.46 + 1e-9),
            reason: s.where);
      } else {
        expect(s.height, lessThanOrEqualTo(0.46 + 1e-9), reason: s.where);
      }
    }
  });
}
