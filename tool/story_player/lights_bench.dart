// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show StageDetail;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'bench_summary.dart';

/// The lights' benchmark on the built stage (plan lights-and-toolkit, T4): a show on the demo
/// meadow whose scenes play the lights and the lighting steps of format v5 through the real
/// `TheaterScreen`, each scene measured for 4 s after 1.5 s to settle (Flutter's `FrameTiming`:
/// build and raster p50 / p90 / max, frames, the particles' peak). Prints one `LIGHTS_BENCH
/// {json}` line per scene and `LIGHTS_BENCH done` at the end. Start it with
/// `--dart-define=STORY_PLAYER_LIGHTS_BENCH=1`.
///
/// With [round2] it plays the effects of plan effects-round-2 instead (`EFFECTS2_BENCH`; the
/// light effects in a dark room, the storms with hail and leaves, the changes of light, fog,
/// shadow areas, the new particles and the figure moves).
///
/// With [shadows] it plays the shadows of plan shadows (`SHADOWS_BENCH`; cast shadows from a
/// point light, a low sun and a moon beam, looming and passing shadows, the worst dark and sunny
/// cases); run it after the lights' bench in the same emulator boot for the reference.
///
/// With [materials] it plays the effect looks of plan effect-looks (`MATERIALS_BENCH`): fire in
/// its forms, dust, smoke, sparks, impacts, trails behind walking figures, lit paper and the
/// kinds that became light, and the cap case: fire, a trail,
/// rain and confetti at once.
///
/// With [forms] it plays the materials' forms of plan effect-forms (`FORMS_BENCH`), in two shows
/// (1 and 2; a script holds six scenes): every material staying, bursting, hitting, trailing
/// and coming once, and a cap case.
///
/// The stage plays at the pinned [detail] level (plan lit-figures-and-shadows, ADR-0037; full
/// by default); a level other than full is named in the cases' lab, e.g. `shadows (lean)`.
class LightsBench extends StatefulWidget {
  const LightsBench(
      {super.key,
      this.measured,
      this.round2 = false,
      this.shadows = false,
      this.sources = false,
      this.materials = false,
      this.forms,
      this.detail = StageDetail.full});

  /// The detail level the stage plays at.
  final StageDetail detail;

  /// Set by "Measure all" (plan tablet-effects): completed with the scenes' cases when the
  /// show is measured.
  final Completer<List<BenchCase>>? measured;

  /// Whether it measures the effects of plan effects-round-2.
  final bool round2;

  /// Whether it measures the shadows of plan shadows.
  final bool shadows;

  /// Whether it measures the light sources of plan light-sources-and-shapes: more practicals
  /// than six, pitch black's contour glows, asked-for stars.
  final bool sources;

  /// Whether it measures the effect looks of plan effect-looks.
  final bool materials;

  /// The show of the materials' forms of plan effect-forms: 1, 2 or none.
  final int? forms;

  @override
  State<LightsBench> createState() => _LightsBenchState();
}

const _fox = RoleId('fox');
const _owl = RoleId('owl');
const _hedgehog = RoleId('hedgehog');
const _meadow = DrawingRef('demo-meadow');

/// Settle, then measure (seconds); each scene waits for both.
const double _settle = 1.5, _measure = 4;

/// The demo images with light sources: the meadow's sun, a lamp and an optional window on its
/// plate, the oak cut as a moon layer, and the owl as a magic light in changing colours; two
/// drawn clouds.
class _LitDemoImages implements TheaterImages {
  const _LitDemoImages({this.more = false});

  /// More drawn lights (plan light-sources-and-shapes: more practicals than six).
  final bool more;

  static const _demo = DemoImages();

  @override
  Future<FigureImage?> figure(FigureRef figure) async {
    final image = await _demo.figure(figure);
    if (image == null || figure.id != 'demo-owl') return image;
    return FigureImage(image.bytes,
        orientation: image.orientation,
        light: LightWords('magic', glow: const ['changing']));
  }

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) => _demo.drawing(drawing);

  @override
  Future<List<int>?> palette(DrawingRef drawing) => _demo.palette(drawing);

  /// Two drawn clouds (plan drawn-clouds): the tree cut as a cloud layer, which drifts and
  /// darkens with the weather, and one painted on the plate, which darkens in place.
  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async =>
      drawing == _meadow
          ? const [
              LayerCloud(FigureRef('demo-tree'), x: 0.72, y: 0.3, scale: 0.35),
              PlateCloud(SpriteBox(0.5, 0.04, 0.68, 0.18)),
            ]
          : const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async => [
        ...await _demo.lights(drawing),
        PlateLight(const SpriteBox(0.1, 0.45, 0.16, 0.58), LightWords('lamp')),
        PlateLight(const SpriteBox(0.42, 0.5, 0.5, 0.62),
            LightWords('window', glow: const ['optional'])),
        LayerLight(const FigureRef('demo-oak'), LightWords('moon'),
            x: 0.2, y: 0.32, scale: 0.4),
        if (more) ...[
          PlateLight(
              const SpriteBox(0.3, 0.5, 0.34, 0.58), LightWords('candle')),
          PlateLight(const SpriteBox(0.6, 0.58, 0.68, 0.7), LightWords('fire')),
          PlateLight(const SpriteBox(0.84, 0.38, 0.9, 0.48),
              LightWords('other_light')),
          PlateLight(const SpriteBox(0.7, 0.4, 0.75, 0.5), LightWords('lamp')),
        ],
      ];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];
}

/// The cases: a name and the scene's look and steps (at most six scenes and two toolkit uses a
/// scene, the script's limits).
final _lightCases = <(String, SceneLook, List<TimelineStep>)>[
  ('idle (no look)', SceneLook(), const []),
  (
    'sunset: drawn sun, low sun light',
    SceneLook(time: const LookId('sunset'), weather: LookIds.clear),
    const []
  ),
  (
    'night strong: lamp, window, moon layer, stars, magic glows on every role',
    SceneLook(
        time: LookIds.night,
        nightStrength: TimeStrength.strong,
        weather: LookIds.clear),
    const [
      GlowStep(LightSourceTarget(LookId('window'))),
      GlowStep(RoleTarget(_fox),
          colour: LookId('changing'), strength: LookStrength.strong),
      GlowStep(RoleTarget(_hedgehog), colour: LookId('blue')),
    ]
  ),
  (
    'moonlit night: moonlight, focus spotlight, directed light',
    SceneLook(
        time: const LookId('moonlitNight'),
        weather: LookIds.clear,
        lightOn: _fox),
    const [
      FocusStep(RoleTarget(_owl), hint: FocusKind.spotlight),
      LightStep(LightSourceTarget(LookId('lamp')), RoleTarget(_hedgehog)),
    ]
  ),
  (
    'wash dream cycle, figure confetti, magic particles',
    SceneLook(weather: LookIds.clear),
    [
      WashStep(WashSpec(preset: const LookId('wash.dreamCycle')),
          strength: 0.35),
      _confetti,
      for (var i = 0; i < 3; i++) ...[
        const ParticlesStep(ParticlesKind.magic,
            from: RoleTarget(_owl), to: RoleTarget(_fox)),
        const WaitStep(Duration(milliseconds: 1500)),
      ],
    ]
  ),
  (
    'worst: strong night, winter, spooky, storm, every step (300 cap)',
    SceneLook(
        time: LookIds.night,
        nightStrength: TimeStrength.strong,
        season: const LookId('winter'),
        mood: const LookId('spooky'),
        weather: const LookId('stormy'),
        lightOn: _fox),
    [
      const GlowStep(LightSourceTarget(LookId('window'))),
      const GlowStep(RoleTarget(_fox), colour: LookId('changing')),
      const FocusStep(RoleTarget(_owl), hint: FocusKind.spotlight),
      const LightStep(LightSourceTarget(LookId('lamp')), RoleTarget(_hedgehog)),
      WashStep(WashSpec(preset: const LookId('wash.dreamCycle')),
          strength: 0.35),
      _confetti,
      for (var i = 0; i < 3; i++) ...[
        const ParticlesStep(ParticlesKind.smoke, from: RoleTarget(_hedgehog)),
        const ParticlesStep(ParticlesKind.magic,
            from: RoleTarget(_owl), to: RoleTarget(_fox)),
        const WaitStep(Duration(milliseconds: 1500)),
      ],
    ]
  ),
];

StageEffectStep _effect(String id,
        {RoleId? target,
        StagePoint? at,
        LightTarget? source,
        double strength = 0.6,
        Map<String, Object> settings = const {}}) =>
    StageEffectStep(EffectId(id),
        target: target,
        at: at,
        source: source,
        strength: strength,
        settings: EffectSettings(settings));

/// The cases of plan effects-round-2 (at most six scenes).
final _round2Cases = <(String, SceneLook, List<TimelineStep>)>[
  (
    'dark room: a red stuttering lamp pool, drawn lamp and window glow',
    SceneLook(time: const LookId('darkRoom'), weather: LookIds.clear),
    [
      _effect('light:lamp',
          source: const LightSourceTarget(LookId('lamp')),
          strength: 0.9,
          settings: const {
            'tint': 'red',
            'flicker': 'stutter',
            'shape': 'pool'
          }),
      const GlowStep(LightSourceTarget(LookId('window'))),
    ]
  ),
  (
    'thunderstorm with hail, falling leaves',
    SceneLook(weather: LookIds.clear),
    [
      _effect('weather:storm:thunder'),
      _effect('weather:hail'),
      _effect('weather:leaves'),
    ]
  ),
  (
    'sunset change of light, fog, three shadow areas',
    SceneLook(weather: LookIds.clear),
    [
      _effect('transition:sunset'),
      _effect('weather:fog', strength: 0.8),
      _effect('shadow:area', target: _fox),
      _effect('shadow:area', target: _owl),
      _effect('shadow:area', settings: const {'region': 'ground'}),
    ]
  ),
  (
    'night: a cold moon beam with a hard edge, fireflies, rising stars',
    SceneLook(time: LookIds.night, weather: LookIds.clear),
    [
      _effect('light:moon',
          source: const LightSourceTarget(LookId('moon')),
          target: _hedgehog,
          settings: const {'shape': 'beam', 'edge': 'hard'}),
      _effect('magic:fireflies', at: const StagePoint(0.5, 0.6)),
      _effect('magic:rising-stars', target: _owl),
    ]
  ),
  (
    'colourful confetti, hearts, a colourful glow, a float',
    SceneLook(weather: LookIds.clear),
    [
      _effect('magic:confetti',
          at: const StagePoint(0.5, 0.5),
          settings: const {'tint': 'colourful'}),
      _effect('magic:hearts', target: _fox),
      const GlowStep(RoleTarget(_hedgehog), colour: LookId('colourful')),
      const FigureEffectStep(_owl, EffectIds.figureFloat,
          duration: Duration(seconds: 3)),
    ]
  ),
  (
    'worst: dark room, storm with hail, candle glow, shadow, sparkles',
    SceneLook(time: const LookId('darkRoom'), weather: LookIds.clear),
    [
      _effect('weather:storm:hail'),
      _effect('light:candle',
          source: const RoleTarget(_owl),
          settings: const {'flicker': 'strong'}),
      _effect('shadow:area', target: _fox),
      _effect('magic:sparkle', target: _hedgehog),
      _effect('weather:leaves'),
    ]
  ),
];

const _tree = RoleId('tree');
const _oak = RoleId('oak');
const _wolf = RoleId('wolf');

/// Four or six figures in a row.
const _four = [
  Placement(role: _fox, at: StagePoint(0.2, 0.85)),
  Placement(role: _owl, at: StagePoint(0.4, 0.82)),
  Placement(role: _hedgehog, at: StagePoint(0.6, 0.88), facing: Facing.left),
  Placement(role: _tree, at: StagePoint(0.8, 0.85)),
];
const _six = [
  Placement(role: _fox, at: StagePoint(0.12, 0.85)),
  Placement(role: _owl, at: StagePoint(0.28, 0.82)),
  Placement(role: _hedgehog, at: StagePoint(0.44, 0.88), facing: Facing.left),
  Placement(role: _tree, at: StagePoint(0.6, 0.85)),
  Placement(role: _oak, at: StagePoint(0.75, 0.84)),
  Placement(role: _wolf, at: StagePoint(0.9, 0.86), facing: Facing.left),
];

/// The cases of plan shadows (at most six scenes): a name, the look, the steps and who stands
/// on stage.
final _shadowCases = <(String, SceneLook, List<TimelineStep>, List<Placement>)>[
  (
    'dark room: a light from a point, four figures casting',
    SceneLook(time: const LookId('darkRoom'), weather: LookIds.clear),
    [
      _effect('light:lamp',
          source: const PointTarget(StagePoint(0.5, 0.5)), strength: 0.9),
    ],
    _four,
  ),
  (
    'sunset: four figures walking with long shadows',
    SceneLook(time: const LookId('sunset'), weather: LookIds.clear),
    [
      TogetherStep(const [
        MoveStep(_fox, StagePoint(0.35, 0.85), duration: Duration(seconds: 6)),
        MoveStep(_owl, StagePoint(0.55, 0.82), duration: Duration(seconds: 6)),
        MoveStep(_hedgehog, StagePoint(0.45, 0.88),
            duration: Duration(seconds: 6)),
        MoveStep(_tree, StagePoint(0.65, 0.85), duration: Duration(seconds: 6)),
      ]),
    ],
    _four,
  ),
  (
    'moonlit night: four figures, a moon beam',
    SceneLook(time: const LookId('moonlitNight'), weather: LookIds.clear),
    [
      _effect('light:moon',
          source: const LightSourceTarget(LookId('moon')),
          target: _hedgehog,
          settings: const {'shape': 'beam'}),
    ],
    _four,
  ),
  (
    'a looming shadow of a role off stage, a passing bird, three shadow areas',
    SceneLook(weather: LookIds.clear),
    [
      _effect('shadow:looming',
          target: _wolf, settings: const {'size': 'huge'}),
      _effect('shadow:area', target: _fox),
      _effect('shadow:area', target: _owl),
      _effect('shadow:area', settings: const {'region': 'ground'}),
      const StageEffectStep(EffectId('shadow:passing:bird'),
          duration: Duration(seconds: 6)),
    ],
    _four,
  ),
  (
    'worst: dark room, storm with hail, candle, six casting, looming, passing, sparkles',
    SceneLook(time: const LookId('darkRoom'), weather: LookIds.clear),
    [
      _effect('weather:storm:hail'),
      _effect('light:candle',
          source: const RoleTarget(_owl),
          settings: const {'flicker': 'strong'}),
      _effect('shadow:looming', target: _fox),
      _effect('magic:sparkle', target: _hedgehog),
      const StageEffectStep(EffectId('shadow:passing:wings'),
          duration: Duration(seconds: 6)),
    ],
    _six,
  ),
  (
    'worst sunny: drawn sun, six mild shadows, a beam on one, a passing bird',
    SceneLook(weather: const LookId('sunny')),
    [
      _effect('light:lamp',
          source: const LightSourceTarget(LookId('lamp')),
          target: _fox,
          settings: const {'shape': 'beam'}),
      const StageEffectStep(EffectId('shadow:passing:bird'),
          duration: Duration(seconds: 6)),
    ],
    _six,
  ),
];

/// The cases of plan light-sources-and-shapes (six figures, more drawn lights than six
/// practicals, the time's spot on the fox): a name, the look, the steps and who stands on stage.
final _sourceCases = <(String, SceneLook, List<TimelineStep>, List<Placement>)>[
  (
    'dark room: six figures, more lights than six practicals',
    SceneLook(time: const LookId('darkRoom'), weather: LookIds.clear),
    [
      _effect('light:candle', at: const StagePoint(0.5, 0.45)),
    ],
    _six,
  ),
  (
    'pitch black: six figures with contour glows, more lights than six practicals',
    SceneLook(time: const LookId('pitchBlack'), weather: LookIds.clear),
    [
      _effect('light:candle', at: const StagePoint(0.5, 0.45)),
    ],
    _six,
  ),
  (
    'night: a torch on the hedgehog, more lights than six practicals',
    SceneLook(
        time: const LookId('moonlitNight'),
        weather: LookIds.clear,
        lightOn: _fox),
    [_effect('light:torch', target: _hedgehog)],
    _six,
  ),
  (
    'night: 48 asked-for stars, lightning flashes',
    SceneLook(time: LookIds.night, weather: LookIds.clear),
    [
      _effect('light:star', strength: 0.9),
      _effect('light:lightning', at: const StagePoint(0.5, 0.2)),
    ],
    _six,
  ),
];

/// A burst every 1.3 s over the whole measurement.
List<TimelineStep> _again(List<TimelineStep> steps) => [
      for (var i = 0; i < 4; i++) ...[
        ...steps,
        const WaitStep(Duration(milliseconds: 1300)),
      ],
    ];

/// The figures of [trails] walk to and fro over the whole measurement, their trails behind them.
List<TimelineStep> _trails(Map<RoleId, String> trails) {
  MoveStep to(int j, RoleId role, double x) =>
      MoveStep(role, StagePoint(j.isEven ? x : 1 - x, 0.85),
          duration: const Duration(seconds: 1));
  return [
    for (final MapEntry(key: role, value: material) in trails.entries)
      FigureEffectStep(role, EffectId('trail:$material'),
          duration: const Duration(milliseconds: 50)),
    for (var i = 0; i < 3; i++)
      for (final x in const [0.75, 0.25])
        if (trails.length == 1)
          to(0, trails.keys.single, x)
        else
          TogetherStep([
            for (final (j, role) in trails.keys.indexed) to(j, role, x),
          ]),
  ];
}

/// The cases of plan effect-looks (at most six scenes).
final _materialCases = <(String, SceneLook, List<TimelineStep>)>[
  (
    'night: flames on a figure and on a spot, with sparks and smoke',
    SceneLook(time: LookIds.night, weather: LookIds.clear),
    [
      _effect('fire',
          target: _owl, settings: const {'sparks': 'on', 'smoke': 'on'}),
      _effect('fire:flames',
          at: const StagePoint(0.4, 0.85), settings: const {'size': 'big'}),
    ]
  ),
  (
    'bursts: fire breath, fire burst, dust, sparks, impacts',
    SceneLook(weather: LookIds.clear),
    _again([
      _effect('fire:breath', target: _fox, settings: const {'to': 'owl'}),
      _effect('fire:burst', at: const StagePoint(0.5, 0.4)),
      _effect('dust', target: _fox),
      _effect('sparks', target: _hedgehog),
      _effect('impact', target: _owl),
      _effect('impact:dust', target: _hedgehog),
    ])
  ),
  (
    'trails of fire and sparks behind two walkers, a column of smoke',
    SceneLook(weather: LookIds.clear),
    [
      _effect('smoke', target: _hedgehog, settings: const {'size': 'big'}),
      ..._trails(const {_fox: 'fire', _owl: 'sparks'}),
    ]
  ),
  (
    'lit paper: leaves, wind, hearts, a figure as confetti',
    SceneLook(weather: LookIds.clear),
    [
      _effect('weather:leaves'),
      _effect('weather:wind'),
      // The effect ids share one particle stream; the custom step plays beside it.
      _effect('magic:hearts', target: _fox),
      _confetti,
    ]
  ),
  (
    'night: fireflies, then rising stars, magic streams',
    SceneLook(time: LookIds.night, weather: LookIds.clear),
    [
      _effect('magic:fireflies', at: const StagePoint(0.5, 0.6)),
      for (var i = 0; i < 4; i++) ...[
        const ParticlesStep(ParticlesKind.magic,
            from: RoleTarget(_owl), to: RoleTarget(_fox)),
        const WaitStep(Duration(milliseconds: 1500)),
        // They share one particle stream: the second half of the measurement is theirs.
        if (i == 1) _effect('magic:rising-stars', target: _hedgehog),
      ],
    ]
  ),
  (
    'cap: fire with sparks and smoke, a fire trail, rain, confetti (300 cap)',
    SceneLook(time: LookIds.night, weather: LookIds.clear),
    [
      _effect('fire',
          target: _hedgehog,
          settings: const {'size': 'big', 'sparks': 'on', 'smoke': 'on'}),
      _effect('weather:rain', strength: 0.9),
      _confetti,
      ..._trails(const {_fox: 'fire'}),
    ]
  ),
];

StagePoint _spot(int i) => StagePoint(0.15 + 0.175 * (i % 5), 0.6);

/// [form] of each of [materials]: the first three on the figures, the rest at their spots.
List<TimelineStep> _forms(String form, List<String> materials) => [
      for (final (i, material) in materials.indexed)
        if (i < 3)
          _effect('$form:$material', target: const [_fox, _owl, _hedgehog][i])
        else
          _effect('$form:$material', at: _spot(i)),
    ];

/// The cases of plan effect-forms, in two shows (at most six scenes each): every cell of the
/// table that is new is in one of them.
final _formCases = <List<(String, SceneLook, List<TimelineStep>)>>[
  [
    (
      'staying: sparks, dust, stars, sparkles',
      SceneLook(weather: LookIds.clear),
      _forms('lasting', const ['sparks', 'dust', 'sparkles', 'stars'])
    ),
    (
      'staying: hearts, paper, leaves',
      SceneLook(weather: LookIds.clear),
      _forms('lasting', const ['hearts', 'paper', 'leaves'])
    ),
    (
      'staying: water, snow, bubbles',
      SceneLook(weather: LookIds.clear),
      _forms('lasting', const ['water', 'snow', 'bubbles'])
    ),
    (
      'bursts again and again: smoke, hearts, stars, sparkles, leaves',
      SceneLook(weather: LookIds.clear),
      _again(_forms(
          'burst', const ['smoke', 'hearts', 'stars', 'sparkles', 'leaves']))
    ),
    (
      'bursts again and again: water, snow, bubbles, paper, sparks',
      SceneLook(weather: LookIds.clear),
      _again(_forms(
          'burst', const ['water', 'snow', 'bubbles', 'paper', 'sparks']))
    ),
    (
      'once again and again: smoke, dust, stars, paper, bubbles',
      SceneLook(weather: LookIds.clear),
      _again(
          _forms('once', const ['smoke', 'dust', 'stars', 'paper', 'bubbles']))
    ),
  ],
  [
    (
      'impacts again and again: fire, hearts, stars, sparkles, leaves',
      SceneLook(weather: LookIds.clear),
      _again(_forms(
          'impact', const ['fire', 'hearts', 'stars', 'sparkles', 'leaves']))
    ),
    (
      'impacts again and again: water, snow, bubbles, dust, sparks',
      SceneLook(weather: LookIds.clear),
      _again(_forms(
          'impact', const ['water', 'snow', 'bubbles', 'dust', 'sparks']))
    ),
    (
      'trails of stars, water and leaves behind three walkers',
      SceneLook(weather: LookIds.clear),
      _trails(const {_fox: 'stars', _owl: 'water', _hedgehog: 'leaves'})
    ),
    (
      'trails of hearts, snow and bubbles behind three walkers',
      SceneLook(weather: LookIds.clear),
      _trails(const {_fox: 'hearts', _owl: 'snow', _hedgehog: 'bubbles'})
    ),
    (
      'cap: fire, sparkles and bubbles that stay, a trail of stars, rain '
          '(300 cap)',
      SceneLook(time: LookIds.night, weather: LookIds.clear),
      [
        _effect('fire', target: _hedgehog, settings: const {'size': 'big'}),
        _effect('lasting:sparkles', target: _owl),
        _effect('lasting:bubbles', at: const StagePoint(0.5, 0.7)),
        _effect('weather:rain', strength: 0.9),
        ..._trails(const {_fox: 'stars'}),
      ]
    ),
  ],
];

/// The fox's cut-out as confetti from the owl: a stream over the whole measurement (the preset
/// `particles.spriteConfetti` is one burst).
final _confetti = ParticlesStep(ParticlesKind.custom,
    from: const RoleTarget(_owl),
    spec: ParticleSpec(
        shape: ParticleShape.sprite,
        sprite: const FigureRef('demo-fox'),
        speed: 260,
        directionDeg: 270,
        rate: 30,
        lifetime: 3,
        spread: 120,
        gravity: 380,
        size: 56,
        spin: 3,
        duration: const Duration(seconds: 7)));

/// The bench's cases: a name, the look, the steps and who stands on stage.
List<(String, SceneLook, List<TimelineStep>, List<Placement>)> _casesOf(
        {required bool round2,
        required bool shadows,
        bool sources = false,
        bool materials = false,
        int? forms}) =>
    sources
        ? _sourceCases
        : shadows
            ? _shadowCases
            : [
                for (final (name, look, steps) in forms != null
                    ? _formCases[forms - 1]
                    : materials
                        ? _materialCases
                        : round2
                            ? _round2Cases
                            : _lightCases)
                  (name, look, steps, _three),
              ];

const _three = [
  Placement(role: _fox, at: StagePoint(0.25, 0.85)),
  Placement(role: _owl, at: StagePoint(0.55, 0.8)),
  Placement(role: _hedgehog, at: StagePoint(0.8, 0.88), facing: Facing.left),
];

ValidScript benchShow(
    {bool round2 = false,
    bool shadows = false,
    bool sources = false,
    bool materials = false,
    int? forms}) {
  final cases = _casesOf(
      round2: round2,
      shadows: shadows,
      sources: sources,
      materials: materials,
      forms: forms);
  final script = StoryScript(
    cast: [
      const CastMember(id: _fox, name: 'Fox', figure: FigureRef('demo-fox')),
      const CastMember(id: _owl, name: 'Owl', figure: FigureRef('demo-owl')),
      const CastMember(
          id: _hedgehog, name: 'Hedgehog', figure: FigureRef('demo-hedgehog')),
      if (shadows || sources) ...const [
        CastMember(id: _tree, name: 'Tree', figure: FigureRef('demo-tree')),
        CastMember(id: _oak, name: 'Oak', figure: FigureRef('demo-oak')),
        CastMember(id: _wolf, name: 'Wolf', figure: FigureRef('demo-fox')),
      ],
    ],
    scenes: [
      for (final (i, (_, look, steps, placements)) in cases.indexed)
        Scene(
          id: 'case$i',
          backdrop: const ImageBackdrop(_meadow),
          look: look,
          onStage: placements,
          timeline: [
            ...steps,
            // Long enough to settle and measure after the steps.
            WaitStep(Duration(
                milliseconds: ((_settle + _measure) * 1000).round() + 300)),
          ],
        ),
    ],
  );
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError([
        for (final i in issues)
          '${i.kind.name} scene ${i.scene} index ${i.index}'
      ].join(', ')),
  };
}

class _LightsBenchState extends State<LightsBench> {
  late final _cases = _casesOf(
      round2: widget.round2,
      shadows: widget.shadows,
      sources: widget.sources,
      materials: widget.materials,
      forms: widget.forms);
  late final (String, String) _names = widget.forms != null
      ? ('forms', 'FORMS_BENCH')
      : widget.materials
          ? ('materials', 'MATERIALS_BENCH')
          : widget.sources
              ? ('sources', 'SOURCES_BENCH')
              : widget.shadows
                  ? ('shadows', 'SHADOWS_BENCH')
                  : widget.round2
                      ? ('effects2', 'EFFECTS2_BENCH')
                      : ('lights', 'LIGHTS_BENCH');
  final _timings = <({int scene, double at, ui.FrameTiming timing})>[];
  final _peaks = <int, int>{};
  final _starts = <int, DateTime>{};
  // ignore: invalid_use_of_visible_for_testing_member
  TheaterProbe? _probe;
  Timer? _poll;
  var _reported = -1;
  final _measured = <BenchCase>[];

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _poll = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _poll?.cancel();
    super.dispose();
  }

  int? get _scene => _probe?.sceneIndex;

  double _since(int scene) =>
      DateTime.now().difference(_starts[scene]!).inMicroseconds / 1e6;

  void _onTimings(List<ui.FrameTiming> timings) {
    final scene = _scene;
    if (scene == null || !_starts.containsKey(scene)) return;
    final at = _since(scene);
    for (final t in timings) {
      _timings.add((scene: scene, at: at, timing: t));
    }
  }

  void _tick() {
    final probe = _probe;
    final scene = _scene;
    if (probe == null || scene == null) return;
    if (!_starts.containsKey(scene)) {
      _starts[scene] = DateTime.now();
      if (scene > 0) _report(scene - 1);
    }
    final at = _since(scene);
    if (at >= _settle && at <= _settle + _measure) {
      _peaks[scene] = math.max(_peaks[scene] ?? 0, probe.lighting.particles);
    }
    if (scene == _cases.length - 1 && at > _settle + _measure + 0.1) {
      _report(scene);
      if (_reported == scene) {
        debugPrint('${_names.$2} done');
        _poll?.cancel();
        if (widget.measured case final measured? when !measured.isCompleted) {
          measured.complete(List.of(_measured));
        }
      }
    }
  }

  static ({double p50, double p90, double max}) _stats(List<double> values) {
    if (values.isEmpty) return (p50: 0, p90: 0, max: 0);
    final sorted = [...values]..sort();
    double at(double q) =>
        sorted[math.min(sorted.length - 1, (q * sorted.length).floor())];
    return (p50: at(0.5), p90: at(0.9), max: sorted.last);
  }

  static double _ms(Duration d) => d.inMicroseconds / 1000;

  void _report(int scene) {
    if (scene <= _reported) return;
    _reported = scene;
    final measured = [
      for (final t in _timings)
        if (t.scene == scene && t.at >= _settle && t.at <= _settle + _measure)
          t.timing,
    ];
    final (lab, tag) = _names;
    _measured.add(benchCaseOfTimings(
        widget.detail == StageDetail.full
            ? lab
            : '$lab (${widget.detail.name})',
        _cases[scene].$1,
        measured));
    List<double> rounded(({double p50, double p90, double max}) s) => [
          for (final v in [s.p50, s.p90, s.max])
            double.parse(v.toStringAsFixed(1))
        ];
    debugPrint('$tag ${jsonEncode({
          'lab': lab,
          'case': _cases[scene].$1,
          'detail': widget.detail.name,
          'frames': measured.length,
          'build':
              rounded(_stats([for (final t in measured) _ms(t.buildDuration)])),
          'raster': rounded(
              _stats([for (final t in measured) _ms(t.rasterDuration)])),
          'particles': _peaks[scene] ?? 0,
        })}');
  }

  // The emulators run with animations off, which the stage reads as reduced motion: the bench
  // measures the moving versions.
  @override
  Widget build(BuildContext context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: false),
        child: TheaterScreen(
          script: benchShow(
              round2: widget.round2,
              shadows: widget.shadows,
              sources: widget.sources,
              materials: widget.materials,
              forms: widget.forms),
          language: 'en-US',
          images: _LitDemoImages(more: widget.sources),
          // Pitch black plays as itself only for older audiences (a child's: a strong night).
          audience: widget.sources ? StoryAudience.adult : StoryAudience.child,
          detail: widget.detail,
          // ignore: invalid_use_of_visible_for_testing_member
          onProbe: (probe) => _probe = probe,
        ),
      );
}

/// The light sources' page (plan light-sources-and-shapes, T5): the demo meadow with a lamp, a
/// candle, a fire, a window, another light, the oak as a moon and the owl as magic, by day, at
/// sunset, by night, in the dark room and in pitch black (each scene a cut, eight seconds); by
/// night a torch on the hedgehog and a cool light at a point, at sunset the time's spot on the
/// fox. For looking by eye; "Measure all" measures the same lights in `LightsBench(sources:
/// true)`.
class SourcesTour extends StatelessWidget {
  const SourcesTour({super.key, this.detail});

  /// The detail level the stage plays at; null = measured.
  final StageDetail? detail;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Light sources')),
        body: MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: false),
          child: TheaterScreen(
            script: sourcesTourShow(),
            language: 'en-US',
            images: const _LitDemoImages(more: true),
            detail: detail,
            // Pitch black plays as itself only for older audiences.
            audience: StoryAudience.adult,
          ),
        ),
      );
}

/// The show of [SourcesTour].
ValidScript sourcesTourShow() {
  const wait = WaitStep(Duration(seconds: 8));
  Scene scene(String id, String time, List<TimelineStep> steps,
          {RoleId? lightOn}) =>
      Scene(
        id: id,
        transition: const Cut(),
        backdrop: const ImageBackdrop(_meadow),
        look: SceneLook(
            time: LookId(time), weather: LookIds.clear, lightOn: lightOn),
        onStage: _three,
        timeline: [...steps, wait],
      );
  final script = StoryScript(
    cast: const [
      CastMember(id: _fox, name: 'Fox', figure: FigureRef('demo-fox')),
      CastMember(id: _owl, name: 'Owl', figure: FigureRef('demo-owl')),
      CastMember(
          id: _hedgehog, name: 'Hedgehog', figure: FigureRef('demo-hedgehog')),
    ],
    scenes: [
      scene('day', 'noon', const []),
      scene('dusk', 'sunset', const [], lightOn: _fox),
      scene('night', 'night', [
        _effect('light:torch', target: _hedgehog),
        _effect('light:cool', at: const StagePoint(0.5, 0.55)),
      ]),
      scene('room', 'darkRoom', const []),
      scene('pitch', 'pitchBlack', [_effect('light:torch', target: _owl)]),
    ],
  );
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError([
        for (final i in issues)
          '${i.kind.name} scene ${i.scene} index ${i.index}'
      ].join(', ')),
  };
}
