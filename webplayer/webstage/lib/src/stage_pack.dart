// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:kritzel_theater/features/resources/resources.dart' show SkyKind;
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show DrawingRef, Facing, FigureRef;
import 'package:kritzel_theater/features/theater/theater_stage.dart';

// The web stage's bundle (plan web-stage-spike, Decisions 8 and 9): what the stage of a story
// asks its pictures port ([TheaterImages]) for, answered on the host by the app's own
// `TheaterImages` and written down, so the browser answers the same without a library. One
// pack per drawing (and scan language): its figures and the pictures its screens show, with
// their colours, lights, clouds, picture areas and setting words. Pure Dart: the builder
// (`test/eval/web_stage/`) writes packs with it, the player reads them.

/// The pack format's name and version.
const stagePackFormat = 'kritzel-theater.web-stage-pack';
const stagePackVersion = 1;

/// The story index's format's name and version.
const stageIndexFormat = 'kritzel-theater.web-stage-index';
const stageIndexVersion = 1;

/// A pack's file is not one this player reads.
final class StagePackException implements Exception {
  const StagePackException(this.message);

  final String message;

  @override
  String toString() => 'StagePackException: $message';
}

/// Everything a stage asks about one drawing it stands on ([TheaterImages.drawing] and the
/// five questions beside it).
final class PackedDrawing {
  const PackedDrawing(
      {required this.image,
      this.palette,
      this.lights = const [],
      this.clouds = const [],
      this.picture,
      this.setting = const []});

  final Uint8List image;
  final List<int>? palette;
  final List<StageLightSource> lights;
  final List<StageCloud> clouds;
  final SpriteBox? picture;
  final List<String> setting;

  /// The answers [images] gives for [drawing]; null when it has no picture for it.
  static Future<PackedDrawing?> ask(
      TheaterImages images, DrawingRef drawing) async {
    final image = await images.drawing(drawing);
    if (image == null) return null;
    return PackedDrawing(
      image: image,
      palette: await images.palette(drawing),
      lights: await images.lights(drawing),
      clouds: await images.clouds(drawing),
      picture: await images.picture(drawing),
      setting: await images.setting(drawing),
    );
  }
}

/// One pack: figures by key, their story references ([aliases]: a story's figure reference →
/// a key), and drawings by reference.
final class StagePack {
  StagePack(
      {required this.name,
      Map<String, FigureImage> figures = const {},
      Map<String, String> aliases = const {},
      Map<String, PackedDrawing> drawings = const {}})
      : figures = Map.unmodifiable(figures),
        aliases = Map.unmodifiable(aliases),
        drawings = Map.unmodifiable(drawings);

  final String name;
  final Map<String, FigureImage> figures;
  final Map<String, String> aliases;
  final Map<String, PackedDrawing> drawings;

  /// The figure a story's [ref] names (directly or through an alias); null if none.
  FigureImage? figure(String ref) => figures[aliases[ref] ?? ref];

  factory StagePack.fromJson(Map<String, Object?> json) {
    if (json['format'] != stagePackFormat) {
      throw const StagePackException('not a web stage pack');
    }
    if (json['version'] != stagePackVersion) {
      throw StagePackException('pack version ${json['version']}, this player '
          'reads $stagePackVersion');
    }
    return StagePack(
      name: json['name']! as String,
      aliases: {
        for (final MapEntry(:key, :value)
            in ((json['aliases'] as Map?) ?? const {}).entries)
          '$key': '$value',
      },
      figures: {
        for (final MapEntry(:key, :value)
            in ((json['figures'] as Map?) ?? const {}).entries)
          '$key': _figureFromJson(value as Map),
      },
      drawings: {
        for (final MapEntry(:key, :value)
            in ((json['drawings'] as Map?) ?? const {}).entries)
          '$key': _drawingFromJson(value as Map),
      },
    );
  }

  Map<String, Object?> toJson() => {
        'format': stagePackFormat,
        'version': stagePackVersion,
        'name': name,
        'aliases': {
          for (final key in aliases.keys.toList()..sort()) key: aliases[key],
        },
        'figures': {
          for (final key in figures.keys.toList()..sort())
            key: _figureToJson(figures[key]!),
        },
        'drawings': {
          for (final key in drawings.keys.toList()..sort())
            key: _drawingToJson(drawings[key]!),
        },
      };
}

/// The pictures port over loaded [packs]: what the host's `TheaterImages` answered, read back.
/// A reference no pack knows reads as null or empty, as the app's does for a missing picture
/// (the stage shows a placeholder or paper).
base class PackImages implements TheaterImages {
  PackImages(this.packs);

  final List<StagePack> packs;

  PackedDrawing? _drawing(DrawingRef drawing) {
    for (final pack in packs) {
      if (pack.drawings[drawing.id] case final found?) return found;
    }
    return null;
  }

  @override
  Future<FigureImage?> figure(FigureRef figure) async {
    for (final pack in packs) {
      if (pack.figure(figure.id) case final found?) return found;
    }
    return null;
  }

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async =>
      _drawing(drawing)?.image;

  @override
  Future<List<int>?> palette(DrawingRef drawing) async =>
      _drawing(drawing)?.palette;

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async =>
      _drawing(drawing)?.lights ?? const [];

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async =>
      _drawing(drawing)?.clouds ?? const [];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async =>
      _drawing(drawing)?.picture;

  @override
  Future<List<String>> setting(DrawingRef drawing) async =>
      _drawing(drawing)?.setting ?? const [];
}

Map<String, Object?> _figureToJson(FigureImage figure) => {
      'png': base64.encode(figure.bytes),
      'view': figure.orientation.view.name,
      'heading': figure.orientation.headingDeg,
      if (figure.mouth case final mouth?) 'mouth': _boxToJson(mouth),
      if (figure.light case final light?) 'light': _lightWordsToJson(light),
      if (figure.sky case final sky?) 'sky': sky.name,
    };

FigureImage _figureFromJson(Map json) => FigureImage(
      base64.decode(json['png']! as String),
      orientation: SpriteOrientation(
          SpriteView.values.byName(json['view']! as String),
          (json['heading'] as num?)?.toInt()),
      mouth: json['mouth'] == null ? null : _boxFromJson(json['mouth']!),
      light: json['light'] == null
          ? null
          : _lightWordsFromJson(json['light']! as Map),
      sky: switch (json['sky']) {
        final String name => SkyKind.values.asNameMap()[name],
        _ => null,
      },
    );

Map<String, Object?> _drawingToJson(PackedDrawing drawing) => {
      'image': base64.encode(drawing.image),
      if (drawing.palette case final palette?) 'palette': palette,
      'lights': [for (final light in drawing.lights) _lightToJson(light)],
      'clouds': [for (final cloud in drawing.clouds) _cloudToJson(cloud)],
      if (drawing.picture case final picture?) 'picture': _boxToJson(picture),
      'setting': drawing.setting,
    };

PackedDrawing _drawingFromJson(Map json) => PackedDrawing(
      image: base64.decode(json['image']! as String),
      palette: switch (json['palette']) {
        final List colours => [for (final c in colours) (c as num).toInt()],
        _ => null,
      },
      lights: [
        for (final light in (json['lights'] as List?) ?? const [])
          _lightFromJson(light as Map),
      ],
      clouds: [
        for (final cloud in (json['clouds'] as List?) ?? const [])
          _cloudFromJson(cloud as Map),
      ],
      picture: json['picture'] == null ? null : _boxFromJson(json['picture']!),
      setting: [for (final s in (json['setting'] as List?) ?? const []) '$s'],
    );

List<double> _boxToJson(SpriteBox box) =>
    [box.left, box.top, box.right, box.bottom];

SpriteBox _boxFromJson(Object json) {
  final [left, top, right, bottom] = [
    for (final v in json as List) (v as num).toDouble(),
  ];
  return SpriteBox(left, top, right, bottom);
}

Map<String, Object?> _lightWordsToJson(LightWords light) =>
    {'kind': light.kind, 'glow': light.glow};

LightWords _lightWordsFromJson(Map json) => LightWords(json['kind']! as String,
    glow: [for (final w in (json['glow'] as List?) ?? const []) '$w']);

Map<String, Object?> _lightToJson(StageLightSource light) => switch (light) {
      PlateLight(:final box) => {
          'type': 'plate',
          'box': _boxToJson(box),
          'light': _lightWordsToJson(light.light),
        },
      LayerLight(
        :final figure,
        :final x,
        :final y,
        :final scale,
        :final facing
      ) =>
        {
          'type': 'layer',
          'figure': figure.id,
          'light': _lightWordsToJson(light.light),
          'x': x,
          'y': y,
          'scale': scale,
          'facing': facing.name,
        },
    };

StageLightSource _lightFromJson(Map json) => switch (json['type']) {
      'plate' => PlateLight(_boxFromJson(json['box']!),
          _lightWordsFromJson(json['light']! as Map)),
      'layer' => LayerLight(FigureRef(json['figure']! as String),
          _lightWordsFromJson(json['light']! as Map),
          x: (json['x']! as num).toDouble(),
          y: (json['y']! as num).toDouble(),
          scale: (json['scale'] as num?)?.toDouble() ?? 1,
          facing: Facing.values.byName(json['facing'] as String? ?? 'right')),
      final other => throw StagePackException('unknown light type $other'),
    };

Map<String, Object?> _cloudToJson(StageCloud cloud) => switch (cloud) {
      PlateCloud(:final box) => {'type': 'plate', 'box': _boxToJson(box)},
      LayerCloud(
        :final figure,
        :final x,
        :final y,
        :final scale,
        :final facing
      ) =>
        {
          'type': 'layer',
          'figure': figure.id,
          'x': x,
          'y': y,
          'scale': scale,
          'facing': facing.name,
        },
    };

StageCloud _cloudFromJson(Map json) => switch (json['type']) {
      'plate' => PlateCloud(_boxFromJson(json['box']!)),
      'layer' => LayerCloud(FigureRef(json['figure']! as String),
          x: (json['x']! as num).toDouble(),
          y: (json['y']! as num).toDouble(),
          scale: (json['scale'] as num?)?.toDouble() ?? 1,
          facing: Facing.values.byName(json['facing'] as String? ?? 'right')),
      final other => throw StagePackException('unknown cloud type $other'),
    };
