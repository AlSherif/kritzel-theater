// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart' hide Timer;
import 'package:flame/game.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:kritzel_theater/app/demo/crayon.dart' show paintPaper;
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_metadata.dart'
    show measureDrawingInBackground;
import 'package:kritzel_theater/features/stories/stories.dart'
    hide ParticleSource, ParticleSpec, WashBlend, WashMotion, WashRegion;
import 'package:kritzel_theater/features/theater/effects/domain/effect_look.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_palette.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_variants.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/look_grade.dart';
import 'package:kritzel_theater/features/theater/effects/domain/look_style.dart';
import 'package:kritzel_theater/features/theater/effects/domain/scene_time.dart';
import 'package:kritzel_theater/features/theater/effects/domain/toolkit.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/colour_wash.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/directed_light.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/light_glow.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/magic_glow.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_effects.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_grade.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/variant_recipes.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/weather_extras.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart'
    show lookFileNames;
import 'package:kritzel_theater/features/theater/looks/domain/look_values.dart';
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';

import 'bench_summary.dart';
import 'lighting_lab.dart' show LightingLabGame;

/// `bench` measures frame times (`LOOKS_BENCH {json}` lines); `tour` shows every look and
/// writes a picture of each (`LOOKS_TOUR` lines); `answers` plays the stored AI answer of
/// LOOKS_ANSWER scene by scene and writes a picture of each.
const _autoDefine = String.fromEnvironment('LOOKS_LAB_AUTO');

/// A folder with look definitions to read instead of the bundled ones (edit the JSON on
/// the host and reopen the lab on a simulator).
const _looksDirDefine = String.fromEnvironment('LOOKS_DIR');

/// The test photos' sheets (as the lighting lab: `build/eval/lighting`).
const _sheetsDefine = String.fromEnvironment('LIGHTING_DIR');

/// Where the tour writes its pictures.
const _shotsDefine = String.fromEnvironment('LOOKS_SHOTS');

/// Only these tour parts (comma-separated prefixes).
const _onlyDefine = String.fromEnvironment('LOOKS_TOUR_ONLY');

/// A stored answer of the toolkit eval (test/eval/looks/), played by `answers`.
const _answerDefine = String.fromEnvironment('LOOKS_ANSWER');

/// A light source of a sheet: its kind (null for an optional one), its box (0..1).
typedef _Source = ({LightSourceKind? kind, String name, ui.Rect box});

typedef _Backdrop = ({String label, String? demo, String? sheet});

const _figureIds = ['demo-fox', 'demo-owl', 'demo-hedgehog'];

/// A toolkit use in the lab: a preset id, or the AI's own wash or particles, with its targets
/// (figure indexes: 0 fox, 1 owl, 2 hedgehog; -1 the first light source).
typedef _ToolUse = ({
  ColourWashSpec? wash,
  ParticleSpec? particles,
  int? at,
  int? to,
  String label,
});

/// The looks lab (plan looks-spike, T4): every look of round 2 from the theater's definitions
/// (`assets/theater/looks/*.json`, since plan scene-looks) on the demo meadow, paper or the test photos' sheets, with
/// the three demo figures: the time of day and the night's strength, the season, the weather,
/// the mood look, the effect variants, the glows, the rainbow, a magic glow, optional lights and
/// the toolkit's colour wash and particles; frame times under the stage.
class LooksLab extends StatefulWidget {
  const LooksLab({super.key, this.measured});

  /// Set by "Measure all" (plan tablet-effects): the lab runs its benchmark at once and
  /// completes this with the cases, or with the error that stopped it.
  final Completer<List<BenchCase>>? measured;

  @override
  State<LooksLab> createState() => _LooksLabState();
}

class _LooksLabState extends State<LooksLab> {
  final ParticleBudget _budget = ParticleBudget();
  late final StageEffects _effects = StageEffects(budget: _budget);
  late final LightingLabGame _game = LightingLabGame(_effects);
  LookCatalog _lib = LookCatalog.empty();
  final List<ui.Image> _figureImages = [];

  List<_Backdrop> _backdrops = const [
    (label: 'Demo meadow', demo: 'demo-meadow', sheet: null),
    (label: 'Paper', demo: null, sheet: null),
  ];
  Map<String, List<_Source>> _sheetLights = const {};
  Directory? _sheetDir;
  late _Backdrop _backdrop = _backdrops.first;
  List<DrawingColour> _colours = const [];

  // The scene's look.
  EffectStyle _style = EffectStyle.paper;
  LightStrength _strength = LightStrength.normal;
  String _time = 'day';
  NightStrength _night = NightStrength.normal;
  String _season = 'none';
  String _weather = 'clear';
  String _mood = 'cheerful';
  final Map<String, String> _variants = {};
  bool _looksOn = true;
  bool _glowsOn = true;
  bool _rainbow = false;
  int? _magicOn; // a figure index
  String _magicHint = 'glow.golden';
  bool _optionalLights = false;
  int? _moonOn = 1; // where the moonlight falls (a figure index)
  int? _sunOn; // where the low evening sun falls (null: across the stage)
  String? _washPreset;
  final List<_ToolUse> _tools = [];
  String _particlesPreset = 'particles.hearts';
  bool _reduceMotion = false;

  final List<Component> _lights = [];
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

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    // "Measure all" holds landscape for the whole run: a lab disposed after the next one's
    // start must not unlock it.
    if (widget.measured == null) {
      unawaited(SystemChrome.setPreferredOrientations(const []));
    }
    for (final i in _figureImages) {
      i.dispose();
    }
    super.dispose();
  }

  void _onTimings(List<ui.FrameTiming> timings) {
    _timings.addAll(timings);
    if (_timings.length > 600) _timings.removeRange(0, _timings.length - 600);
    if (mounted && !_auto) setState(() {});
  }

  Future<void> _setUp() async {
    _lib = await loadLookCatalog([BundledLookSource()]);
    if (_looksDirDefine.isNotEmpty) {
      _lib = lookCatalogOf({
        for (final f in lookFileNames)
          if (File('$_looksDirDefine/$f').existsSync())
            f: File('$_looksDirDefine/$f').readAsStringSync(),
      });
    }
    for (final note in _lib.notes) {
      // ignore: avoid_print
      print('LOOKS_NOTE $note');
    }
    await _game.loaded;
    final dpr = ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
    _effects
      ..program = await loadLightShader()
      ..devicePixelRatio = dpr;
    _game.grade
      ..program = await loadGradeShader()
      ..devicePixelRatio = dpr;
    for (final id in _figureIds) {
      final data = await const DemoImages().figure(FigureRef(id));
      if (data != null) {
        _figureImages.add(await decodeImageFromList(data.bytes));
      }
    }
    await _loadSheets();
    await _applyBackdrop();
    if (widget.measured case final measured?) {
      final cases = await _bench();
      if (!measured.isCompleted) measured.complete(cases);
      return;
    }
    switch (_autoDefine) {
      case 'bench':
        unawaited(_bench());
      case 'tour':
        unawaited(_tour());
      case 'answers':
        unawaited(_answers());
    }
  }

  Future<void> _loadSheets() async {
    final dir = _sheetsDefine.isNotEmpty
        ? Directory(_sheetsDefine)
        : Directory(
            '${(await getApplicationDocumentsDirectory()).path}/lighting');
    final file = File('${dir.path}/lights.json');
    if (!file.existsSync()) return;
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    ui.Rect rect(List<Object?> b) => ui.Rect.fromLTRB(
        (b[0]! as num).toDouble(),
        (b[1]! as num).toDouble(),
        (b[2]! as num).toDouble(),
        (b[3]! as num).toDouble());
    final lights = <String, List<_Source>>{};
    for (final MapEntry(:key, :value)
        in (json['photos'] as Map<String, dynamic>).entries) {
      final photo = value as Map<String, dynamic>;
      lights[key] = [
        for (final l in (photo['lights'] as List? ?? const []))
          (
            kind: switch ((l as Map<String, dynamic>)['kind'] as String) {
              'other_light' => LightSourceKind.otherLight,
              final k => LightSourceKind.values.byName(k),
            },
            name: l['name'] as String? ?? '',
            box: rect(l['box'] as List),
          ),
        for (final l in (photo['optional'] as List? ?? const []))
          (
            kind: null,
            name: (l as Map<String, dynamic>)['name'] as String? ?? '',
            box: rect(l['box'] as List),
          ),
      ];
    }
    setState(() {
      _sheetDir = dir;
      _sheetLights = lights;
      _backdrops = [
        ..._backdrops,
        for (final name in lights.keys)
          if (File('${dir.path}/sheets/$name.jpg').existsSync())
            (label: name, demo: null, sheet: name),
      ];
    });
  }

  List<_Source> get _allSources => switch (_backdrop) {
        (demo: 'demo-meadow', sheet: _, label: _) => [
            (
              kind: LightSourceKind.sun,
              name: 'drawn sun',
              box: const ui.Rect.fromLTRB(0.737, 0.01, 0.95, 0.39),
            ),
          ],
        (sheet: final sheet?, demo: _, label: _) =>
          _sheetLights[sheet] ?? const [],
        _ => const [],
      };

  List<_Source> get _sources => [
        for (final s in _allSources)
          if (s.kind != null) s
      ];

  List<_Source> get _optional => [
        for (final s in _allSources)
          if (s.kind == null && s.name.contains('window')) s
      ];

  Future<ui.Image> _backdropImage(_Backdrop b) async {
    final Uint8List? bytes = switch (b) {
      (demo: final demo?, sheet: _, label: _) =>
        await const DemoImages().drawing(DrawingRef(demo)),
      (sheet: final sheet?, demo: _, label: _) =>
        File('${_sheetDir!.path}/sheets/$sheet.jpg').readAsBytesSync(),
      _ => null,
    };
    if (bytes != null) {
      final measured = await measureDrawingInBackground(bytes);
      _colours = [
        for (final c in measured.colours) (argb: c.argb, share: c.share),
      ];
      return decodeImageFromList(bytes);
    }
    _colours = const [];
    final recorder = ui.PictureRecorder();
    paintPaper(ui.Canvas(recorder),
        const ui.Size(StageGeometry.width, StageGeometry.height));
    return recorder
        .endRecording()
        .toImage(StageGeometry.width.toInt(), StageGeometry.height.toInt());
  }

  Future<void> _applyBackdrop() async {
    _game.setBackdrop(await _backdropImage(_backdrop));
    _apply();
    if (mounted) setState(() {});
  }

  Future<void> _setBackdrop(String label) async {
    final b = _backdrops.where((b) => b.label == label).firstOrNull;
    if (b == null) return;
    _backdrop = b;
    await _applyBackdrop();
  }

  // --- The scene's look ---------------------------------------------------------------------

  TimeValues get _timeDef => _lib.time(_time);
  bool get _isNight => _timeDef.time?.isNight ?? _timeDef.look.night >= 0.5;
  SkyTime get _sky =>
      _timeDef.time?.sky ?? (_isNight ? SkyTime.night : SkyTime.day);
  StyleValues get _moodDef => _lib.mood(_mood);
  StyleValues get _seasonDef => _lib.season(_season);
  WeatherValues get _weatherDef => _lib.weather(_weather, night: _isNight);

  /// Whether the scene's grades play: off for `neutral` weather (exactly as drawn) and for the
  /// family setting "Looks: off" (the time of day stays).
  bool get _graded => _looksOn && !_weatherDef.neutral;

  /// The variant the scene plays for [renderer].
  String _variant(String renderer) => variantFor(renderer,
      chosen: _variants[renderer],
      mood: _graded ? _moodDef.style : LookStyle.none,
      season: _graded ? _seasonDef.style : LookStyle.none,
      weather: _weatherDef.variants,
      fallback: _lib.defaultVariant(renderer));

  LookDefinition? _variantDef(String renderer) =>
      _lib.variant(renderer, _variant(renderer));

  /// The glows' scale of the season and the mood look.
  GlowScale get _glowScale => _graded
      ? _seasonDef.style.glow.then(_moodDef.style.glow)
      : GlowScale.none;

  /// The particles' factor of the season and the mood look.
  double get _particleFactor =>
      _graded ? _seasonDef.style.particles * _moodDef.style.particles : 1;

  int get _nightColour =>
      _timeDef.look.nightColour ??
      effectPalette(EffectKind.night, _colours, mood: _moodDef.motion).first;

  /// The scene's sky bodies: the time's, the picked stars, sun and moon variants', the mood
  /// look's last (the boring look's small drooping sun wins).
  SkyBodiesLook get _bodies => skyBodiesOf([
        _timeDef.bodies,
        if (_graded) _seasonDef.bodies,
        bodiesOf(_variantDef('stars')),
        bodiesOf(_variantDef('sun')),
        bodiesOf(_variantDef('moon')),
        if (_graded) _moodDef.bodies,
      ]);

  /// Rebuilds every look: the grade, the glows, the corner sky, the time's light, the fog and
  /// shimmer, the falling weather, the rainbow, the magic glow, the optional lights and the
  /// toolkit.
  void _apply() {
    for (final c in _lights) {
      switch (c) {
        case LightGlow():
          c.stop();
        case CornerSky():
          c.stop();
        case PaperFog():
          c.stop();
        case GoldenShimmer():
          c.stop();
        case PaperRainbow():
          c.stop();
        case MagicGlow():
          c.stop();
        case ColourWash():
          c.stop();
        case DirectedLight():
          c.stop();
        default:
          c.removeFromParent();
      }
    }
    _lights.clear();
    final time = _timeDef.look;
    final weather = _weatherDef;
    final mood = _moodDef;
    final darkness = (sceneDarkness(time, _night,
                moodDarken: _graded ? mood.motion.darken : 0) *
            (1 + (_graded ? mood.style.nightDarken : 0)))
        .clamp(0.0, maxNightDarkness);
    final grade = LookGrade.combine([
      time.grade,
      if (_graded) _seasonDef.style.grade,
      if (_graded) weather.grade,
      if (_graded) mood.style.grade,
    ]).atNight(darkness);
    _game.grade
      ..nightColour = nightTone(_nightColour, _night)
      ..darknessTarget = darkness
      ..curve = 0.7
      ..hatch = _style == EffectStyle.crayon ? 1 : 0
      ..stageLevelTarget = grade.level
      ..saturationTarget = grade.saturation
      ..contrastTarget = grade.contrast
      ..tint = grade.tint
      ..tintTarget = grade.tintAmount
      ..look = grade
      ..sky = time.sky
      ..shadeTarget = null;
    final pools = <LightPool>[];
    final glowScale = _glowScale;
    final weatherGlow = _graded ? weather.glow : 1.0;
    final sources = _sources;
    final bodiesNow = _bodies;
    ui.Offset? drawnSun, drawnMoon;
    if (_glowsOn) {
      for (final (i, s) in sources.indexed) {
        final box = _game.onStage(s.box);
        if (s.kind == LightSourceKind.sun) drawnSun = box.center;
        if (s.kind == LightSourceKind.moon) drawnMoon = box.center;
        final base = glowFor(s.kind!,
            strength: _strength, mood: mood.motion, time: _sky);
        var look = scaledGlow(
            base,
            glowScale.then(GlowScale(
                strength: timeGlow(time, s.kind!) * math.min(1, weatherGlow))));
        // A drawn sun takes the sun variant's rays, droop and glow too (the lame sun's five
        // drooping rays are the joke on a drawn sun as much as on the corner one).
        if (s.kind == LightSourceKind.sun) look = _sunGlow(look, bodiesNow);
        final glow = LightGlow(
            look: look,
            box: box,
            style: _style,
            reduceMotion: _reduceMotion,
            seed: i);
        _add(_game.glows, glow);
        // A drawn sun at night glows a little but lights no pool (it would keep the night's
        // brightest corner lit).
        if (look.kind != LightSourceKind.star &&
            !(_isNight && look.kind == LightSourceKind.sun) &&
            look.strength > 0.05) {
          pools.add((
            at: box.center,
            radius:
                math.max(box.width, box.height) / 2 * (1 + look.reach) * 0.9,
            strength: math.min(0.9, look.strength * 1.1),
          ));
        }
      }
    }
    // The low sun of a dusk and the corner sky.
    final low = lowSunAt(time,
        drawnSun: drawnSun == null
            ? null
            : (
                x: drawnSun.dx / StageGeometry.width,
                y: drawnSun.dy / StageGeometry.height
              ));
    final bodies = bodiesNow;
    final wantsCorner = _isNight ? time.cornerMoon : time.cornerSun;
    CornerSky? corner;
    if (wantsCorner) {
      final sky = cornerSky(
        time: _sky,
        drawn: {for (final s in sources) s.kind!},
        strength: _strength,
        busyLeft:
            sources.any((s) => s.box.center.dx < 0.25 && s.box.center.dy < 0.3),
        busyRight:
            sources.any((s) => s.box.center.dx > 0.75 && s.box.center.dy < 0.3),
      );
      corner = CornerSky(
        time: _sky,
        sky: (
          sun: sky.sun,
          moon: sky.moon,
          stars: (sky.stars * weather.stars * bodies.starCount).round(),
          right: sky.right,
        ),
        strength: _strength,
        style: _style,
        mood: mood.motion,
        reduceMotion: _reduceMotion,
        bodies: bodies,
        glowScale: glowScale,
        glowFactor: (sky.sun ? time.sun : time.moon) * math.min(1, weatherGlow),
        bodyPosition: sky.sun && low != null && drawnSun == null
            ? ui.Offset(
                low.x * StageGeometry.width, low.y * StageGeometry.height)
            : null,
      );
      _add(_game.glows, corner);
      if (sky.moon) {
        pools.add((
          at: corner.bodyAt,
          radius: 160 * bodies.moonScale,
          strength: math.min(0.9, 0.6 * time.moon * weatherGlow),
        ));
      }
    }
    // The time's directed light: the low sun across the stage, or the moonlight on a target.
    final light = time.light;
    if (light.shines && _game.figureBoxes.length == 3) {
      final ui.Offset? from;
      final ui.Rect target;
      if (light.side == TimeLightSide.moon) {
        from = drawnMoon ?? corner?.bodyAt;
        target = _game.figureBoxes[_moonOn ?? 1];
      } else {
        from = low == null
            ? null
            : ui.Offset(
                low.x * StageGeometry.width, low.y * StageGeometry.height);
        // Onto the figure the writer named, else across the stage onto the one farthest
        // from the sun.
        final boxes = _game.figureBoxes;
        final far = from == null || from.dx < StageGeometry.width / 2
            ? boxes.length - 1
            : 0;
        target = boxes[_sunOn ?? far];
      }
      if (from != null &&
          (light.side != TimeLightSide.moon || _moonOn != null)) {
        final strength = light.strength * math.min(1, weatherGlow);
        _add(
            _game.glows,
            DirectedLight(
                origin: from,
                target: target,
                colour: light.colour,
                spreadDeg: light.spreadDeg,
                strength: strength > 0.6
                    ? LightStrength.strong
                    : strength > 0.35
                        ? LightStrength.normal
                        : LightStrength.soft,
                style: _style,
                reduceMotion: _reduceMotion));
        pools.add((
          at: target.center,
          radius: target.height * 0.8,
          strength: light.pool * math.min(1, weatherGlow),
        ));
      }
    }
    // Optional lights (the kitchen's window) only when the writer says so.
    if (_optionalLights) {
      for (final (i, s) in _optional.indexed) {
        final box = _game.onStage(s.box);
        final look = scaledGlow(
            glowFor(LightSourceKind.window,
                strength: _strength, mood: mood.motion, time: SkyTime.night),
            glowScale);
        _add(
            _game.glows,
            LightGlow(
                look: look,
                box: box,
                style: _style,
                reduceMotion: _reduceMotion,
                seed: 20 + i));
        if (_isNight) {
          pools.add((at: box.center, radius: box.longestSide, strength: 0.6));
        }
      }
    }
    _game.grade.pools = pools.take(3).toList();
    // Fog and shimmer of the weather.
    if (_graded && weather.fog > 0) {
      final back = PaperFog(
          amount: weather.fog,
          style: _style,
          reduceMotion: _reduceMotion,
          seed: 3);
      final front = PaperFog(
          amount: weather.fog,
          colour: _isNight ? 0xFF7D879C : 0xFFE4E7EB,
          style: _style,
          front: true,
          reduceMotion: _reduceMotion,
          seed: 5);
      _add(_game.extras, back);
      _add(_game.glows, front);
    }
    if (_graded && weather.shimmer > 0) {
      _add(
          _game.glows,
          GoldenShimmer(
              amount: weather.shimmer *
                  (0.6 + 0.5 * _strength.value) *
                  math.min(1, _particleFactor),
              style: _style,
              reduceMotion: _reduceMotion));
    }
    if (_rainbow) {
      _add(
          _game.extras,
          PaperRainbow(
              style: _style,
              strength: _strength,
              look: _lib.rainbowOf(_variantDef('rainbow'))));
    }
    if (_magicOn case final i? when i < _game.figureBoxes.length) {
      // A magic glow is a light: at night it keeps its figure lit (a pool), so its colour
      // shows (the first tour found it invisible in the dark).
      if (_isNight) {
        final box = _game.figureBoxes[i];
        pools.insert(0, (
          at: box.center,
          radius: box.height * 0.75,
          strength: 0.8,
        ));
        _game.grade.pools = pools.take(3).toList();
      }
      _add(
          _game.extras,
          MagicGlow(
              look: _lib.glowOf(_lib.variant('glow', _magicHint)),
              box: _game.figureBoxes[i],
              style: _style,
              reduceMotion: _reduceMotion));
    }
    // The toolkit's washes: the preset chosen in the controls and the AI's own.
    final washes = [
      if (_washPreset case final id? when _lib.wash(id) != null)
        _resolveWash(_lib.wash(id)!, 1),
      for (final t in _tools)
        if (t.wash != null) _resolveWash(t.wash!, t.at),
    ];
    for (final w in washes) {
      _add(_game.glows,
          ColourWash(spec: w, reduceMotion: _reduceMotion, priority: -10));
    }
  }

  /// [look] with the sun variant's rays, droop and glow.
  static GlowLook _sunGlow(GlowLook look, SkyBodiesLook b) => GlowLook(
        kind: look.kind,
        colour: look.colour,
        reach: look.reach,
        core: look.core,
        strength: (look.strength * b.glowOf(sun: true)).clamp(0.0, 1.0),
        twinkleHz: look.twinkleHz,
        flickerHz: look.flickerHz,
        rays: look.rays && b.rays > 0,
        rayCount: b.rays,
        droop: b.droop,
      );

  ColourWashSpec _resolveWash(ColourWashSpec w, int? at) {
    if (w.region != WashRegion.target) return w;
    final c = _targetCentre(at ?? 1);
    return ColourWashSpec(
        colours: w.colours,
        region: w.region,
        motion: w.motion,
        blend: w.blend,
        strength: w.strength,
        speed: w.speed,
        angleDeg: w.angleDeg,
        target: (x: c.dx / StageGeometry.width, y: c.dy / StageGeometry.height),
        radius: w.radius);
  }

  ui.Offset _targetCentre(int who) {
    if (who < 0 && _sources.isNotEmpty) {
      return _game.onStage(_sources.first.box).center;
    }
    if (who >= 0 && who < _game.figureBoxes.length) {
      return _game.figureBoxes[who].center;
    }
    return const ui.Offset(
        StageGeometry.width / 2, StageGeometry.height * 0.55);
  }

  void _add(PositionComponent layer, Component c) {
    layer.add(c);
    _lights.add(c);
  }

  /// Plays the weather's falling effects with their variants (clouds, rain, snow).
  void _applyWeather() {
    for (final kind in [EffectKind.rain, EffectKind.snow, EffectKind.clouds]) {
      _effects.stop(kind);
    }
    final weather = _weatherDef;
    final factor = _particleFactor;
    final motion = _graded ? _moodDef.motion : EffectMood.cheerful;
    if (weather.clouds) {
      final c = _lib.cloudsOf(_variantDef('clouds'));
      final look = CloudLook(
          count: math.max(1, (c.count * math.min(1.3, factor)).round()),
          size: c.size,
          speed: c.speed,
          alpha: c.alpha,
          colours: c.colours,
          band: c.band,
          shade: c.shade,
          wobble: c.wobble);
      _effects.play(
          EffectLook(
              kind: EffectKind.clouds,
              intensity: 1,
              mood: motion,
              style: _style,
              palette: c.colours.isEmpty
                  ? effectPalette(EffectKind.clouds, _colours, mood: motion)
                  : c.colours),
          recipe: cloudRecipe(look),
          tint: _graded ? c.shade : 0,
          cloudArea: cloudArea(look));
    }
    for (final kind in [EffectKind.rain, EffectKind.snow]) {
      if (weather.streams != kind.name) continue;
      final s = _lib.streamOf(_variantDef(kind.name));
      final look = StreamLook(
          count: (s.count * factor).round(),
          speed: s.speed,
          size: s.size,
          slantDeg: s.slantDeg,
          sway: s.sway,
          alpha: s.alpha,
          tint: s.tint);
      _effects.play(
          EffectLook(
              kind: kind,
              intensity: 1,
              mood: motion,
              style: _style,
              palette: effectPalette(kind, _colours, mood: motion)),
          recipe: streamRecipe(kind, look, _style),
          tint: _graded ? s.tint : 0);
    }
    if (weather.thunder) _thunder();
    _apply();
  }

  void _thunder() {
    final look = _lib.lightningOf(_variantDef('lightning'));
    _game.root.add(ThunderFlash(
      strength: _strength,
      style: _style,
      reduceMotion: _reduceMotion,
      lightning: look,
      bolt: ui.Offset(
          StageGeometry.width * (look.angleDeg >= 0 ? 0.42 : 0.66), 20),
      onShake: (dx) => _game.root.position.x = dx,
    ));
  }

  /// Fires the toolkit's particles: the preset chosen in the controls, or [use].
  void _fireParticles([_ToolUse? use]) {
    final spec = use?.particles ?? _lib.particles(_particlesPreset);
    if (spec == null) return;
    final from = _targetCentre(use?.at ?? 0);
    final to = use?.to == null &&
            spec.directionDeg == null &&
            spec.source == ParticleSource.role
        ? _targetCentre(2)
        : use?.to == null
            ? null
            : _targetCentre(use!.to!);
    final resolved = ParticleSpec(
      shape: spec.shape,
      colours: spec.colours,
      source: spec.source,
      at: (x: from.dx / StageGeometry.width, y: from.dy / StageGeometry.height),
      toward: to == null
          ? null
          : (x: to.dx / StageGeometry.width, y: to.dy / StageGeometry.height),
      speed: spec.speed,
      directionDeg: spec.directionDeg,
      rate: spec.rate * _particleFactor,
      reach: spec.reach,
      lifetime: spec.lifetime,
      spread: spec.spread,
      gravity: spec.gravity,
      size: spec.size,
      spin: spec.spin,
      burst: spec.burst,
      duration: spec.duration ?? (spec.burst ? null : 4),
    );
    // A figure's sprite: the owl's cut-out, the source figure's if there is one.
    final who = (use?.at ?? 1).clamp(0, _figureImages.length - 1);
    final image = _figureImages.isEmpty ? null : _figureImages[who];
    _game.particles.add(customParticles(resolved,
        budget: _budget,
        style: _style,
        sprite: image == null
            ? null
            : (
                image: image,
                source: ui.Rect.fromLTWH(
                    0, 0, image.width.toDouble(), image.height.toDouble())
              ),
        reduceMotion: _reduceMotion));
  }

  /// A piece of the backdrop as particles (the drawn sun, or the backdrop's middle).
  void _fireBackdropSprite() {
    final image = _game.backdropImage;
    if (image == null) return;
    final box = _sources.isNotEmpty
        ? _sources.first.box
        : const ui.Rect.fromLTRB(0.4, 0.4, 0.6, 0.6);
    final from = _targetCentre(1);
    _game.particles.add(customParticles(
        ParticleSpec(
            shape: ToolkitShape.sprite,
            at: (
              x: from.dx / StageGeometry.width,
              y: from.dy / StageGeometry.height
            ),
            directionDeg: 270,
            speed: 240,
            rate: 14,
            reach: 420,
            spread: 140,
            gravity: 360,
            size: 60,
            spin: 2,
            burst: true),
        budget: _budget,
        style: _style,
        sprite: (
          image: image,
          source: ui.Rect.fromLTRB(
              box.left * image.width,
              box.top * image.height,
              box.right * image.width,
              box.bottom * image.height)
        ),
        reduceMotion: _reduceMotion));
  }

  // --- Auto modes ---------------------------------------------------------------------------

  Future<void> _wait(double seconds) =>
      Future<void>.delayed(Duration(milliseconds: (seconds * 1000).round()));

  /// Back to a plain day: no weather, the cheerful look, no extras.
  Future<void> _reset() async {
    _effects.stopAll();
    for (final c in [..._game.particles.children]) {
      c.removeFromParent();
    }
    _style = EffectStyle.paper;
    _strength = LightStrength.normal;
    _time = 'day';
    _night = NightStrength.normal;
    _season = 'none';
    _weather = 'clear';
    _mood = 'none';
    _variants.clear();
    _looksOn = true;
    _glowsOn = true;
    _rainbow = false;
    _magicOn = null;
    _optionalLights = false;
    _moonOn = 1;
    _sunOn = null;
    _washPreset = null;
    _tools.clear();
    _applyWeather();
  }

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
    return 'build ${build.p50.toStringAsFixed(1)}/${build.p90.toStringAsFixed(1)} · '
        'raster ${raster.p50.toStringAsFixed(1)}/${raster.p90.toStringAsFixed(1)} ms · '
        'particles ${_budget.used} · ${_game.grade.usesShader ? 'shader' : 'flat'}';
  }

  /// Measures the new looks one by one and the new worst combination (Decision 8): 4 s each
  /// after 1.5 s to settle; one-shots replayed while measured.
  Future<List<BenchCase>> _bench() async {
    final measured = <BenchCase>[];
    await _wait(2);
    final cases = <String, Future<void> Function()>{
      'idle': () async {},
      'night strong (grade, corner moon, glows)': () async {
        _time = 'night';
        _night = NightStrength.strong;
        _applyWeather();
      },
      'sunset (sky grade, low sun, directed light)': () async {
        _time = 'sunset';
        _applyWeather();
      },
      'moonlit night (full moon, moonlight)': () async {
        _time = 'moonlitNight';
        _applyWeather();
      },
      'season winter (hue bands, split tone)': () async {
        _season = 'winter';
        _applyWeather();
      },
      'mood spooky (vignette, split tone)': () async {
        _mood = 'spooky';
        _applyWeather();
      },
      'mood boring (tiny glows, plain grey clouds)': () async {
        _mood = 'boring';
        _weather = 'cloudy';
        _applyWeather();
      },
      'lightning diagonal (repeated)': () async {
        _variants['lightning'] = 'lightning.diagonal';
        _thunder();
      },
      'lightning forked (repeated)': () async {
        _variants['lightning'] = 'lightning.forked';
        _thunder();
      },
      'stormy (storm clouds, downpour, diagonal lightning)': () async {
        _weather = 'stormy';
        _applyWeather();
      },
      'snow flurry': () async {
        _weather = 'snowy';
        _variants['snow'] = 'snow.flurry';
        _applyWeather();
      },
      'rainbow glowing': () async {
        _rainbow = true;
        _variants['rainbow'] = 'rainbow.glowing';
        _apply();
      },
      'magic glow changing': () async {
        _magicOn = 1;
        _magicHint = 'glow.changing';
        _apply();
      },
      'wash dream cycle (stage)': () async {
        _washPreset = 'wash.dreamCycle';
        _apply();
      },
      'wash magic aura (target, pulse)': () async {
        _washPreset = 'wash.magicAura';
        _apply();
      },
      'particles hearts (repeated)': () async {
        _particlesPreset = 'particles.hearts';
        _fireParticles();
      },
      'particles figure confetti (repeated)': () async {
        _particlesPreset = 'particles.spriteConfetti';
        _fireParticles();
      },
      'worst: strong night, winter, spooky, dream wash, storm clouds, forked lightning, downpour, figure confetti, glowing rainbow, magic glow (300 cap)':
          () async {
        _time = 'night';
        _night = NightStrength.strong;
        _season = 'winter';
        _mood = 'spooky';
        _weather = 'stormy';
        _strength = LightStrength.strong;
        _variants
          ..['lightning'] = 'lightning.forked'
          ..['clouds'] = 'clouds.storm'
          ..['rain'] = 'rain.downpour'
          ..['rainbow'] = 'rainbow.glowing';
        _rainbow = true;
        _magicOn = 1;
        _magicHint = 'glow.changing';
        _washPreset = 'wash.dreamCycle';
        _applyWeather();
        _particlesPreset = 'particles.spriteConfetti';
        _fireParticles();
        _particlesPreset = 'particles.hearts';
        _fireParticles();
      },
    };
    for (final MapEntry(key: name, value: setUp) in cases.entries) {
      if (!mounted) break; // closed while measuring
      await _reset();
      await _wait(2);
      await setUp();
      await _wait(1.5);
      _timings.clear();
      var peak = _budget.used;
      for (var i = 0; i < 8; i++) {
        await _wait(0.5);
        peak = math.max(peak, _budget.used);
        if (i.isOdd) {
          if (name.contains('lightning') && i == 3) _thunder();
          if (name.contains('hearts') || name.contains('confetti')) {
            _particlesPreset = name.contains('hearts')
                ? 'particles.hearts'
                : 'particles.spriteConfetti';
            _fireParticles();
          }
        }
      }
      final build = _stats([for (final t in _timings) _ms(t.buildDuration)]);
      final raster = _stats([for (final t in _timings) _ms(t.rasterDuration)]);
      measured.add(benchCaseOfTimings('looks', name, _timings));
      // ignore: avoid_print
      print('LOOKS_BENCH ${jsonEncode({
            'case': name,
            'frames': _timings.length,
            'peakParticles': peak,
            'gradeShader': _game.grade.usesShader,
            'build': [build.p50, build.p90, build.max],
            'raster': [raster.p50, raster.p90, raster.max],
          })}');
    }
    // ignore: avoid_print
    print('LOOKS_BENCH done');
    return measured;
  }

  final GlobalKey _shotKey = GlobalKey();

  Future<void> _capture(String name) async {
    await SchedulerBinding.instance.endOfFrame;
    final boundary = _shotKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;
    final image = await boundary.toImage(pixelRatio: 1);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (png == null) return;
    final dir = _shotsDefine.isNotEmpty
        ? Directory(_shotsDefine)
        : Directory(
            '${(await getApplicationDocumentsDirectory()).path}/looks-shots');
    final file = File(
        '${dir.path}/${name.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-')}.png');
    await file.create(recursive: true);
    await file.writeAsBytes(png.buffer.asUint8List());
  }

  Future<void> _hold(String name) async {
    _game.pauseEngine();
    await _capture(name);
    // ignore: avoid_print
    print('LOOKS_TOUR $name');
    await _wait(0.2);
    _game.resumeEngine();
  }

  /// Shows every look of items 1–8, pausing for a picture of each.
  Future<void> _tour() async {
    await _wait(2.5);
    final only = _onlyDefine.isEmpty ? null : _onlyDefine.split(',');
    bool wanted(String name) => only == null || only.any(name.startsWith);
    Future<void> show(String name, void Function() setUp,
        {double settle = 2.4, String backdrop = 'Demo meadow'}) async {
      if (!wanted(name)) return;
      await _reset();
      if (_backdrop.label != backdrop) await _setBackdrop(backdrop);
      await _wait(0.6);
      setUp();
      _applyWeather();
      await _wait(settle);
      await _hold(name);
    }

    final sheets = [
      for (final b in ['boy-in-the-kitchen', 'night-camp-with-moon'])
        if (_backdrops.any((x) => x.label == b)) b
    ];
    // 1 The night: the lighting spike's darkness against the three new strengths.
    for (final backdrop in ['Demo meadow', ...sheets]) {
      await show('night-old-$backdrop', () {
        _time = 'night';
        _mood = 'none';
      }, backdrop: backdrop);
      if (wanted('night-old-$backdrop')) {
        // The lighting spike's normal night: 0.59 with the night colour as it was.
        _game.grade
          ..darknessTarget = 0.59
          ..nightColour = _nightColour;
        await _wait(1.6);
        await _hold('night-old-$backdrop');
      }
      for (final n in NightStrength.values) {
        await show('night-${n.name}-$backdrop', () {
          _time = 'night';
          _night = n;
        }, backdrop: backdrop);
      }
      await show('night-strong-crayon-$backdrop', () {
        _time = 'night';
        _night = NightStrength.strong;
        _style = EffectStyle.crayon;
      }, backdrop: backdrop);
    }
    // 2 Times of day.
    for (final backdrop in ['Demo meadow', 'Paper', ...sheets.take(1)]) {
      for (final t in SceneTime.values) {
        await show('time-${t.name}-$backdrop', () => _time = t.name,
            backdrop: backdrop);
      }
    }
    await show('time-sunset-crayon', () {
      _time = 'sunset';
      _style = EffectStyle.crayon;
    });
    // 3 Seasons, by day, at night and with weather.
    for (final backdrop in ['Demo meadow', ...sheets.skip(1)]) {
      for (final s in _lib.ids(DefinitionAxis.season)) {
        await show('season-$s-$backdrop', () => _season = s,
            backdrop: backdrop);
      }
    }
    await show('season-winter-snowy', () {
      _season = 'winter';
      _weather = 'snowy';
    });
    await show('season-autumn-cloudy', () {
      _season = 'autumn';
      _weather = 'cloudy';
    });
    await show('season-summer-sunset', () {
      _season = 'summer';
      _time = 'sunset';
    });
    // 4 Mood looks by day, and at night for some.
    for (final m in _lib.ids(DefinitionAxis.mood)) {
      await show('mood-$m', () => _mood = m);
    }
    for (final m in ['spooky', 'dreamy', 'calm', 'exciting']) {
      await show('mood-$m-night', () {
        _mood = m;
        _time = 'night';
      });
    }
    if (sheets.isNotEmpty) {
      for (final m in ['cheerful', 'spooky', 'dreamy', 'sadHopeful']) {
        await show('mood-$m-${sheets.first}', () => _mood = m,
            backdrop: sheets.first);
      }
    }
    // 5 Unbearably boring.
    await show('boring-sunny', () {
      _mood = 'boring';
      _weather = 'sunny';
    });
    await show('cheerful-sunny', () {
      _mood = 'cheerful';
      _weather = 'sunny';
    });
    await show('boring-cloudy', () {
      _mood = 'boring';
      _weather = 'cloudy';
    }, settle: 4);
    await show('boring-night', () {
      _mood = 'boring';
      _time = 'night';
    });
    await show('boring-paper-day', () => _mood = 'boring', backdrop: 'Paper');
    if (sheets.isNotEmpty) {
      await show('boring-night-${sheets.first}', () {
        _mood = 'boring';
        _time = 'night';
      }, backdrop: sheets.first);
    }
    if (wanted('boring-lightning')) {
      await show('boring-lightning', () {
        _mood = 'boring';
        _weather = 'cloudy';
      });
      _variants['lightning'] = 'lightning.lame';
      _thunder();
      await _wait(0.05);
      await _hold('boring-lightning');
    }
    // 6 Effect variants: lightning (during the first flash and just after), clouds, rain,
    // snow, stars, sun, moon, rainbow.
    for (final id in _lib.variantIds('lightning')) {
      final name = 'variant-$id';
      if (!wanted(name)) continue;
      await show(name, () {
        _weather = 'cloudy';
        _variants['clouds'] = 'clouds.rain';
      }, settle: 2);
      _variants['lightning'] = id;
      _thunder();
      await _wait(0.06);
      await _hold(name);
      await _wait(0.12);
      await _hold('$name-after');
    }
    for (final (renderer, weather) in [
      ('clouds', 'cloudy'),
      ('rain', 'rainy'),
      ('snow', 'snowy')
    ]) {
      for (final id in _lib.variantIds(renderer)) {
        await show('variant-$id', () {
          _weather = weather;
          _variants[renderer] = id;
        }, settle: renderer == 'clouds' ? 3.5 : 2.4);
      }
    }
    for (final id in [
      ..._lib.variantIds('stars'),
      ..._lib.variantIds('moon')
    ]) {
      await show('variant-$id', () {
        _time = 'night';
        _variants[id.split('.').first] = id;
      }, backdrop: 'Paper');
    }
    for (final id in _lib.variantIds('sun')) {
      await show('variant-$id', () => _variants['sun'] = id);
      await show('variant-$id-corner', () => _variants['sun'] = id,
          backdrop: 'Paper');
    }
    for (final id in _lib.variantIds('rainbow')) {
      await show('variant-$id', () {
        _rainbow = true;
        _variants['rainbow'] = id;
      });
    }
    await show('variant-rainbow.glowing-night', () {
      _rainbow = true;
      _variants['rainbow'] = 'rainbow.glowing';
      _time = 'night';
    });
    // 7 Magic glows by hint, by day and at night; optional lights.
    for (final hint in GlowHint.values) {
      await show('magic-${hint.name}', () {
        _magicOn = 1;
        _magicHint = 'glow.${hint.name}';
        _time = 'night';
        _night = NightStrength.soft;
      });
    }
    await show('magic-golden-day', () {
      _magicOn = 1;
      _magicHint = 'glow.golden';
    });
    if (_backdrops.any((b) => b.label == 'boy-in-the-kitchen')) {
      for (final on in [false, true]) {
        await show('optional-lights-${on ? 'on' : 'off'}', () {
          _time = 'night';
          _optionalLights = on;
        }, backdrop: 'boy-in-the-kitchen');
      }
    }
    // 8 The toolkit: the colour wash presets and the particle presets in flight.
    for (final id in _lib.ids(DefinitionAxis.toolkit)) {
      if (id.startsWith('wash.')) {
        await show('toolkit-$id', () => _washPreset = id);
      } else {
        final name = 'toolkit-$id';
        if (!wanted(name)) continue;
        await show(name, () {}, settle: 0.8);
        _particlesPreset = id;
        _fireParticles();
        await _wait(id.contains('Leaves') || id.contains('flakes') ? 4 : 0.9);
        await _hold(name);
      }
    }
    if (wanted('toolkit-backdrop-sprite')) {
      await show('toolkit-backdrop-sprite', () {}, settle: 0.8);
      _fireBackdropSprite();
      await _wait(0.8);
      await _hold('toolkit-backdrop-sprite');
    }
    // 9 The crayon look of the new looks (the grades are the same in both looks; the crayon
    // look changes the night's hatching, the glows, the bolts, the particles and the rings).
    void crayon() => _style = EffectStyle.crayon;
    await show('crayon-mood-spooky', () {
      crayon();
      _mood = 'spooky';
    });
    await show('crayon-moonlitNight', () {
      crayon();
      _time = 'moonlitNight';
    });
    await show('crayon-boring-cloudy', () {
      crayon();
      _mood = 'boring';
      _weather = 'cloudy';
    }, settle: 3);
    await show('crayon-rain-downpour', () {
      crayon();
      _weather = 'rainy';
      _variants['rain'] = 'rain.downpour';
    });
    await show('crayon-magic-pink', () {
      crayon();
      _time = 'night';
      _night = NightStrength.soft;
      _magicOn = 1;
      _magicHint = 'glow.pink';
    });
    await show('crayon-rainbow-glowing', () {
      crayon();
      _rainbow = true;
      _variants['rainbow'] = 'rainbow.glowing';
    });
    if (wanted('crayon-lightning-diagonal')) {
      await show('crayon-lightning-diagonal', () {
        crayon();
        _weather = 'cloudy';
        _variants['clouds'] = 'clouds.rain';
      }, settle: 2);
      _variants['lightning'] = 'lightning.diagonal';
      _thunder();
      await _wait(0.18);
      await _hold('crayon-lightning-diagonal');
    }
    if (wanted('crayon-toolkit-hearts')) {
      await show('crayon-toolkit-hearts', crayon, settle: 0.8);
      _particlesPreset = 'particles.hearts';
      _fireParticles();
      await _wait(0.9);
      await _hold('crayon-toolkit-hearts');
    }
    // ignore: avoid_print
    print('LOOKS_TOUR done');
  }

  /// Plays the stored answers of LOOKS_ANSWER (one file or several, comma-separated) scene by
  /// scene (Decision 5: the lab pictures the rubric reads).
  Future<void> _answers() async {
    await _wait(2.5);
    for (final path in _answerDefine.split(',')) {
      if (path.trim().isNotEmpty) await _answerFile(File(path.trim()));
    }
    // ignore: avoid_print
    print('LOOKS_ANSWERS done');
  }

  Future<void> _answerFile(File file) async {
    if (!file.existsSync()) {
      // ignore: avoid_print
      print('LOOKS_ANSWERS missing ${file.path}');
      return;
    }
    final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final model = '${json['model']}'.split('/').last;
    for (final raw in (json['scenes'] as List? ?? const [])) {
      final scene = raw! as Map<String, Object?>;
      final look = scene['look'] as Map<String, Object?>?;
      final id = '${scene['scene']}';
      if (look == null) continue;
      await _reset();
      final backdrop = '${scene['backdrop'] ?? 'Demo meadow'}';
      if (_backdrop.label != backdrop) await _setBackdrop(backdrop);
      await _wait(0.6);
      _playLook(look);
      _applyWeather();
      await _wait(2.4);
      for (final t in _tools) {
        if (t.particles != null) _fireParticles(t);
      }
      if (_tools.any((t) => t.particles != null)) await _wait(1);
      if (_weatherDef.thunder) {
        _thunder();
        await _wait(0.06);
      }
      await _hold('answer-$model-$id');
    }
  }

  /// Takes the look of an AI answer (ids it doesn't know fall back, ADR-0026).
  void _playLook(Map<String, Object?> look) {
    _time = '${look['time'] ?? 'day'}';
    _night = NightStrength.values
            .where((n) => n.name == look['nightStrength'])
            .firstOrNull ??
        NightStrength.normal;
    _season = '${look['season'] ?? 'none'}';
    _weather = '${look['weather'] ?? 'clear'}';
    _mood = '${look['mood'] ?? 'none'}';
    for (final MapEntry(:key, :value)
        in ((look['variants'] as Map?) ?? const {}).entries) {
      if (value is String && value.isNotEmpty) _variants['$key'] = value;
    }
    if (look['rainbow'] == true) _rainbow = true;
    final roles = [for (final r in (look['roles'] as List?) ?? const []) '$r'];
    int? who(Object? name) {
      if (name == null) return null;
      final i = roles.indexOf('$name');
      return i < 0 ? null : i.clamp(0, 2);
    }

    if (look.containsKey('lightOn')) {
      _moonOn = who(look['lightOn']);
      _sunOn = _moonOn;
    }
    final glow = look['magicGlow'] as Map<String, Object?>?;
    if (glow != null && glow['hint'] is String) {
      _magicHint = 'glow.${glow['hint']}';
      _magicOn = who(glow['target']) ?? 1;
    }
    for (final raw in (look['toolkit'] as List?) ?? const []) {
      final use = raw! as Map<String, Object?>;
      final wash = use['wash'] as Map<String, Object?>?;
      final particles = use['particles'] as Map<String, Object?>?;
      _tools.add((
        wash: wash == null ? null : washFrom(wash),
        particles: particles == null ? null : particlesFrom(particles),
        at: who(use['from'] ?? use['target']),
        to: who(use['to']),
        label: '${use['why'] ?? ''}',
      ));
    }
  }

  // --- Controls -----------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final stage = LayoutBuilder(builder: (context, constraints) {
      final box = StageGeometry.stageBox(constraints.biggest);
      return Stack(children: [
        Positioned.fromRect(
            rect: box,
            child: ClipRect(
                key: const ValueKey('looksStage'),
                child: RepaintBoundary(
                    key: _shotKey, child: GameWidget(game: _game)))),
      ]);
    });
    if (_auto) {
      return Scaffold(backgroundColor: const Color(0xFF2A0E14), body: stage);
    }
    return Scaffold(
      backgroundColor: const Color(0xFF2A0E14),
      body: SafeArea(
        child: Row(children: [
          Expanded(
            child: Column(children: [
              Expanded(child: stage),
              Padding(
                padding: const EdgeInsets.all(4),
                child: Text('$_frameLine $_status',
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 12)),
              ),
            ]),
          ),
          SizedBox(width: 360, child: Material(child: _controls(context))),
        ]),
      ),
    );
  }

  void _set(VoidCallback change, {bool weather = false}) {
    setState(change);
    weather ? _applyWeather() : _apply();
  }

  Widget _chips(String label, List<String> values, String? value,
          void Function(String) onChanged) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 70,
              child: Text(label, style: const TextStyle(fontSize: 12))),
          Expanded(
            child: Wrap(spacing: 4, runSpacing: 2, children: [
              for (final v in values)
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(v.contains('.') ? v.split('.').last : v,
                      style: const TextStyle(fontSize: 11)),
                  selected: v == value,
                  onSelected: (_) => onChanged(v),
                ),
            ]),
          ),
        ]),
      );

  Widget _controls(BuildContext context) => ListView(
        padding: const EdgeInsets.all(8),
        children: [
          Row(children: [
            IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back)),
            const Text('Looks lab', style: TextStyle(fontSize: 18)),
          ]),
          DropdownButton<_Backdrop>(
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
          _chips(
              'Look',
              [for (final s in EffectStyle.values) s.name],
              _style.name,
              (v) => _set(() => _style = EffectStyle.values.byName(v),
                  weather: true)),
          _chips(
              'Strength',
              [for (final s in LightStrength.values) s.name],
              _strength.name,
              (v) => _set(() => _strength = LightStrength.values.byName(v))),
          _chips('Time', _lib.ids(DefinitionAxis.time), _time,
              (v) => _set(() => _time = v, weather: true)),
          _chips(
              'Night',
              [for (final n in NightStrength.values) n.name],
              _night.name,
              (v) => _set(() => _night = NightStrength.values.byName(v))),
          _chips('Season', _lib.ids(DefinitionAxis.season), _season,
              (v) => _set(() => _season = v, weather: true)),
          _chips('Weather', _lib.ids(DefinitionAxis.weather), _weather,
              (v) => _set(() => _weather = v, weather: true)),
          _chips('Mood', _lib.ids(DefinitionAxis.mood), _mood,
              (v) => _set(() => _mood = v, weather: true)),
          SwitchListTile(
              dense: true,
              title: const Text('Looks (off: only the time of day)'),
              value: _looksOn,
              onChanged: (v) => _set(() => _looksOn = v, weather: true)),
          const Divider(),
          for (final r in [
            'lightning',
            'clouds',
            'rain',
            'snow',
            'stars',
            'sun',
            'moon',
            'rainbow'
          ])
            _chips(
                r,
                ['auto', ..._lib.variantIds(r)],
                _variants[r] ?? 'auto',
                (v) => _set(() {
                      if (v == 'auto') {
                        _variants.remove(r);
                      } else {
                        _variants[r] = v;
                      }
                    }, weather: true)),
          Text(
              'playing: ${[
                for (final r in ['lightning', 'clouds', 'rain', 'snow'])
                  _variant(r).split('.').last
              ].join(', ')}',
              style: const TextStyle(fontSize: 11)),
          Wrap(spacing: 6, children: [
            OutlinedButton(onPressed: _thunder, child: const Text('Lightning')),
          ]),
          SwitchListTile(
              dense: true,
              title: const Text('Glows on light sources'),
              value: _glowsOn,
              onChanged: (v) => _set(() => _glowsOn = v)),
          SwitchListTile(
              dense: true,
              title: const Text('Rainbow'),
              value: _rainbow,
              onChanged: (v) => _set(() => _rainbow = v)),
          SwitchListTile(
              dense: true,
              title: const Text('Optional lights (windows)'),
              value: _optionalLights,
              onChanged: (v) => _set(() => _optionalLights = v)),
          SwitchListTile(
              dense: true,
              title: const Text('Magic glow on the owl'),
              value: _magicOn != null,
              onChanged: (v) => _set(() => _magicOn = v ? 1 : null)),
          _chips('Glow', _lib.variantIds('glow'), _magicHint,
              (v) => _set(() => _magicHint = v)),
          SwitchListTile(
              dense: true,
              title: const Text('Moonlight on the owl (moonlit night)'),
              value: _moonOn != null,
              onChanged: (v) => _set(() => _moonOn = v ? 1 : null)),
          SwitchListTile(
              dense: true,
              title: const Text('Reduced motion'),
              value: _reduceMotion,
              onChanged: (v) => _set(() {
                    _reduceMotion = v;
                    _effects.reduceMotion = v;
                  }, weather: true)),
          const Divider(),
          _chips(
              'Wash',
              [
                'none',
                for (final id in _lib.ids(DefinitionAxis.toolkit))
                  if (id.startsWith('wash.')) id
              ],
              _washPreset ?? 'none',
              (v) => _set(() => _washPreset = v == 'none' ? null : v)),
          _chips(
              'Particles',
              [
                for (final id in _lib.ids(DefinitionAxis.toolkit))
                  if (id.startsWith('particles.')) id
              ],
              _particlesPreset,
              (v) => setState(() => _particlesPreset = v)),
          Wrap(spacing: 6, children: [
            FilledButton(
                onPressed: () => _fireParticles(),
                child: const Text('Particles')),
            OutlinedButton(
                onPressed: _fireBackdropSprite,
                child: const Text('Backdrop sprite')),
            OutlinedButton(
                onPressed: () => unawaited(_reset()),
                child: const Text('Reset')),
            OutlinedButton(
              onPressed: () async {
                setState(() => _status = '· measuring (see the log)');
                await _bench();
                if (mounted) setState(() => _status = '');
              },
              child: const Text('Measure'),
            ),
          ]),
          if (_lib.notes.isNotEmpty)
            Text('Notes: ${_lib.notes.join('; ')}',
                style: const TextStyle(fontSize: 11)),
        ],
      );
}
