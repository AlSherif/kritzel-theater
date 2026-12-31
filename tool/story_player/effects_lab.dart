// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart' hide Timer;
import 'package:flame/game.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:kritzel_theater/app/demo/crayon.dart' show paintPaper;
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_metadata.dart'
    show measureDrawingInBackground;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_look.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_palette.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/figure_effects.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/stage_effects.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_opening_mask.dart';
import 'package:material_ui/material_ui.dart';

import 'bench_summary.dart';
import 'bundle.dart';

/// Runs the lab by itself: `bench` measures frame times of every effect and the worst
/// combinations and prints `EFFECTS_BENCH {json}` lines; `tour` shows every effect on the demo
/// meadow with the demo fox, pausing at a telling moment with an `EFFECTS_TOUR <name>` line
/// (for screenshots).
const _autoDefine = String.fromEnvironment('EFFECTS_LAB_AUTO');

/// Where the lab's figure stands (its feet, stage units).
final Vector2 _feet =
    Vector2(StageGeometry.width * 0.5, StageGeometry.height * 0.86);

/// The lab's stage: a plate or paper, the effects' back layer, one figure in a
/// [FigureEffectLayer], the effects' front layer.
class EffectsLabGame extends FlameGame {
  EffectsLabGame(this.effects)
      : super(
          camera: CameraComponent.withFixedResolution(
              width: StageGeometry.width, height: StageGeometry.height),
        );

  final StageEffects effects;
  final PositionComponent _backdrop = PositionComponent(priority: 0);
  final PositionComponent _figureHolder = PositionComponent(priority: 2);
  FigureEffectLayer? figure;

  /// The black frame around the picture (plan lights-quick-wins), as on the stage.
  final StageOpeningMask _opening = StageOpeningMask(priority: 10);

  @override
  ui.Color backgroundColor() => const ui.Color(0xFFFBF6EA);

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    effects.back.priority = 1;
    effects.front.priority = 3;
    world.addAll(
        [_backdrop, effects.back, _figureHolder, effects.front, _opening]);
  }

  /// Shows the drawing [bytes] (contained, on paper), or paper with grain for null.
  Future<void> setBackdrop(Uint8List? bytes) async {
    _backdrop.removeAll(_backdrop.children);
    _opening.openings = const [];
    if (bytes == null) {
      final recorder = ui.PictureRecorder();
      paintPaper(ui.Canvas(recorder),
          const ui.Size(StageGeometry.width, StageGeometry.height));
      final image = await recorder
          .endRecording()
          .toImage(StageGeometry.width.toInt(), StageGeometry.height.toInt());
      _backdrop.add(SpriteComponent(
          sprite: Sprite(image),
          size: Vector2(StageGeometry.width, StageGeometry.height)));
      return;
    }
    final image = await decodeImageFromList(bytes);
    final fit = math.min(
        StageGeometry.width / image.width, StageGeometry.height / image.height);
    final size = Vector2(image.width * fit, image.height * fit);
    final at = Vector2((StageGeometry.width - size.x) / 2,
        (StageGeometry.height - size.y) / 2);
    _opening.openings = [ui.Rect.fromLTWH(at.x, at.y, size.x, size.y)];
    _backdrop.add(SpriteComponent(
      sprite: Sprite(image),
      size: size,
      position: at,
    ));
  }

  /// Puts the figure [bytes] on stage (a placeholder box for null), 40 % of the stage high.
  Future<void> setFigure(Uint8List? bytes) async {
    _figureHolder.removeAll(_figureHolder.children);
    final height = StageGeometry.height * 0.4;
    final PositionComponent art;
    Vector2 size;
    if (bytes == null) {
      size = Vector2(height * 0.6, height);
      art = RectangleComponent(
          size: size, paint: ui.Paint()..color = const ui.Color(0xFF8E5BB5));
    } else {
      final image = await decodeImageFromList(bytes);
      size = Vector2(height * image.width / image.height, height);
      art = SpriteComponent(sprite: Sprite(image), size: size);
    }
    art.anchor = Anchor.bottomCenter;
    final layer = FigureEffectLayer(
        artSize: size, position: _feet.clone(), children: [art])
      ..reduceMotion = effects.reduceMotion;
    figure = layer;
    _figureHolder.add(layer);
  }

  /// The figure's bounds at rest (stage units), for a sparkle around it.
  ui.Rect get figureBounds {
    final size = figure?.artSize ?? Vector2(200, 360);
    return ui.Rect.fromLTWH(
            _feet.x - size.x / 2, _feet.y - size.y, size.x, size.y)
        .inflate(40);
  }
}

/// A backdrop choice: paper, a demo drawing, or a bundle plate.
typedef _Backdrop = ({String label, String? demo, String? plate});

/// A figure choice: a demo figure or a bundle cut-out.
typedef _Figure = ({String label, String? demo, String? id});

/// The effects lab (plan effects-spike, T3): pick a plate or paper, a figure, an effect, its
/// intensity, mood, style and palette, play it, repeat it, switch reduced motion; frame times and
/// the particles alive show below the stage. Screenshots for the evaluation come from the demo
/// drawings or paper only.
class EffectsLab extends StatefulWidget {
  const EffectsLab({super.key, this.bundle, this.measured});

  final Bundle? bundle;

  /// Set by "Measure all" (plan tablet-effects): the lab runs its benchmark at once and
  /// completes this with the cases, or with the error that stopped it.
  final Completer<List<BenchCase>>? measured;

  @override
  State<EffectsLab> createState() => _EffectsLabState();
}

class _EffectsLabState extends State<EffectsLab> {
  StageEffects _effects = StageEffects();
  late EffectsLabGame _game = EffectsLabGame(_effects);

  late final List<_Backdrop> _backdrops = [
    (label: 'Demo meadow', demo: 'demo-meadow', plate: null),
    (label: 'Paper', demo: null, plate: null),
    for (final plate in widget.bundle?.plates.keys ?? const <String>[])
      (label: plate.replaceFirst('plate:', ''), demo: null, plate: plate),
  ];
  late final List<_Figure> _figures = [
    (label: 'Demo fox', demo: 'demo-fox', id: null),
    (label: 'Demo owl', demo: 'demo-owl', id: null),
    (label: 'Demo hedgehog', demo: 'demo-hedgehog', id: null),
    for (final id in widget.bundle?.figures ?? const <String>[])
      (label: id, demo: null, id: id),
  ];

  late _Backdrop _backdrop = _backdrops.first;
  late _Figure _figure = _figures.first;
  EffectKind _kind = EffectKind.sparkle;
  EffectStyle _style = EffectStyle.paper;
  EffectMood _mood = EffectMood.cheerful;
  double _intensity = 0.6;
  bool _fromDrawing = true;
  bool _reduceMotion = false;
  bool _newLooks = false;
  bool _onFigure = false;
  bool _repeat = false;
  List<DrawingColour> _colours = const [];
  Timer? _repeatTimer;
  final List<ui.FrameTiming> _timings = [];
  String _status = '';

  bool get _auto => _autoDefine.isNotEmpty || widget.measured != null;

  @override
  void initState() {
    super.initState();
    unawaited(SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]));
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    final setUp = _setUp();
    if (widget.measured case final measured?) {
      unawaited(setUp.catchError((Object e, StackTrace s) {
        if (!measured.isCompleted) measured.completeError(e, s);
      }));
    } else {
      unawaited(setUp);
    }
  }

  Future<void> _setUp() async {
    await _game.loaded;
    await _applyBackdrop();
    await _applyFigure();
    if (widget.measured case final measured?) {
      final cases = await _bench();
      if (!measured.isCompleted) measured.complete(cases);
    } else if (_autoDefine == 'bench') {
      unawaited(_bench());
    } else if (_autoDefine == 'tour') {
      unawaited(_tour());
    }
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _repeatTimer?.cancel();
    // "Measure all" holds landscape for the whole run: a lab disposed after the next one's
    // start must not unlock it.
    if (widget.measured == null) {
      unawaited(SystemChrome.setPreferredOrientations(const []));
    }
    super.dispose();
  }

  void _onTimings(List<ui.FrameTiming> timings) {
    _timings.addAll(timings);
    if (_timings.length > 600) _timings.removeRange(0, _timings.length - 600);
    if (mounted && !_auto) setState(() {});
  }

  Future<Uint8List?> _bytesOfBackdrop() async => switch (_backdrop) {
        (demo: final demo?, plate: _, label: _) =>
          await const DemoImages().drawing(DrawingRef(demo)),
        (plate: final plate?, demo: _, label: _) =>
          widget.bundle!.read(widget.bundle!.plates[plate]!),
        _ => null,
      };

  Future<void> _applyBackdrop() async {
    final bytes = await _bytesOfBackdrop();
    await _game.setBackdrop(bytes);
    // The drawing's main colours: from the bundle for a plate, measured here for a demo drawing
    // (the same `drawings` code).
    final colours = _backdrop.plate != null
        ? widget.bundle!.palette(_backdrop.plate)
        : bytes == null
            ? const <DrawingColour>[]
            : [
                for (final c
                    in (await measureDrawingInBackground(bytes)).colours)
                  (argb: c.argb, share: c.share),
              ];
    if (mounted) setState(() => _colours = colours);
  }

  Future<void> _applyFigure() async {
    final bytes = switch (_figure) {
      (demo: final demo?, id: _, label: _) =>
        (await const DemoImages().figure(FigureRef(demo)))?.bytes,
      (id: final id?, demo: _, label: _) =>
        (await widget.bundle!.images.figure(FigureRef(id)))?.bytes,
      _ => null,
    };
    await _game.setFigure(bytes);
  }

  EffectLook _look(EffectKind kind,
          {EffectStyle? style, double? intensity, Duration? duration}) =>
      EffectLook(
        kind: kind,
        intensity: intensity ?? _intensity,
        mood: _mood,
        style: style ?? _style,
        duration: duration,
        palette: effectPalette(kind, _fromDrawing ? _colours : const [],
            mood: _mood),
      );

  void _play([EffectKind? which, EffectStyle? style, double? intensity]) {
    final kind = which ?? _kind;
    final look = _look(kind, style: style, intensity: intensity);
    if (kind.isFigure) {
      unawaited(_game.figure?.play(look));
    } else {
      _effects.play(look,
          area: kind == EffectKind.sparkle && _onFigure
              ? _game.figureBounds
              : null);
    }
  }

  void _stopAll() {
    _effects.stopAll();
    unawaited(_game.figure?.reset());
  }

  void _setRepeat(bool on) {
    _repeatTimer?.cancel();
    _repeatTimer = on
        ? Timer.periodic(const Duration(milliseconds: 3500), (_) {
            if (_kind.isFigure || _kind == EffectKind.sparkle) _play();
          })
        : null;
    setState(() => _repeat = on);
  }

  void _setReduceMotion(bool on) {
    _effects.reduceMotion = on;
    _game.figure?.reduceMotion = on;
    setState(() => _reduceMotion = on);
  }

  /// Plays today's looks or the new ones (plan effect-looks): a new stage, since the effects
  /// read their looks when they are made.
  Future<void> _setNewLooks(bool on) async {
    final effects = StageEffects(newLooks: on)..reduceMotion = _reduceMotion;
    setState(() {
      _newLooks = on;
      _effects = effects;
      _game = EffectsLabGame(effects);
    });
    await _game.loaded;
    await _applyBackdrop();
    await _applyFigure();
  }

  /// The median, 90th percentile and worst of [values] (milliseconds).
  static ({double p50, double p90, double max}) _stats(List<double> values) {
    if (values.isEmpty) return (p50: 0, p90: 0, max: 0);
    final sorted = [...values]..sort();
    double at(double q) =>
        sorted[math.min(sorted.length - 1, (q * sorted.length).floor())];
    return (p50: at(0.5), p90: at(0.9), max: sorted.last);
  }

  static double _ms(Duration d) => d.inMicroseconds / 1000;

  String get _frameLine {
    final recent = _timings.length > 120
        ? _timings.sublist(_timings.length - 120)
        : _timings;
    final build = _stats([for (final t in recent) _ms(t.buildDuration)]);
    final raster = _stats([for (final t in recent) _ms(t.rasterDuration)]);
    return 'build p50 ${build.p50.toStringAsFixed(1)} / p90 ${build.p90.toStringAsFixed(1)} ms · '
        'raster p50 ${raster.p50.toStringAsFixed(1)} / p90 ${raster.p90.toStringAsFixed(1)} ms · '
        'particles ${_effects.particles}';
  }

  Future<void> _wait(double seconds) =>
      Future<void>.delayed(Duration(milliseconds: (seconds * 1000).round()));

  /// Measures every effect alone (intensity 1) and the worst combinations, 4 s each after 1 s
  /// to settle, and prints one `EFFECTS_BENCH` line per case; returns the cases for "Measure
  /// all".
  Future<List<BenchCase>> _bench() async {
    final measured = <BenchCase>[];
    await _wait(2);
    final cases = <String, List<(EffectKind, EffectStyle)>>{
      'idle': [],
      // Since plan weather-renderers the sparkle, rain, snow and clouds draw as light in both
      // styles: one case each, renamed (the old paper / crayon numbers stay in the evaluation).
      for (final kind in [
        EffectKind.sparkle,
        EffectKind.rain,
        EffectKind.snow,
        EffectKind.clouds,
      ])
        '${kind.name} (light)': [(kind, EffectStyle.paper)],
      for (final kind in [
        EffectKind.wind,
        EffectKind.night,
        EffectKind.light,
        EffectKind.day,
      ]) ...{
        '${kind.name} paper': [(kind, EffectStyle.paper)],
        '${kind.name} crayon': [(kind, EffectStyle.crayon)],
      },
      'worst: lit rain + night + hop': [
        (EffectKind.rain, EffectStyle.paper),
        (EffectKind.night, EffectStyle.paper),
        (EffectKind.hop, EffectStyle.paper),
      ],
      'worst shader: lit rain + night (shader) + hop': [
        (EffectKind.rain, EffectStyle.crayon),
        (EffectKind.night, EffectStyle.crayon),
        (EffectKind.hop, EffectStyle.paper),
      ],
      'cap: lit rain + lit snow + wind + sky band + lit sparkle + lamp (shader) + hop':
          [
        (EffectKind.rain, EffectStyle.paper),
        (EffectKind.snow, EffectStyle.paper),
        (EffectKind.wind, EffectStyle.paper),
        (EffectKind.clouds, EffectStyle.paper),
        (EffectKind.sparkle, EffectStyle.paper),
        (EffectKind.light, EffectStyle.crayon),
        (EffectKind.hop, EffectStyle.paper),
      ],
    };
    for (final MapEntry(key: name, value: plays) in cases.entries) {
      if (!mounted) break; // closed while measuring
      _stopAll();
      await _wait(2);
      void playAll() {
        for (final (kind, style) in plays) {
          _play(kind, style, 1);
        }
      }

      playAll();
      await _wait(1);
      _timings.clear();
      var peak = _effects.particles;
      for (var i = 0; i < 8; i++) {
        await _wait(0.5);
        peak = math.max(peak, _effects.particles);
        // Bursts and figure effects again, so they keep running while measured.
        if (i.isOdd) {
          for (final (kind, style) in plays) {
            if (kind.isFigure || kind == EffectKind.sparkle) {
              _play(kind, style, 1);
            }
          }
        }
      }
      final build = _stats([for (final t in _timings) _ms(t.buildDuration)]);
      final raster = _stats([for (final t in _timings) _ms(t.rasterDuration)]);
      final total = _stats([for (final t in _timings) _ms(t.totalSpan)]);
      measured.add(benchCaseOfTimings('effects', name, _timings));
      // ignore: avoid_print
      print('EFFECTS_BENCH ${jsonEncode({
            'case': name,
            'frames': _timings.length,
            'peakParticles': peak,
            'build': [build.p50, build.p90, build.max],
            'raster': [raster.p50, raster.p90, raster.max],
            'total': [total.p50, total.p90, total.max],
          })}');
    }
    // ignore: avoid_print
    print('EFFECTS_BENCH done');
    return measured;
  }

  /// Shows every effect, pausing the stage at a telling moment for a screenshot.
  Future<void> _tour() async {
    await _wait(2);
    Future<void> hold(String name) async {
      _game.pauseEngine();
      // ignore: avoid_print
      print('EFFECTS_TOUR $name');
      await _wait(2.5);
      _game.resumeEngine();
    }

    for (final style in EffectStyle.values) {
      for (final kind in [
        EffectKind.sparkle,
        EffectKind.night,
        EffectKind.light,
        EffectKind.day,
        EffectKind.rain,
        EffectKind.wind,
        EffectKind.clouds,
        EffectKind.snow,
      ]) {
        _stopAll();
        await _wait(1.8);
        _play(kind, style, 0.8);
        await _wait(kind == EffectKind.sparkle ? 0.7 : 2.4);
        await hold('${kind.name}-${style.name}');
      }
    }
    _stopAll();
    await _wait(1.8);
    for (final kind in EffectKind.values.where((k) => k.isFigure)) {
      unawaited(_game.figure?.reset(seconds: 0.01));
      await _wait(0.3);
      final look = _look(kind, intensity: 0.8);
      unawaited(_game.figure?.play(look));
      final seconds = FigureEffectLayer.secondsOf(look);
      await _wait(kind.keepsPose ? seconds + 0.2 : seconds * 0.4);
      await hold('figure-${kind.name}');
      await _wait(kind.keepsPose ? 0.1 : seconds);
    }
    unawaited(_game.figure?.reset(seconds: 0.01));
    // Moods and reduced motion on the night and a sparkle on the figure.
    for (final mood in EffectMood.values) {
      _stopAll();
      await _wait(1.8);
      _mood = mood;
      _play(EffectKind.night, EffectStyle.paper, 0.8);
      await _wait(2.4);
      await hold('night-mood-${mood.name}');
    }
    _mood = EffectMood.cheerful;
    _stopAll();
    await _wait(1.8);
    _onFigure = true;
    _play(EffectKind.sparkle, EffectStyle.paper, 0.8);
    await _wait(0.7);
    await hold('sparkle-on-figure');
    _onFigure = false;
    _stopAll();
    await _wait(1.8);
    _setReduceMotion(true);
    _play(EffectKind.snow, EffectStyle.paper, 0.8);
    await _wait(1.5);
    await hold('snow-reduced-motion');
    // ignore: avoid_print
    print('EFFECTS_TOUR done');
  }

  @override
  Widget build(BuildContext context) {
    final stage = LayoutBuilder(builder: (context, constraints) {
      final box = StageGeometry.stageBox(constraints.biggest);
      return Stack(children: [
        Positioned.fromRect(
            rect: box,
            child: ClipRect(
                key: const ValueKey('labStage'),
                child: GameWidget(key: ObjectKey(_game), game: _game))),
      ]);
    });
    if (_auto) {
      return Scaffold(backgroundColor: const Color(0xFF000000), body: stage);
    }
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: SafeArea(
        child: Row(children: [
          Expanded(
            child: Column(children: [
              Expanded(child: stage),
              Padding(
                padding: const EdgeInsets.all(4),
                child: Text('$_frameLine $_status',
                    key: const ValueKey('labFrames'),
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 12)),
              ),
            ]),
          ),
          SizedBox(
            width: 320,
            child: Material(child: _controls(context)),
          ),
        ]),
      ),
    );
  }

  Widget _controls(BuildContext context) => ListView(
        padding: const EdgeInsets.all(8),
        children: [
          Row(children: [
            IconButton(
                key: const ValueKey('labBack'),
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back)),
            const Text('Effects lab', style: TextStyle(fontSize: 18)),
          ]),
          DropdownButton<_Backdrop>(
            key: const ValueKey('labBackdrop'),
            isExpanded: true,
            value: _backdrop,
            items: [
              for (final b in _backdrops)
                DropdownMenuItem(value: b, child: Text(b.label)),
            ],
            onChanged: (b) {
              setState(() => _backdrop = b!);
              unawaited(_applyBackdrop());
            },
          ),
          DropdownButton<_Figure>(
            key: const ValueKey('labFigure'),
            isExpanded: true,
            value: _figure,
            items: [
              for (final f in _figures)
                DropdownMenuItem(value: f, child: Text(f.label)),
            ],
            onChanged: (f) {
              setState(() => _figure = f!);
              unawaited(_applyFigure());
            },
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (final kind in EffectKind.values)
              ChoiceChip(
                key: ValueKey('labKind-${kind.name}'),
                label: Text(kind.name),
                selected: _kind == kind,
                onSelected: (_) => setState(() => _kind = kind),
              ),
          ]),
          SwitchListTile(
            key: const ValueKey('labOnFigure'),
            dense: true,
            title: const Text('Sparkle around the figure'),
            value: _onFigure,
            onChanged: (v) => setState(() => _onFigure = v),
          ),
          SegmentedButton<EffectStyle>(
            key: const ValueKey('labStyle'),
            segments: const [
              ButtonSegment(value: EffectStyle.paper, label: Text('Paper')),
              ButtonSegment(value: EffectStyle.crayon, label: Text('Crayon')),
            ],
            selected: {_style},
            onSelectionChanged: (s) => setState(() => _style = s.single),
          ),
          Row(children: [
            const Text('Intensity'),
            Expanded(
              child: Slider(
                key: const ValueKey('labIntensity'),
                value: _intensity,
                divisions: 10,
                label: _intensity.toStringAsFixed(1),
                onChanged: (v) => setState(() => _intensity = v),
              ),
            ),
          ]),
          DropdownButton<EffectMood>(
            key: const ValueKey('labMood'),
            isExpanded: true,
            value: _mood,
            items: [
              for (final m in EffectMood.values)
                DropdownMenuItem(value: m, child: Text('Mood: ${m.name}')),
            ],
            onChanged: (m) => setState(() => _mood = m!),
          ),
          SwitchListTile(
            key: const ValueKey('labFromDrawing'),
            dense: true,
            title: Text(_colours.isEmpty
                ? 'Colours from the drawing (none: paper)'
                : 'Colours from the drawing'),
            subtitle: Wrap(spacing: 2, children: [
              for (final c in effectPalette(
                  _kind, _fromDrawing ? _colours : const [],
                  mood: _mood))
                Container(width: 18, height: 18, color: Color(c)),
            ]),
            value: _fromDrawing,
            onChanged: (v) => setState(() => _fromDrawing = v),
          ),
          SwitchListTile(
            key: const ValueKey('labNewLooks'),
            dense: true,
            title: const Text('New looks (lit paper)'),
            value: _newLooks,
            onChanged: (on) => unawaited(_setNewLooks(on)),
          ),
          SwitchListTile(
            key: const ValueKey('labReduceMotion'),
            dense: true,
            title: const Text('Reduced motion'),
            value: _reduceMotion,
            onChanged: _setReduceMotion,
          ),
          SwitchListTile(
            key: const ValueKey('labRepeat'),
            dense: true,
            title: const Text('Repeat one-shots'),
            value: _repeat,
            onChanged: _setRepeat,
          ),
          Wrap(spacing: 8, children: [
            FilledButton.icon(
              key: const ValueKey('labPlay'),
              onPressed: _play,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Play'),
            ),
            OutlinedButton.icon(
              key: const ValueKey('labStop'),
              onPressed: _stopAll,
              icon: const Icon(Icons.stop),
              label: const Text('Stop all'),
            ),
            OutlinedButton(
              key: const ValueKey('labBench'),
              onPressed: () async {
                setState(() => _status = '· measuring (see the log)');
                await _bench();
                if (mounted) setState(() => _status = '');
              },
              child: const Text('Measure'),
            ),
          ]),
        ],
      );
}
