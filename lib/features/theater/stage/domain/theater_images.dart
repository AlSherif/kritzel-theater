// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/resources/resources.dart' show SkyKind;
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show DrawingRef, FigureRef;

import '../../effects/effects_model.dart' show SpriteBox, SpriteView;
import '../../lighting/lighting_model.dart'
    show LightWords, StageLightReader, StageLightSource, StageSettingReader;
import '../../scene_look/scene_look_model.dart'
    show StageCloud, StageCloudReader;

export '../../effects/effects_model.dart' show SpriteBox, SpriteView;
export '../../lighting/lighting_model.dart'
    show LayerLight, LightWords, PlateLight, StageLightSource;
export '../../scene_look/scene_look_model.dart'
    show LayerCloud, PlateCloud, StageCloud;

/// A sprite's [view] and the [headingDeg] it is drawn pointing at: whole degrees,
/// counter-clockwise, 0° = pointing right, 90° = up (side: 0 or 180; top: 0..359; front and
/// none: null).
final class SpriteOrientation {
  const SpriteOrientation(this.view, [this.headingDeg]);

  /// A side view looking right: how the stage shows a sprite without other information.
  static const sideRight = SpriteOrientation(SpriteView.side, 0);

  /// A side view looking left.
  static const sideLeft = SpriteOrientation(SpriteView.side, 180);

  final SpriteView view;
  final int? headingDeg;

  @override
  bool operator ==(Object other) =>
      other is SpriteOrientation &&
      other.view == view &&
      other.headingDeg == headingDeg;

  @override
  int get hashCode => Object.hash(view, headingDeg);

  @override
  String toString() => 'SpriteOrientation($view, $headingDeg)';
}

/// A figure's sprite PNG (cut out, transparent background), how it is drawn, where its
/// [mouth] is (plan mouths; null: none found, the figure wobbles a little when it speaks) and
/// what kind of [light] it is (plan lights-and-toolkit; null: none, it doesn't glow by itself)
/// and what [sky] thing it is (plan drawn-clouds: a drawn cloud a script places as a canvas
/// item drifts and darkens with the weather; null: none).
final class FigureImage {
  const FigureImage(this.bytes,
      {this.orientation = SpriteOrientation.sideRight,
      this.mouth,
      this.light,
      this.sky});

  final Uint8List bytes;
  final SpriteOrientation orientation;
  final SpriteBox? mouth;
  final LightWords? light;
  final SkyKind? sky;
}

/// Images for the stage (port; the drawings library provides them, the sample show its own).
///
/// Null means not found: the stage then shows a placeholder, so a show never fails for a missing
/// image.
abstract interface class TheaterImages
    implements StageLightReader, StageCloudReader, StageSettingReader {
  /// The sprite of [figure] with its orientation; the stage turns it by the display rule
  /// (`sprite_turn.dart`), so a script's `Facing` is the look on stage however it is drawn.
  Future<FigureImage?> figure(FigureRef figure);

  /// The whole cropped drawing [drawing] (for image backdrops).
  Future<Uint8List?> drawing(DrawingRef drawing);

  /// The main colours of [drawing] as ARGB, most important first (the stage effects take theirs
  /// from it, ADR-0022); null or empty = unknown (the effects' fallback colours).
  Future<List<int>?> palette(DrawingRef drawing);

  /// The light sources of [drawing] (plan lights-and-toolkit, Decision 3): a stage set screen's
  /// plate lights and light layers, or a whole drawing's lights the AI scan found on its plate;
  /// empty when it has none (or is unknown).
  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing);

  /// The drawn clouds of [drawing] (plan drawn-clouds): a stage set screen's plate clouds and
  /// cloud layers, or the clouds the AI scan found on a whole drawing's plate; empty when it has
  /// none (or is unknown).
  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing);

  /// Where the picture lies in [drawing], as fractions of its width and height (plan
  /// lighting-part, P3): a stage set screen's flat image shows its plate there, on paper, and
  /// the stage opening ends at it; null: the whole image (a whole drawing, a paper screen).
  Future<SpriteBox?> picture(DrawingRef drawing);

  /// The setting words of [drawing] (plan light-sources-and-shapes, "Rooms"): its description's
  /// setting, or its stage set's (a screen's flat image); empty when unknown. The stage plays a
  /// scene indoors when one names a room (`isIndoors`; the room decision is `StageLighting`'s).
  @override
  Future<List<String>> setting(DrawingRef drawing);
}
