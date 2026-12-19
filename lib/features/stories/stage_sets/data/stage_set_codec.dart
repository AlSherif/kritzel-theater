// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/story_script/story_script.dart';

import '../domain/stage_set.dart';

/// The version of `stage_sets.screens_json` this code writes and reads.
const screensFormatVersion = 1;

/// A stage set's screens as `screens_json` version [screensFormatVersion] (ADR-0015): a list of
/// `{"id", "base", "figures", "way"}`. Every key is written; enums as fixed strings.
String encodeScreens(List<StageScreen> screens) =>
    jsonEncode([for (final s in screens) _screen(s)]);

/// The screens in `screens_json` of [version]. Like the other formats (ADR-0006, ADR-0014),
/// unknown or missing keys, unknown enum values, a value out of the model's limits and a newer
/// [version] are rejected with a [FormatException]; the way rules of a stage set (none on the
/// first screen, one on every later screen) are checked here too.
List<StageScreen> decodeScreens(String json, int version) {
  if (version != screensFormatVersion) {
    throw FormatException('Unknown screens format version $version');
  }
  try {
    final list = jsonDecode(json);
    if (list is! List) throw const FormatException('Screens are a list');
    final screens = [for (final s in list) _readScreen(s)];
    if (screens.isEmpty) throw const FormatException('No screens');
    if (screens.first.way != null) {
      throw const FormatException('The first screen has no way in');
    }
    if (screens.skip(1).any((s) => s.way == null)) {
      throw const FormatException('A later screen lacks its way in');
    }
    return screens;
  } on ArgumentError catch (e) {
    throw FormatException('Screens out of limits: ${e.message}');
  } on TypeError catch (e) {
    throw FormatException('Screens of the wrong type: $e');
  }
}

/// A fill as JSON (also used by flat image recipes).
Map<String, Object?> fillJson(Fill fill) => switch (fill) {
      SolidFill(:final argb) => {'type': 'solid', 'argb': argb},
      GradientFill(:final topArgb, :final bottomArgb) => {
          'type': 'gradient',
          'topArgb': topArgb,
          'bottomArgb': bottomArgb,
        },
    };

Map<String, Object?> _screen(StageScreen s) => {
      'id': s.id.value,
      'base': _base(s.base),
      'figures': [for (final f in s.figures) _figure(f)],
      'way': switch (s.way) {
        null => null,
        final way => {
            'toward': _directions[way.toward],
            'loop': [for (final b in way.loop) _base(b)],
            'loopScreens': way.loopScreens,
          },
      },
    };

Map<String, Object?> _base(ScreenBase base) => switch (base) {
      PaperScreenBase(:final fill) => {'type': 'paper', 'fill': fillJson(fill)},
      PlateScreenBase(:final plate) => {'type': 'plate', 'figure': plate.id},
    };

Map<String, Object?> _figure(PlacedFigure f) => {
      'id': f.id.value,
      'figure': f.figure.id,
      'x': f.x,
      'y': f.y,
      'scale': f.scale,
      'facing': _facings[f.facing],
      'role': _roles[f.role],
      'makesSounds': f.makesSounds,
      'name': f.name,
      'description': f.description,
      'tags': f.tags,
    };

const _directions = {
  ScreenDirection.left: 'left',
  ScreenDirection.right: 'right',
  ScreenDirection.up: 'up',
  ScreenDirection.down: 'down',
};
const _facings = {Facing.left: 'left', Facing.right: 'right'};
const _roles = {
  StageRole.fixed: 'fixed',
  StageRole.movable: 'movable',
  StageRole.actor: 'actor',
};

Map<String, Object?> _object(Object? json, Set<String> keys, String what) {
  if (json is! Map<String, Object?>) {
    throw FormatException('$what is an object');
  }
  final actual = json.keys.toSet();
  if (actual.length != keys.length || !actual.containsAll(keys)) {
    throw FormatException('$what has the keys $keys, got $actual');
  }
  return json;
}

T _enum<T>(Map<T, String> mapping, Object? value, String what) {
  for (final MapEntry(:key, value: name) in mapping.entries) {
    if (name == value) return key;
  }
  throw FormatException('Unknown $what: $value');
}

double _number(Object? value) => (value as num).toDouble();

StageScreen _readScreen(Object? json) {
  final m = _object(json, {'id', 'base', 'figures', 'way'}, 'A screen');
  return StageScreen(
    id: ScreenId(m['id'] as String),
    base: _readBase(m['base']),
    figures: [for (final f in m['figures'] as List) _readFigure(f)],
    way: switch (m['way']) {
      null => null,
      final way => _readWay(way),
    },
  );
}

ScreenWay _readWay(Object? json) {
  final m = _object(json, {'toward', 'loop', 'loopScreens'}, 'A way');
  final loop = m['loop'] as List;
  if (loop.length > StageSetLimits.maxFormatLoopTiles) {
    throw const FormatException('Too many loop tiles');
  }
  return ScreenWay(
    toward: _enum(_directions, m['toward'], 'direction'),
    loop: [for (final b in loop) _readBase(b)],
    loopScreens: m['loopScreens'] as int,
  );
}

ScreenBase _readBase(Object? json) {
  if (json is! Map<String, Object?>) {
    throw const FormatException('A base is an object');
  }
  return switch (json['type']) {
    'paper' => PaperScreenBase(
        _readFill(_object(json, {'type', 'fill'}, 'A paper base')['fill'])),
    'plate' => PlateScreenBase(FigureRef(
        _object(json, {'type', 'figure'}, 'A plate base')['figure'] as String)),
    final type => throw FormatException('Unknown base type: $type'),
  };
}

Fill _readFill(Object? json) {
  if (json is! Map<String, Object?>) {
    throw const FormatException('A fill is an object');
  }
  return switch (json['type']) {
    'solid' =>
      SolidFill(_object(json, {'type', 'argb'}, 'A solid fill')['argb'] as int),
    'gradient' => () {
        final m =
            _object(json, {'type', 'topArgb', 'bottomArgb'}, 'A gradient fill');
        return GradientFill(
            topArgb: m['topArgb'] as int, bottomArgb: m['bottomArgb'] as int);
      }(),
    final type => throw FormatException('Unknown fill type: $type'),
  };
}

PlacedFigure _readFigure(Object? json) {
  final m = _object(
      json,
      {
        'id',
        'figure',
        'x',
        'y',
        'scale',
        'facing',
        'role',
        'makesSounds',
        'name',
        'description',
        'tags',
      },
      'A placed figure');
  return PlacedFigure(
    id: PlacedFigureId(m['id'] as String),
    figure: FigureRef(m['figure'] as String),
    x: _number(m['x']),
    y: _number(m['y']),
    scale: _number(m['scale']),
    facing: _enum(_facings, m['facing'], 'facing'),
    role: _enum(_roles, m['role'], 'role'),
    makesSounds: m['makesSounds'] as bool,
    name: m['name'] as String?,
    description: m['description'] as String?,
    tags: [for (final t in m['tags'] as List) t as String],
  );
}
