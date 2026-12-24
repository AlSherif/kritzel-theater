// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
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
class LightsBench extends StatefulWidget {
  const LightsBench({super.key, this.measured, this.round2 = false});

  /// Set by "Measure all" (plan tablet-effects): completed with the scenes' cases when the
  /// show is measured.
  final Completer<List<BenchCase>>? measured;

  /// Whether it measures the effects of plan effects-round-2.
  final bool round2;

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
/// plate, the oak cut as a moon layer, and the owl as a magic light in changing colours.
class _LitDemoImages implements TheaterImages {
  const _LitDemoImages();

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

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async => [
        ...await _demo.lights(drawing),
        PlateLight(const SpriteBox(0.1, 0.45, 0.16, 0.58), LightWords('lamp')),
        PlateLight(const SpriteBox(0.42, 0.5, 0.5, 0.62),
            LightWords('window', glow: const ['optional'])),
        LayerLight(const FigureRef('demo-oak'), LightWords('moon'),
            x: 0.2, y: 0.32, scale: 0.4),
      ];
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

ValidScript benchShow({bool round2 = false}) {
  final cases = round2 ? _round2Cases : _lightCases;
  final script = StoryScript(
    cast: const [
      CastMember(id: _fox, name: 'Fox', figure: FigureRef('demo-fox')),
      CastMember(id: _owl, name: 'Owl', figure: FigureRef('demo-owl')),
      CastMember(
          id: _hedgehog, name: 'Hedgehog', figure: FigureRef('demo-hedgehog')),
    ],
    scenes: [
      for (final (i, (_, look, steps)) in cases.indexed)
        Scene(
          id: 'case$i',
          backdrop: const ImageBackdrop(_meadow),
          look: look,
          onStage: const [
            Placement(role: _fox, at: StagePoint(0.25, 0.85)),
            Placement(role: _owl, at: StagePoint(0.55, 0.8)),
            Placement(
                role: _hedgehog,
                at: StagePoint(0.8, 0.88),
                facing: Facing.left),
          ],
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
  late final _cases = widget.round2 ? _round2Cases : _lightCases;
  late final _tag = widget.round2 ? 'EFFECTS2_BENCH' : 'LIGHTS_BENCH';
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
        debugPrint('$_tag done');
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
    _measured.add(benchCaseOfTimings(
        widget.round2 ? 'effects2' : 'lights', _cases[scene].$1, measured));
    List<double> rounded(({double p50, double p90, double max}) s) => [
          for (final v in [s.p50, s.p90, s.max])
            double.parse(v.toStringAsFixed(1))
        ];
    debugPrint('$_tag ${jsonEncode({
          'case': _cases[scene].$1,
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
          script: benchShow(round2: widget.round2),
          language: 'en-US',
          images: const _LitDemoImages(),
          // ignore: invalid_use_of_visible_for_testing_member
          onProbe: (probe) => _probe = probe,
        ),
      );
}
