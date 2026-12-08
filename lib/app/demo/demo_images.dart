// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

/// Images for the sample show: none, so the stage shows its placeholders.
class DemoImages implements TheaterImages {
  const DemoImages();

  @override
  Future<Uint8List?> figure(FigureRef figure) async => null;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => null;
}
