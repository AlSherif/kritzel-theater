// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags, SkyTags, TagSet;
import 'package:kritzel_theater/features/stories/stories.dart';

import '../../stage/stage.dart';

/// [TheaterImages] from the family's library: a `FigureRef` names the drawings module's
/// `FigureId` with the same string, and a sprite comes with its figure's orientation
/// ([spriteOrientation]) and its mouth, when the parts request found one (plan mouths). A `DrawingRef` is first looked up as a stage set's flat image (stored,
/// through `stories`' [StageSetCatalog], or one of the in-memory [previews]), then as a drawings
/// `DrawingId`. Missing ones read as
/// null.
///
/// A drawing's main colours ([palette], for the stage effects) are those given in [palettes]
/// (a resolved screen's flat image: its plate's drawing's colours), else the colours the
/// drawings library measured for the drawing; none for a paper screen or an unmeasured drawing.
///
/// Light sources (plan lights-and-toolkit, Decision 3): a figure's light and glow words come
/// from its description's tags; a drawing's [lights] are those given in [lights] (an in-memory
/// preview's), else a stored stage set screen image's ([StageSetCatalog.flatLights]: its plate
/// lights and light layers), else the light sources the AI scan found on a whole drawing's plate
/// ([FigureCatalog.lights]).
///
/// Drawn clouds (plan drawn-clouds), the same way: a figure's sky kind from its kind words
/// (`resources`' [SkyTags]); a drawing's [clouds] as given in [clouds] (an in-memory preview's),
/// else a stored stage set screen image's ([StageSetCatalog.flatClouds]: its plate clouds and
/// cloud layers), else the clouds the AI scan found on a whole drawing's automatic plate
/// ([FigureCatalog.clouds]).
///
/// Where the picture lies in a drawing (plan lighting-part, P3: the stage opening): as given in
/// [pictures] (an in-memory preview's), else a stored stage set flat image's plate
/// ([StageSetCatalog.flatPicture]); null for another preview, a paper screen and a whole
/// drawing (the whole image), and for a box that isn't usable.
///
/// A drawing's setting words (plan light-sources-and-shapes, "Rooms"): as given in [settings],
/// else a whole drawing's own description's setting, else (a stage set's flat image or preview)
/// [setting] (the story's or the played stage set's setting, which the caller knows).
final class StageTheaterImages implements TheaterImages {
  const StageTheaterImages(this._library, this._stageSets,
      {Map<String, Uint8List> previews = const {},
      Map<DrawingRef, List<int>> palettes = const {},
      Map<DrawingRef, List<ScreenLight>> lights = const {},
      Map<DrawingRef, List<ScreenCloud>> clouds = const {},
      Map<DrawingRef, PictureArea> pictures = const {},
      Map<DrawingRef, List<String>> settings = const {},
      List<String> setting = const []})
      : _previews = previews,
        _settings = settings,
        _setting = setting,
        _palettes = palettes,
        _lights = lights,
        _clouds = clouds,
        _pictures = pictures;

  final FigureCatalog _library;
  final StageSetCatalog _stageSets;
  final Map<String, Uint8List> _previews;
  final Map<DrawingRef, List<int>> _palettes;
  final Map<DrawingRef, List<ScreenLight>> _lights;
  final Map<DrawingRef, List<ScreenCloud>> _clouds;
  final Map<DrawingRef, PictureArea> _pictures;
  final Map<DrawingRef, List<String>> _settings;
  final List<String> _setting;

  @override
  Future<FigureImage?> figure(FigureRef figure) async {
    final id = FigureId(figure.id);
    final bytes = await _library.spriteBytes(id);
    if (bytes == null) return null;
    final found = await _library.figure(id);
    final description = (await _library.figureMetadata(id))?.description;
    final mouth = description?.mouth;
    return FigureImage(bytes,
        orientation: found == null
            ? SpriteOrientation.sideRight
            : spriteOrientation(found.orientation),
        mouth: mouth == null
            ? null
            : SpriteBox(mouth.x0, mouth.y0, mouth.x1, mouth.y1),
        light: lightWordsOf(description?.tags),
        sky: SkyTags.of(description?.tags));
  }

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async =>
      await _stageSets.flatBytes(drawing) ??
      _previews[drawing.id] ??
      await _library.drawingBytes(DrawingId(drawing.id));

  @override
  Future<List<int>?> palette(DrawingRef drawing) async =>
      _palettes[drawing] ??
      await drawingColours(_library, DrawingId(drawing.id));

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async {
    final screen = _lights[drawing] ??
        (_previews.containsKey(drawing.id)
            ? const <ScreenLight>[]
            : await _stageSets.flatLights(drawing));
    if (screen.isNotEmpty || _lights.containsKey(drawing)) {
      return [for (final light in screen) stageLightOf(light)];
    }
    return [
      for (final light in await _library.lights(DrawingId(drawing.id)))
        PlateLight(
            SpriteBox(light.box.x0, light.box.y0, light.box.x1, light.box.y1),
            light.light),
    ];
  }

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async {
    final screen = _clouds[drawing] ??
        (_previews.containsKey(drawing.id)
            ? const <ScreenCloud>[]
            : await _stageSets.flatClouds(drawing));
    if (screen.isNotEmpty || _clouds.containsKey(drawing)) {
      return [for (final cloud in screen) stageCloudOf(cloud)];
    }
    if (_previews.containsKey(drawing.id)) return const [];
    return [
      for (final cloud in await _library.clouds(DrawingId(drawing.id)))
        PlateCloud(
            SpriteBox(cloud.box.x0, cloud.box.y0, cloud.box.x1, cloud.box.y1)),
    ];
  }

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async {
    final area = _pictures[drawing] ??
        (_previews.containsKey(drawing.id)
            ? null
            : await _stageSets.flatPicture(drawing));
    if (area == null) return null;
    final box = SpriteBox(area.left, area.top, area.right, area.bottom);
    return box.usable ? box : null;
  }

  @override
  Future<List<String>> setting(DrawingRef drawing) async {
    if (_settings[drawing] case final given?) return given;
    final metadata = _previews.containsKey(drawing.id)
        ? null
        : await _library.drawingMetadata(DrawingId(drawing.id));
    // A whole drawing has its own setting (or none); only a stage set's flat image or preview
    // takes the stage set's (code review: a forest drawing in a bedroom's story stays outdoors).
    if (metadata == null) return _setting;
    final described = metadata.description?.setting;
    return [if (described != null && described.trim().isNotEmpty) described];
  }
}

/// A stage set screen's light source as the stage's.
StageLightSource stageLightOf(ScreenLight light) => switch (light) {
      PlacedScreenLight(:final figure, :final x, :final y, :final scale) =>
        LayerLight(figure, light.light,
            x: x, y: y, scale: scale, facing: light.facing),
      PlateScreenLight(:final left, :final top, :final right, :final bottom) =>
        PlateLight(SpriteBox(left, top, right, bottom), light.light),
    };

/// A stage set screen's drawn cloud as the stage's (plan drawn-clouds).
StageCloud stageCloudOf(ScreenCloud cloud) => switch (cloud) {
      PlacedScreenCloud(:final figure, :final x, :final y, :final scale) =>
        LayerCloud(figure, x: x, y: y, scale: scale, facing: cloud.facing),
      PlateScreenCloud(:final left, :final top, :final right, :final bottom) =>
        PlateCloud(SpriteBox(left, top, right, bottom)),
    };

/// A figure's light words from its description's [tags] (plan glow-tags; `resources`' one
/// reading, [LightTags.of]): its first light word and its glow words; null without a light word.
LightWords? lightWordsOf(TagSet? tags) => LightTags.of(tags);

/// The stage's images from the family's library ([StageTheaterImages] on `drawings`' figure
/// catalog and `stories`' stage set catalog): what the story editor's [SceneStartView] shows
/// (plan manual-adjustment).
final theaterImagesProvider = Provider<TheaterImages>((ref) =>
    StageTheaterImages(
        ref.watch(figureCatalogProvider), ref.watch(stageSetCatalogProvider)));

/// The main colours (ARGB, most important first) the drawings library measured for [drawing];
/// null when it has none.
Future<List<int>?> drawingColours(
    FigureCatalog library, DrawingId drawing) async {
  final measured = (await library.drawingMetadata(drawing))?.measured;
  return measured == null ? null : [for (final c in measured.colours) c.argb];
}

/// A figure's orientation as the theater's sprite orientation (ADR-0012).
SpriteOrientation spriteOrientation(FigureOrientation orientation) =>
    SpriteOrientation(
      switch (orientation.view) {
        FigureView.side => SpriteView.side,
        FigureView.top => SpriteView.top,
        FigureView.front => SpriteView.front,
        FigureView.none => SpriteView.none,
      },
      orientation.headingDeg,
    );

/// A wanted look on stage as the script's facing.
Facing scriptFacing(StageFacing facing) =>
    facing == StageFacing.left ? Facing.left : Facing.right;
