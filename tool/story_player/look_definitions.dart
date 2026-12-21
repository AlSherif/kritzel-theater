// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/theater/effects/domain/effect_look.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_variants.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/look_grade.dart';
import 'package:kritzel_theater/features/theater/effects/domain/look_style.dart';
import 'package:kritzel_theater/features/theater/effects/domain/scene_time.dart';
import 'package:kritzel_theater/features/theater/effects/domain/toolkit.dart';

// The draft look definitions' reader (plan looks-spike, item 9, Decision 3): debug-only, in the
// developer player (not in lib/). Plan 4 of the batch turns the format into the shipped
// definitions and their loader; docs/evaluations/looks.md, "Definitions", is the format's
// description. Rules (ADR-0026): an unknown key is kept with its definition and ignored (a note
// lists it); a file of a newer version is read as far as understood (a note says so); a broken
// definition is skipped and the rest load; an unknown id falls back to the axis's neutral entry
// (a variant to its renderer's default).

/// The envelope's format name.
const lookFormat = 'kritzel-theater.looks';

/// The version this reader understands.
const lookVersion = 1;

/// The files of the draft, one per axis.
const lookFiles = [
  'times.json',
  'seasons.json',
  'weathers.json',
  'moods.json',
  'variants.json',
  'toolkit.json',
];

/// The axes of the definitions.
enum LookAxis { time, season, weather, mood, variant, toolkit }

/// The neutral entry of each axis: what an unknown id falls back to.
const neutralIds = {
  LookAxis.time: 'day',
  LookAxis.season: 'none',
  LookAxis.weather: 'neutral',
  LookAxis.mood: 'none',
};

/// The keys every definition may have.
const _commonKeys = {'id', 'axis', 'labels', 'writerHint'};

/// The keys each axis knows (the rest is kept and listed as unknown).
const _axisKeys = {
  LookAxis.time: {
    'night',
    'nightColour',
    'grade',
    'sky',
    'glows',
    'bodies',
    'corner',
    'light'
  },
  LookAxis.season: {
    'grade',
    'glow',
    'particles',
    'pace',
    'nightDarken',
    'bodies',
    'variants',
    'motion',
    'tones'
  },
  LookAxis.mood: {
    'grade',
    'glow',
    'particles',
    'pace',
    'nightDarken',
    'bodies',
    'variants',
    'motion',
    'tones'
  },
  LookAxis.weather: {
    'grade',
    'nightGrade',
    'neutral',
    'fog',
    'nightFog',
    'shimmer',
    'nightShimmer',
    'glow',
    'nightGlow',
    'stars',
    'streams',
    'clouds',
    'thunder',
    'variants'
  },
  LookAxis.variant: {
    'renderer',
    'default',
    'scary',
    'gentle',
    'lightning',
    'clouds',
    'rain',
    'snow',
    'bodies',
    'rainbow',
    'glow'
  },
  LookAxis.toolkit: {'wash', 'particles'},
};

/// One definition: its id, axis, labels and writer hint, the whole JSON object (known and
/// unknown keys alike, so a later writer can keep them) and the keys this reader didn't know.
final class LookDefinition {
  LookDefinition(this.id, this.axis, this.labels, this.writerHint, this.json,
      this.unknownKeys);

  final String id;
  final LookAxis axis;
  final Map<String, String> labels;
  final String writerHint;
  final Map<String, Object?> json;
  final List<String> unknownKeys;

  /// The renderer of a variant (`lightning`, `clouds` …).
  String? get renderer => json['renderer'] as String?;

  bool get isDefault => json['default'] == true;
  bool get scary => json['scary'] == true;
  String? get gentle => json['gentle'] as String?;
}

/// What a time of day does ([TimeLook]) and the sky bodies it asks for.
typedef TimeDef = ({
  SceneTime? time,
  TimeLook look,
  Map<String, Object?> bodies
});

/// A season's or a mood look's [LookStyle], its effects' motion (the lighting spike's
/// [EffectMood]), the sky bodies it asks for and the story tones it is the default of.
typedef StyleDef = ({
  LookStyle style,
  EffectMood motion,
  Map<String, Object?> bodies,
  List<String> tones
});

/// A scene weather at day or night.
typedef WeatherDef = ({
  bool neutral,
  LookGrade grade,
  double fog,
  double shimmer,
  double glow,
  double stars,
  String streams,
  bool clouds,
  bool thunder,
  Map<String, String> variants,
});

/// The definitions of all axes, read from the draft files.
final class LookLibrary {
  LookLibrary._(this._byAxis, this.notes);

  final Map<LookAxis, Map<String, LookDefinition>> _byAxis;

  /// What the reader noticed: unknown keys, newer files, skipped definitions.
  final List<String> notes;

  /// Reads the draft [files] (name → contents).
  factory LookLibrary.read(Map<String, String> files) {
    final byAxis = {
      for (final a in LookAxis.values) a: <String, LookDefinition>{}
    };
    final notes = <String>[];
    for (final MapEntry(key: name, value: text) in files.entries) {
      final Object? decoded;
      try {
        decoded = jsonDecode(text);
      } on FormatException catch (e) {
        notes.add('$name: not JSON, skipped ($e)');
        continue;
      }
      if (decoded is! Map<String, Object?> || decoded['format'] != lookFormat) {
        notes.add('$name: not a look file, skipped');
        continue;
      }
      final version = decoded['version'];
      if (version is! int) {
        notes.add('$name: no version, skipped');
        continue;
      }
      if (version > lookVersion) {
        notes.add('$name: version $version is newer than $lookVersion; '
            'read as far as understood');
      }
      for (final (i, raw)
          in ((decoded['definitions'] as List?) ?? const []).indexed) {
        final d = _definition(raw);
        if (d == null) {
          notes.add('$name: definition $i is broken, skipped');
          continue;
        }
        if (!_typedOk(d)) {
          notes.add('$name: ${d.id} has values out of shape, skipped');
          continue;
        }
        if (d.unknownKeys.isNotEmpty) {
          notes.add('$name: ${d.id} keeps unknown keys ${d.unknownKeys}');
        }
        if (byAxis[d.axis]!.containsKey(d.id)) {
          notes.add('$name: ${d.id} defined twice, the first one kept');
          continue;
        }
        byAxis[d.axis]![d.id] = d;
      }
    }
    return LookLibrary._(byAxis, notes);
  }

  static LookDefinition? _definition(Object? raw) {
    if (raw is! Map<String, Object?>) return null;
    final id = raw['id'], axisName = raw['axis'], labels = raw['labels'];
    final hint = raw['writerHint'];
    if (id is! String || axisName is! String || hint is! String) return null;
    if (labels is! Map || labels['de'] is! String || labels['en'] is! String) {
      return null;
    }
    final axis = LookAxis.values.where((a) => a.name == axisName).firstOrNull;
    if (axis == null) return null;
    final known = {..._commonKeys, ..._axisKeys[axis]!};
    return LookDefinition(
      id,
      axis,
      {'de': labels['de'] as String, 'en': labels['en'] as String},
      hint,
      raw,
      [
        for (final k in raw.keys)
          if (!known.contains(k)) k
      ],
    );
  }

  /// Whether the typed values of [d] read (a wrong type makes it broken).
  static bool _typedOk(LookDefinition d) {
    try {
      final probe = LookLibrary._({
        for (final a in LookAxis.values) a: {if (a == d.axis) d.id: d},
      }, []);
      switch (d.axis) {
        case LookAxis.time:
          probe.time(d.id);
        case LookAxis.season:
          probe.season(d.id);
        case LookAxis.mood:
          probe.mood(d.id);
        case LookAxis.weather:
          probe.weather(d.id, night: false);
          probe.weather(d.id, night: true);
        case LookAxis.variant:
          probe._variantValue(d);
        case LookAxis.toolkit:
          probe.wash(d.id);
          probe.particles(d.id);
      }
      return true;
    } on Object {
      return false;
    }
  }

  /// The ids of [axis], in file order.
  List<String> ids(LookAxis axis) => [..._byAxis[axis]!.keys];

  /// The variant ids of [renderer].
  List<String> variantIds(String renderer) => [
        for (final d in _byAxis[LookAxis.variant]!.values)
          if (d.renderer == renderer) d.id
      ];

  /// The definition of [id] on [axis], if there is one.
  LookDefinition? find(LookAxis axis, String id) => _byAxis[axis]![id];

  /// The definition of [id] on [axis], else the axis's neutral entry.
  LookDefinition? resolve(LookAxis axis, String id) =>
      find(axis, id) ??
      (neutralIds[axis] == null ? null : find(axis, neutralIds[axis]!));

  /// Every definition of every axis.
  Iterable<LookDefinition> get all => _byAxis.values.expand((m) => m.values);

  /// The default variant of [renderer] (the one marked `default`, else the first).
  String defaultVariant(String renderer) {
    final list = [
      for (final d in _byAxis[LookAxis.variant]!.values)
        if (d.renderer == renderer) d
    ];
    return (list.where((d) => d.isDefault).firstOrNull ?? list.firstOrNull)
            ?.id ??
        '$renderer.none';
  }

  /// The variant of [renderer] named [id], else the renderer's default.
  LookDefinition? variant(String renderer, String? id) {
    final d = id == null ? null : find(LookAxis.variant, id);
    if (d != null && d.renderer == renderer) return d;
    return find(LookAxis.variant, defaultVariant(renderer));
  }

  // --- Typed values -------------------------------------------------------------------------

  TimeDef time(String id) {
    final j = resolve(LookAxis.time, id)?.json ?? const {};
    final light = _map(j['light']);
    final glows = _map(j['glows']);
    final corner = _map(j['corner']);
    return (
      time: SceneTime.values.where((t) => t.name == id).firstOrNull,
      look: TimeLook(
        grade: grade(j['grade']),
        sky: _sky(j['sky']),
        night: _num(j['night'], 0),
        nightColour: _colourOrNull(j['nightColour']),
        sun: _num(glows['sun'], 1),
        moon: _num(glows['moon'], 1),
        stars: _num(glows['stars'], 1),
        lamps: _num(glows['lamps'], 1),
        light: TimeLight(
          colour: _colour(light['colour'], 0xFFFFC46B),
          strength: _num(light['strength'], 0),
          spreadDeg: _num(light['spreadDeg'], 40),
          side: TimeLightSide.values
                  .where((s) => s.name == light['side'])
                  .firstOrNull ??
              TimeLightSide.none,
          height: _num(light['height'], 0.35),
          pool: _num(light['pool'], 0.6),
        ),
        cornerSun: corner['sun'] == true,
        cornerMoon: corner['moon'] == true,
      ),
      bodies: _map(j['bodies']),
    );
  }

  StyleDef season(String id) => _style(resolve(LookAxis.season, id)?.json);

  StyleDef mood(String id) => _style(resolve(LookAxis.mood, id)?.json);

  StyleDef _style(Map<String, Object?>? raw) {
    final j = raw ?? const <String, Object?>{};
    final g = _map(j['glow']);
    return (
      style: LookStyle(
        grade: grade(j['grade']),
        glow: GlowScale(
          strength: _num(g['strength'], 1),
          reach: _num(g['reach'], 1),
          core: _num(g['core'], 0),
          colour: _num(g['colour'], 1),
          rays: _num(g['rays'], 1),
          twinkle: _num(g['twinkle'], 1),
        ),
        particles: _num(j['particles'], 1),
        pace:
            TransitionPace.values.where((p) => p.name == j['pace']).firstOrNull,
        variants: {
          for (final MapEntry(:key, :value) in _map(j['variants']).entries)
            key: value! as String,
        },
        nightDarken: _num(j['nightDarken'], 0),
      ),
      motion:
          EffectMood.values.where((m) => m.name == j['motion']).firstOrNull ??
              EffectMood.cheerful,
      bodies: _map(j['bodies']),
      tones: [for (final t in (j['tones'] as List?) ?? const []) t as String],
    );
  }

  WeatherDef weather(String id, {required bool night}) {
    final j = resolve(LookAxis.weather, id)?.json ?? const {};
    Object? at(String key) {
      final nightKey = 'night${key[0].toUpperCase()}${key.substring(1)}';
      return night && j.containsKey(nightKey) ? j[nightKey] : j[key];
    }

    return (
      neutral: j['neutral'] == true,
      grade: grade(at('grade')),
      fog: _num(at('fog'), 0),
      shimmer: _num(at('shimmer'), 0),
      glow: _num(at('glow'), 1),
      stars: _num(j['stars'], 1),
      streams: (j['streams'] as String?) ?? 'none',
      clouds: j['clouds'] == true,
      thunder: j['thunder'] == true,
      variants: {
        for (final MapEntry(:key, :value) in _map(j['variants']).entries)
          key: value! as String,
      },
    );
  }

  Object _variantValue(LookDefinition d) => switch (d.renderer) {
        'lightning' => lightningOf(d),
        'clouds' => cloudsOf(d),
        'rain' || 'snow' => streamOf(d),
        'stars' || 'sun' || 'moon' => bodies([_map(d.json['bodies'])]),
        'rainbow' => rainbowOf(d),
        'glow' => glowOf(d),
        _ => throw FormatException('unknown renderer ${d.renderer}'),
      };

  LightningLook lightningOf(LookDefinition? d) {
    final j = _map(d?.json['lightning']);
    if (j.isEmpty) return const LightningLook(shape: BoltShape.diagonal);
    return LightningLook(
      shape: BoltShape.values.where((s) => s.name == j['shape']).firstOrNull ??
          BoltShape.diagonal,
      flashes: _num(j['flashes'], 2).round(),
      flash: _num(j['flash'], 0.6),
      sharp: j['sharp'] == true,
      darkSky: _num(j['darkSky'], 0),
      boltWidth: _num(j['boltWidth'], 16),
      branches: _num(j['branches'], 0).round(),
      angleDeg: _num(j['angleDeg'], 0),
      length: _num(j['length'], 0.3),
      shake: _num(j['shake'], 1),
      boltColour: _colour(j['boltColour'], 0xFFFFE45C),
      edgeColour: _colour(j['edgeColour'], 0xFFE0A21A),
    ).clamped();
  }

  CloudLook cloudsOf(LookDefinition? d) {
    final j = _map(d?.json['clouds']);
    final size = (j['size'] as List?) ?? const [220, 380];
    return CloudLook(
      count: _num(j['count'], 7).round(),
      size: ((size[0]! as num).toDouble(), (size[1]! as num).toDouble()),
      speed: _num(j['speed'], 26),
      alpha: _num(j['alpha'], 0.92),
      colours: _colours(j['colours']),
      band: _num(j['band'], 0.3),
      shade: _num(j['shade'], 0.12),
      wobble: _num(j['wobble'], 0),
    ).clamped();
  }

  StreamLook streamOf(LookDefinition? d) {
    final j = _map(d?.json[d.renderer ?? 'rain']);
    return StreamLook(
      count: _num(j['count'], 140).round(),
      speed: _num(j['speed'], 1),
      size: _num(j['size'], 1),
      slantDeg: _num(j['slantDeg'], 8),
      sway: _num(j['sway'], 1),
      alpha: _num(j['alpha'], 0.85),
      tint: _num(j['tint'], 0.2),
    ).clamped();
  }

  RainbowLook rainbowOf(LookDefinition? d) {
    final j = _map(d?.json['rainbow']);
    return RainbowLook(
      alpha: _num(j['alpha'], 0.82),
      glow: _num(j['glow'], 0.5),
      bandWidth: _num(j['bandWidth'], 1),
      twoArcs: j['twoArcs'] == true,
      pale: _num(j['pale'], 0),
    ).clamped();
  }

  MagicGlowLook glowOf(LookDefinition? d) {
    final j = _map(d?.json['glow']);
    return MagicGlowLook(
      colours: _colours(j['colours']),
      cycleHz: _num(j['cycleHz'], 0),
      strength: _num(j['strength'], 0.7),
      reach: _num(j['reach'], 0.5),
      pulseHz: _num(j['pulseHz'], 0.5),
      sparkles: _num(j['sparkles'], 0),
    ).clamped();
  }

  /// The sky bodies of [layers] merged in order (a later layer's keys win).
  SkyBodiesLook bodies(List<Map<String, Object?>> layers) {
    final j = <String, Object?>{for (final l in layers) ...l};
    return SkyBodiesLook(
      sunScale: _num(j['sunScale'], 1),
      moonScale: _num(j['moonScale'], 1),
      rays: _num(j['rays'], 12).round(),
      moonFull: j['moonFull'] == true,
      starCount: _num(j['starCount'], 1),
      starSize: _num(j['starSize'], 1),
      twinkle: _num(j['twinkle'], 1),
      glow: _num(j['glow'], 1),
      sunGlow: _num(j['sunGlow'], 1),
      moonGlow: _num(j['moonGlow'], 1),
      droop: _num(j['droop'], 0),
    ).clamped();
  }

  /// The sky-body keys of a variant (empty when it has none).
  Map<String, Object?> bodiesOf(LookDefinition? d) => _map(d?.json['bodies']);

  ColourWashSpec? wash(String id) {
    final j = _map(find(LookAxis.toolkit, id)?.json['wash']);
    if (j.isEmpty) return null;
    return washFrom(j);
  }

  ParticleSpec? particles(String id) {
    final j = _map(find(LookAxis.toolkit, id)?.json['particles']);
    if (j.isEmpty) return null;
    return particlesFrom(j);
  }

  // --- Shared parsers (also for the AI's answers) -------------------------------------------

  static ColourWashSpec washFrom(Map<String, Object?> j) => ColourWashSpec(
        colours: _colours(j['colours']),
        region:
            WashRegion.values.where((r) => r.name == j['region']).firstOrNull ??
                WashRegion.stage,
        motion:
            WashMotion.values.where((m) => m.name == j['motion']).firstOrNull ??
                WashMotion.still,
        blend:
            WashBlend.values.where((b) => b.name == j['blend']).firstOrNull ??
                WashBlend.tint,
        strength: _num(j['strength'], 0.35),
        speed: _num(j['speed'], 3),
        angleDeg: _num(j['angleDeg'], 0),
        radius: _num(j['radius'], 0.3),
      ).clamped();

  static ParticleSpec particlesFrom(Map<String, Object?> j) => ParticleSpec(
        shape: ToolkitShape.values
                .where((s) => s.name == j['shape'])
                .firstOrNull ??
            ToolkitShape.star,
        colours: _colours(j['colours']),
        source: ParticleSource.values
                .where((s) => s.name == j['source'])
                .firstOrNull ??
            ParticleSource.point,
        speed: _num(j['speed'], 160),
        directionDeg: (j['directionDeg'] as num?)?.toDouble(),
        rate: _num(j['rate'], 20),
        reach: _num(j['reach'], 400),
        lifetime: (j['lifetime'] as num?)?.toDouble(),
        spread: _num(j['spread'], 30),
        gravity: _num(j['gravity'], 0),
        size: _num(j['size'], 36),
        spin: _num(j['spin'], 1),
        burst: j['burst'] == true,
        duration: (j['duration'] as num?)?.toDouble(),
      ).clamped();

  static LookGrade grade(Object? raw) {
    final j = _map(raw);
    if (j.isEmpty) return LookGrade.neutral;
    return LookGrade(
      saturation: _num(j['saturation'], 1),
      contrast: _num(j['contrast'], 1),
      level: _num(j['level'], 1),
      tint: _colour(j['tint'], 0xFFFFFFFF),
      tintAmount: _num(j['tintAmount'], 0),
      warm: _num(j['warm'], 1),
      green: _num(j['green'], 1),
      cool: _num(j['cool'], 1),
      shadows: _colour(j['shadows'], 0xFF808080),
      highlights: _colour(j['highlights'], 0xFF808080),
      split: _num(j['split'], 0),
      vignette: _num(j['vignette'], 0),
      vignetteColour: _colour(j['vignetteColour'], 0xFF000000),
    );
  }

  static SkyGrade _sky(Object? raw) {
    final j = _map(raw);
    if (j.isEmpty) return SkyGrade.none;
    return SkyGrade(
      colour: _colour(j['colour'], 0xFFFFFFFF),
      amount: _num(j['amount'], 0),
      height: _num(j['height'], 0.45),
      softness: _num(j['softness'], 0.6),
      keep: _num(j['keep'], 0.6),
    );
  }

  static Map<String, Object?> _map(Object? raw) =>
      raw is Map<String, Object?> ? raw : const {};

  static double _num(Object? raw, double fallback) => switch (raw) {
        null => fallback,
        final num n => n.toDouble(),
        _ => throw FormatException('not a number: $raw'),
      };

  static int _colour(Object? raw, int fallback) =>
      _colourOrNull(raw) ?? fallback;

  static int? _colourOrNull(Object? raw) {
    if (raw == null) return null;
    if (raw is! String || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(raw)) {
      throw FormatException('not a colour: $raw');
    }
    return 0xFF000000 | int.parse(raw.substring(1), radix: 16);
  }

  static List<int> _colours(Object? raw) =>
      [for (final c in (raw as List?) ?? const []) _colour(c, 0xFFFFFFFF)];
}
