// SPDX-License-Identifier: AGPL-3.0-or-later

// Masks a promptable segmentation model wrote beforehand on the host (plan cut-out-quality-spike,
// Decision 6; `scripts/cut_out_sam.py`), read for the same whole-figure check as every other
// path. Local only (`build/eval/cut-out/sam/<variant>/<photo>/<actor>.png`, working size); a
// missing folder measures nothing.

import 'dart:io';

import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';

import '../../support/test_photos.dart';
import 'cut_out_paths.dart';

/// Per variant folder (sorted): the mask the model made for [actor] of [truth], if any, at
/// [width] × [height] (empty when the model gave none).
///
/// Variants whose folder starts with `hints-` are prompted with a hints answer's boxes and
/// points: they are read only with that [prefix]; without one, only the others.
List<(String, Mask?)> samMasks(
    TruthPhoto truth, TruthActor actor, int width, int height,
    {String? prefix}) {
  final root = Directory('$cutOutBuildDir/sam');
  if (!root.existsSync()) return const [];
  final index = truth.actors.indexOf(actor);
  final variants = [
    for (final d in root.listSync().whereType<Directory>())
      d.uri.pathSegments.where((s) => s.isNotEmpty).last
  ]
      .where((v) =>
          prefix == null ? !v.startsWith('hints-') : v.startsWith(prefix))
      .toList()
    ..sort();
  return [
    for (final v in variants)
      (
        v,
        switch (File('${root.path}/$v/${truth.name}/$index.png')) {
          final f when f.existsSync() => () {
              final m = readMaskSync(f.readAsBytesSync());
              return m.width == width && m.height == height ? m : null;
            }(),
          _ => null,
        }
      ),
  ];
}
