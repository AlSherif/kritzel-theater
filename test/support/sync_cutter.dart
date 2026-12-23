// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

/// [OpenCvFigureCutter] on the test's isolate (the same code, without the isolate hop): for the
/// offline evaluations on the test photos.
final class SyncCutter implements FigureCutter {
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
  Future<List<FigureCut?>> cutOut(
          Uint8List drawing, List<Mask> workMasks) async =>
      cutOutSync(drawing, workMasks);

  @override
  Future<Mask> readMask(Uint8List png) => throw UnimplementedError();

  @override
  Future<List<Mask?>> growWithInk(
          ReviewImage image, List<Mask?> masks, List<NormRect> boxes) async =>
      growWithInkSync(image, masks, boxes);

  @override
  Future<List<Mask>> trimToInk(ReviewImage image, List<Mask> masks) async =>
      trimToInkSync(image, masks);

  @override
  Future<List<Mask>> fillHoles(List<Mask> masks) async =>
      [for (final m in masks) fillHolesSync(m)];
}
