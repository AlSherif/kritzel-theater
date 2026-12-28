// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_palette.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:path_provider/path_provider.dart';

const _dirDefine = String.fromEnvironment('STORY_PLAYER_DIR');

/// The developer player's bundle (built by `test/eval/story_player_bundle_test.dart`): stories,
/// cut-outs, plates, the plates' main colours and each story's requested effects.
final class Bundle {
  Bundle(this.dir, this.index);

  /// The bundle in STORY_PLAYER_DIR, else in `story-player/` in the app's documents folder;
  /// null (with the folder) when it has no `index.json`.
  static Future<(Bundle?, Directory)> load() async {
    final dir = _dirDefine.isNotEmpty
        ? Directory(_dirDefine)
        : Directory(
            '${(await getApplicationDocumentsDirectory()).path}/story-player');
    final file = File('${dir.path}/index.json');
    if (!file.existsSync()) return (null, dir);
    return (
      Bundle(dir, jsonDecode(file.readAsStringSync()) as Map<String, Object?>),
      dir
    );
  }

  final Directory dir;
  final Map<String, Object?> index;

  late final TheaterImages images = _BundleImages(dir, index);

  /// The plates by drawing ref.
  Map<String, String> get plates => {
        for (final MapEntry(:key, :value)
            in ((index['plates'] as Map?) ?? const {}).entries)
          '$key': '$value',
      };

  /// The cut-outs by figure id.
  List<String> get figures => [
        ...((index['figures'] as Map?) ?? const {}).keys.map((k) => '$k')
      ]..sort();

  Uint8List? read(String file) {
    final f = File('${dir.path}/$file');
    return f.existsSync() ? f.readAsBytesSync() : null;
  }

  /// The main colours of the plate [ref] (none for an older bundle or paper).
  List<DrawingColour> palette(String? ref) => [
        for (final c
            in ((index['palettes'] as Map?)?[ref] as List?) ?? const [])
          (
            argb: ((c as Map)['argb'] as num).toInt(),
            share: (c['share'] as num).toDouble()
          ),
      ];

  /// The requested effects of the story in [file], per scene (empty for an older bundle).
  List<SceneEffects> effects(String file) => [
        for (final s
            in ((index['effects'] as Map?)?[file] as List?) ?? const [])
          SceneEffects.fromJson(s as Map),
      ];
}

/// What a story's answer asked for in one scene: its effect steps (with a rough start from the
/// scene start) and its stage wishes.
final class SceneEffects {
  SceneEffects(
      this.scene, this.plate, this.transitionSeconds, this.steps, this.wishes);

  factory SceneEffects.fromJson(Map json) => SceneEffects(
        json['scene'] as int,
        json['plate'] as String?,
        (json['transitionSeconds'] as num).toDouble(),
        [
          for (final s in json['steps'] as List)
            (
              atSeconds: ((s as Map)['atSeconds'] as num).toDouble(),
              who: s['who'] as String,
              target: s['target'] as String,
              text: s['text'] as String,
              kinds: [for (final k in s['kinds'] as List) '$k'],
            ),
        ],
        [
          for (final w in json['wishes'] as List)
            (
              text: (w as Map)['text'] as String,
              kinds: [for (final k in w['kinds'] as List) '$k'],
            ),
        ],
      );

  final int scene;
  final String? plate;
  final double transitionSeconds;
  final List<
      ({
        double atSeconds,
        String who,
        String target,
        String text,
        List<String> kinds
      })> steps;
  final List<({String text, List<String> kinds})> wishes;
}

/// The bundle's cut-outs (by figure id) and plates (by drawing ref); missing ones read as null
/// (the stage shows a placeholder).
final class _BundleImages implements TheaterImages {
  _BundleImages(this._dir, this._index);

  final Directory _dir;
  final Map<String, Object?> _index;

  Uint8List? _read(String? file) {
    if (file == null) return null;
    final f = File('${_dir.path}/$file');
    return f.existsSync() ? f.readAsBytesSync() : null;
  }

  @override
  Future<FigureImage?> figure(FigureRef figure) async {
    final entry = (_index['figures'] as Map?)?[figure.id] as Map?;
    final bytes = _read(entry?['file'] as String?);
    if (bytes == null) return null;
    final view = SpriteView.values.byName(entry!['view'] as String);
    final heading = entry['heading'] as int;
    return FigureImage(bytes,
        orientation: SpriteOrientation(
            view,
            switch (view) {
              SpriteView.side || SpriteView.top => heading,
              _ => null,
            }),
        light: _words(entry['light']));
  }

  /// Light words of an index entry (`{"kind": "sun", "glow": ["golden"]}`; optional, plan
  /// lights-and-toolkit).
  static LightWords? _words(Object? light) => light is Map
      ? LightWords(light['kind'] as String,
          glow: [for (final w in (light['glow'] as List?) ?? const []) '$w'])
      : null;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async =>
      _read((_index['plates'] as Map?)?[drawing.id] as String?);

  @override
  Future<List<int>?> palette(DrawingRef drawing) async => [
        for (final c
            in ((_index['palettes'] as Map?)?[drawing.id] as List?) ?? const [])
          ((c as Map)['argb'] as num).toInt(),
      ];

  /// A plate's light sources from the index (`lights`: by plate id, each with `box` [left,
  /// top, right, bottom] in 0..1 and its light words; optional, plan lights-and-toolkit).
  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async => const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async => [
        for (final l
            in ((_index['lights'] as Map?)?[drawing.id] as List?) ?? const [])
          if (l
              case {
                'box': [
                  final num left,
                  final num top,
                  final num right,
                  final num bottom
                ],
              })
            PlateLight(
                SpriteBox(left.toDouble(), top.toDouble(), right.toDouble(),
                    bottom.toDouble()),
                _words(l)!),
      ];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];
}
