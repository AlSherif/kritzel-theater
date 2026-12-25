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
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_look.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_palette.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/scene_weather.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/directed_light.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/directed_particles.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/focus_marker.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/light_glow.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_effects.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_grade.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_opening_mask.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_transition.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/weather_extras.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'bench_summary.dart';

/// Runs the lighting lab by itself: `bench` measures frame times and prints `LIGHTING_BENCH
/// {json}` lines; `tour` shows every look, pausing with a `LIGHTING_TOUR` line naming it (for
/// screenshots); `motion` plays the transitions and the moving looks without pausing (for a
/// screen recording), with `LIGHTING_MOTION` lines.
const _autoDefine = String.fromEnvironment('LIGHTING_LAB_AUTO');

/// The folder with the test photos' sheets and `lights.json`
/// (`KRITZEL_LIGHT_SHEETS=1 flutter test test/eval/lighting/light_tags_test.dart` writes it to
/// `build/eval/lighting`); without it, `lighting/` in the app's documents folder.
const _dirDefine = String.fromEnvironment('LIGHTING_DIR');

/// Where the tour writes its pictures (see `_capture`).
const _shotsDefine = String.fromEnvironment('LIGHTING_SHOTS');

/// Only these tour parts (comma-separated prefixes), for a shorter run.
const _onlyDefine = String.fromEnvironment('LIGHTING_TOUR_ONLY');

/// A light source on the backdrop: its kind, whether it is drawn shining, its box (0..1 of the
/// drawing).
typedef _Source = ({LightSourceKind kind, bool shining, ui.Rect box});

/// A backdrop choice: the demo meadow, paper, or a test photo's sheet.
typedef _Backdrop = ({String label, String? demo, String? sheet});

/// The lab's figures: three demo figures standing at a quarter, the middle and three quarters.
const _figureIds = ['demo-fox', 'demo-owl', 'demo-hedgehog'];

/// The lab's stage, bottom to top: a shaking root with the [StageGrade] (paper, the backdrop,
/// the old backdrop fading out over it in a cross-fade, the scenery extras like the rainbow,
/// the effects' back layer and the figures), the glows over it, the effects' front layer and the particles; the transition
/// cover above all.
class LightingLabGame extends FlameGame {
  LightingLabGame(this.effects)
      : super(
          camera: CameraComponent.withFixedResolution(
              width: StageGeometry.width, height: StageGeometry.height),
        );

  final StageEffects effects;
  final PositionComponent root = PositionComponent();
  late final StageGrade grade = StageGrade();
  final PositionComponent backdrop = PositionComponent(priority: 1);
  final PositionComponent oldBackdrop = PositionComponent(priority: 2);
  final PositionComponent extras = PositionComponent(priority: 3);
  final PositionComponent figures = PositionComponent(priority: 5);
  final PositionComponent glows = PositionComponent(priority: 1);
  final PositionComponent particles = PositionComponent(priority: 3);
  final PositionComponent cover = PositionComponent(priority: 10);

  /// The black frame around the picture (plan lights-quick-wins), as on the stage.
  final StageOpeningMask opening = StageOpeningMask(priority: 20);

  /// The backdrop image and where it stands (stage units).
  ui.Image? backdropImage;
  ui.Rect backdropRect = ui.Rect.zero;

  /// The figures' boxes (stage units), in [_figureIds] order.
  final List<ui.Rect> figureBoxes = [];

  @override
  ui.Color backgroundColor() => const ui.Color(0xFFFBF6EA);

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    effects.back.priority = 4;
    // The stage's paper under the drawing (graded with it; a letterboxed sheet stands on it).
    final paper = RectangleComponent(
        size: Vector2(StageGeometry.width, StageGeometry.height),
        paint: ui.Paint()..color = const ui.Color(0xFFFBF6EA),
        priority: 0);
    grade.addAll([paper, backdrop, oldBackdrop, extras, effects.back, figures]);
    effects.front.priority = 2;
    root.addAll([grade..priority = 0, glows, effects.front, particles]);
    world.addAll([root, cover, opening]);
    for (final (i, id) in _figureIds.indexed) {
      final data = await const DemoImages().figure(FigureRef(id));
      if (data == null) continue;
      final image = await decodeImageFromList(data.bytes);
      final height = StageGeometry.height * 0.34;
      final size = Vector2(height * image.width / image.height, height);
      final feet = Vector2(
          StageGeometry.width * (0.25 + 0.25 * i), StageGeometry.height * 0.88);
      figures.add(SpriteComponent(
          sprite: Sprite(image),
          size: size,
          position: feet,
          anchor: Anchor.bottomCenter));
      figureBoxes.add(ui.Rect.fromLTWH(
          feet.x - size.x / 2, feet.y - size.y, size.x, size.y));
    }
  }

  /// Moves the backdrop shown now behind into [oldBackdrop] for a cross-fade (at once, before
  /// the new image has loaded, so the fade always has it).
  void keepOldBackdrop() {
    oldBackdrop.removeAll(oldBackdrop.children);
    for (final c in [...backdrop.children]) {
      c.removeFromParent();
      oldBackdrop.add(c);
    }
  }

  /// Shows [image] contained on the stage (paper behind it).
  void setBackdrop(ui.Image image) {
    backdrop.removeAll(backdrop.children);
    final fit = math.min(
        StageGeometry.width / image.width, StageGeometry.height / image.height);
    final size = Vector2(image.width * fit, image.height * fit);
    final at = Vector2((StageGeometry.width - size.x) / 2,
        (StageGeometry.height - size.y) / 2);
    backdropImage = image;
    backdropRect = ui.Rect.fromLTWH(at.x, at.y, size.x, size.y);
    opening.openings = [backdropRect];
    backdrop
        .add(SpriteComponent(sprite: Sprite(image), size: size, position: at));
  }

  /// Drops the transitions playing now and what a cross-fade left behind.
  void dropTransitions() {
    cover.removeAll(cover.children);
    oldBackdrop.removeAll(oldBackdrop.children);
  }

  /// The old backdrop's opacity during a cross-fade.
  set oldOpacity(double value) {
    for (final c in oldBackdrop.children.whereType<SpriteComponent>()) {
      c.paint.color = ui.Color.fromRGBO(255, 255, 255, value.clamp(0, 1));
      if (value <= 0) c.removeFromParent();
    }
  }

  /// A box of the drawing (0..1) in stage units.
  ui.Rect onStage(ui.Rect box) => ui.Rect.fromLTRB(
        backdropRect.left + box.left * backdropRect.width,
        backdropRect.top + box.top * backdropRect.height,
        backdropRect.left + box.right * backdropRect.width,
        backdropRect.top + box.bottom * backdropRect.height,
      );
}

/// The lighting lab (plan lighting-spike, T2–T5): the owner's lighting ideas of 2026-12-19 as
/// prototypes on the demo meadow, paper or the test photos' sheets, with three demo figures; frame
/// times under the stage.
class LightingLab extends StatefulWidget {
  const LightingLab({super.key, this.measured});

  /// Set by "Measure all" (plan tablet-effects): the lab runs its benchmark at once and
  /// completes this with the cases, or with the error that stopped it.
  final Completer<List<BenchCase>>? measured;

  @override
  State<LightingLab> createState() => _LightingLabState();
}

class _LightingLabState extends State<LightingLab> {
  final ParticleBudget _budget = ParticleBudget();
  late final StageEffects _effects = StageEffects(budget: _budget);
  late final LightingLabGame _game = LightingLabGame(_effects);
  ui.FragmentProgram? _transitionProgram;

  List<_Backdrop> _backdrops = const [
    (label: 'Demo meadow', demo: 'demo-meadow', sheet: null),
    (label: 'Paper', demo: null, sheet: null),
  ];
  Map<String, List<_Source>> _sheetLights = const {};
  Directory? _sheetDir;

  late _Backdrop _backdrop = _backdrops.first;
  List<DrawingColour> _colours = const [];
  EffectStyle _style = EffectStyle.paper;
  EffectMood _mood = EffectMood.cheerful;
  LightStrength _strength = LightStrength.normal;
  SkyTime _time = SkyTime.neutral;
  double _curve = 0.7;
  SceneWeather _air = SceneWeather.clear;

  /// The scene weather's look now (revision 3).
  AirLook get _airLook =>
      airFor(_air, time: _time, mood: _mood, looks: _weatherLooks);

  /// The family setting "Weather looks: automatic / off" (proposed for the stage settings).
  bool _weatherLooks = true;

  /// The effects spike's weather the scene weather plays (its streams and the glows' dimming).
  StageWeather get _weather => switch (_air) {
        SceneWeather.stormy => StageWeather.thunder,
        SceneWeather.rainy => StageWeather.rain,
        SceneWeather.snowy => StageWeather.snow,
        SceneWeather.cloudy || SceneWeather.foggy => StageWeather.clouds,
        SceneWeather.neutral ||
        SceneWeather.sunny ||
        SceneWeather.clear =>
          StageWeather.clear,
      };
  bool _glowsOn = true;
  bool _maskGlow = false;
  bool _cornerOn = true;
  bool _reduceMotion = false;
  bool _rainbow = false;
  int? _speaker; // a figure index, or -1 for the narrator
  ShadeCue _cue = ShadeCue.spotlight;
  int? _focus; // a figure index, or -1 for the first light source
  FocusHint _hint = FocusHint.glow;
  int? _lightOn; // a figure index the directed light points at
  int _lightColour = 0xFFFFD27A;
  TransitionKind _transition = TransitionKind.paperDissolve;
  TransitionPace _pace = TransitionPace.normal;
  TransitionColour _tColour = TransitionColour.night;
  TransitionSoftness _softness = TransitionSoftness.soft;

  final List<Component> _lights = [];
  int _lightsGeneration = 0;
  PaperRainbow? _rainbowComponent;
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
    final dpr = ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
    _effects
      ..program = await loadLightShader()
      ..devicePixelRatio = dpr;
    _game.grade
      ..program = await loadGradeShader()
      ..devicePixelRatio = dpr;
    _transitionProgram = await loadTransitionShader();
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
      case 'motion':
        unawaited(_motion());
    }
  }

  Future<void> _loadSheets() async {
    final dir = _dirDefine.isNotEmpty
        ? Directory(_dirDefine)
        : Directory(
            '${(await getApplicationDocumentsDirectory()).path}/lighting');
    final file = File('${dir.path}/lights.json');
    if (!file.existsSync()) return;
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final lights = <String, List<_Source>>{};
    for (final MapEntry(:key, :value)
        in (json['photos'] as Map<String, dynamic>).entries) {
      lights[key] = [
        for (final l in (value as Map<String, dynamic>)['lights'] as List)
          (
            kind: _kindOf((l as Map<String, dynamic>)['kind'] as String),
            shining: l['shining'] as bool,
            box: _rect(l['box'] as List),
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

  static ui.Rect _rect(List<Object?> b) => ui.Rect.fromLTRB(
      (b[0]! as num).toDouble(),
      (b[1]! as num).toDouble(),
      (b[2]! as num).toDouble(),
      (b[3]! as num).toDouble());

  static LightSourceKind _kindOf(String word) => switch (word) {
        'other_light' => LightSourceKind.otherLight,
        _ => LightSourceKind.values.byName(word),
      };

  /// The light sources of the backdrop: the demo meadow's drawn sun, or a sheet's from
  /// `lights.json`.
  List<_Source> get _sources => switch (_backdrop) {
        (demo: 'demo-meadow', sheet: _, label: _) => [
            (
              kind: LightSourceKind.sun,
              shining: true,
              box: const ui.Rect.fromLTRB(0.737, 0.01, 0.95, 0.39),
            ),
          ],
        (sheet: final sheet?, demo: _, label: _) =>
          _sheetLights[sheet] ?? const [],
        _ => const [],
      };

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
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
    final image = await _backdropImage(_backdrop);
    _game.setBackdrop(image);
    await _applyLights();
    if (mounted) setState(() {});
  }

  /// The drawing's night colour (its darkest blue, else crayon night blue).
  int get _nightColour =>
      effectPalette(EffectKind.night, _colours, mood: _mood).first;

  /// The transition's colour.
  int get _coverColour => switch (_tColour) {
        TransitionColour.black => 0xFF000000,
        TransitionColour.night => mixArgb(_nightColour, 0xFF000000, 0.55),
        TransitionColour.paper => 0xFFFBF6EA,
        TransitionColour.day => 0xFFCFE6F5,
        TransitionColour.sunset => 0xFFF0A868,
      };

  /// How dark the night gets: the effects spike's darkness from the strength and the mood.
  double get _nightDarkness =>
      math.min(0.85, (0.35 + 0.4 * _strength.value) * (1 + _mood.darken * 0.6));

  /// Rebuilds every light: the grade (night, weather, pools, speaker, focus), the glows, the
  /// corner sky, the focus marker, the directed light and the rainbow.
  Future<void> _applyLights() async {
    // The masks first (the only wait): a newer call that started meanwhile wins, and this one
    // changes nothing.
    final generation = ++_lightsGeneration;
    final sources = _sources;
    final masks = <ui.Image?>[
      for (final s in sources)
        _glowsOn && _maskGlow ? await _inkMask(s.box) : null,
    ];
    if (generation != _lightsGeneration) {
      for (final m in masks) {
        m?.dispose();
      }
      return;
    }
    final grade = _game.grade;
    for (final c in _lights) {
      if (c is LightGlow) {
        c.stop();
      } else if (c is CornerSky) {
        c.stop();
      } else if (c is PaperFog) {
        c.stop();
      } else if (c is GoldenShimmer) {
        c.stop();
      } else {
        c.removeFromParent();
      }
    }
    _lights.clear();
    final night = _time == SkyTime.night;
    grade
      ..nightColour = _nightColour
      ..darknessTarget = night ? _nightDarkness : 0
      ..curve = _curve
      ..hatch = _style == EffectStyle.crayon ? 1 : 0
      ..stageLevelTarget = _airLook.level
      ..saturationTarget = _airLook.saturation
      ..contrastTarget = _airLook.contrast
      ..tint = _airLook.tint
      ..tintTarget = _airLook.tintAmount;
    // The speaker's light, or the focus's spotlight.
    ui.Rect? shade;
    var shadeDark = 0.0;
    var softness = 0.5;
    if (_speaker case final who?) {
      final s = speakerShade(who < 0 ? ShadeCue.narrator : _cue, _strength);
      shadeDark = s.darkness;
      softness = s.softness;
      shade =
          who < 0 ? ui.Rect.zero : _ellipse(_game.figureBoxes[who], s.reach);
      if (who >= 0 && _cue == ShadeCue.glow) {
        final halo = FocusMarker(
            target: _game.figureBoxes[who],
            hint: FocusHint.glow,
            strength: _strength,
            style: _style,
            colour: 0xFFFFD36B,
            reduceMotion: _reduceMotion);
        // Behind the speaker, so the halo doesn't wash out the figure's colours.
        _game.extras.add(halo);
        _lights.add(halo);
      }
    }
    final focusTarget = switch (_focus) {
      null => null,
      -1 => sources.isEmpty
          ? ui.Rect.fromCenter(
              center: const ui.Offset(StageGeometry.width * 0.8, 200),
              width: 160,
              height: 160)
          : _game.onStage(sources.first.box),
      final i => _game.figureBoxes[i],
    };
    if (focusTarget != null) {
      final marker = FocusMarker(
          target: focusTarget,
          hint: _hint,
          strength: _strength,
          style: _style,
          reduceMotion: _reduceMotion);
      // A glow behind a figure; every other hint over the stage.
      (_hint == FocusHint.glow && _focus != -1 ? _game.extras : _game.glows)
          .add(marker);
      _lights.add(marker);
      if (_hint == FocusHint.spotlight && shade == null) {
        final s = speakerShade(ShadeCue.spotlight, _strength);
        shade = _ellipse(focusTarget, s.reach);
        shadeDark = s.darkness;
        softness = s.softness;
      }
    }
    final pools = <LightPool>[];
    if (_glowsOn) {
      for (final (i, s) in sources.indexed) {
        final box = _game.onStage(s.box);
        // A light source outside the speaker's or focus's light darkens with the stage.
        final lit = shade != null &&
            shade != ui.Rect.zero &&
            _inEllipse(shade, box.center);
        // The scene weather dims (or, sunny, keeps) every glow; then the speaker's shade.
        final look = shadedGlow(
            glowFor(s.kind,
                strength: _strength,
                mood: _mood,
                time: _time,
                shining: s.shining),
            1 - (1 - (lit ? 0 : shadeDark)) * math.min(1, _airLook.glow));
        final glow = LightGlow(
          look: look,
          box: box,
          mask: masks[i],
          style: _style,
          reduceMotion: _reduceMotion,
          seed: i,
        );
        _game.glows.add(glow);
        _lights.add(glow);
        if (look.kind != LightSourceKind.star && look.strength > 0.05) {
          pools.add((
            at: box.center,
            radius:
                math.max(box.width, box.height) / 2 * (1 + look.reach) * 0.9,
            strength: math.min(0.9, look.strength * 1.1),
          ));
        }
      }
    }
    if (_cornerOn && _time != SkyTime.neutral) {
      final sky = cornerSky(
        time: _time,
        drawn: {for (final s in sources) s.kind},
        strength: _strength,
        busyLeft:
            sources.any((s) => s.box.center.dx < 0.25 && s.box.center.dy < 0.3),
        busyRight:
            sources.any((s) => s.box.center.dx > 0.75 && s.box.center.dy < 0.3),
      );
      final corner = CornerSky(
          time: _time,
          // Clouds, fog and rain hide stars (revision 3).
          sky: (
            sun: sky.sun,
            moon: sky.moon,
            stars: (sky.stars * _airLook.stars).round(),
            right: sky.right
          ),
          strength: _strength,
          style: _style,
          mood: _mood,
          weather: _weather,
          reduceMotion: _reduceMotion);
      _game.glows.add(corner);
      _lights.add(corner);
      if (sky.moon) {
        pools.add((
          at: corner.bodyAt,
          radius: 160,
          strength: 0.6 * _weather.glow,
        ));
      }
    }
    grade
      ..shadeTarget = shade
      ..shadeDarknessTarget = shadeDark
      ..shadeSoftness = softness;
    if (_lightOn case final i?) {
      final from = sources.isNotEmpty
          ? _game.onStage(sources.first.box).center
          : const ui.Offset(140, 60);
      final light = DirectedLight(
          origin: from,
          target: _game.figureBoxes[i],
          colour: _lightColour,
          strength: _strength,
          style: _style,
          reduceMotion: _reduceMotion);
      _game.glows.add(light);
      _lights.add(light);
      final box = _game.figureBoxes[i];
      pools.add((
        at: box.center,
        radius: box.height * 0.75,
        strength: 0.7 * _strength.value + 0.2,
      ));
    }
    grade.pools = pools.take(3).toList();
    // The scene weather's fog (behind the figures, graded with the stage, and a thin veil in
    // front) and a sunny day's golden shimmer (revision 3).
    final air = _airLook;
    if (air.fog > 0) {
      final night = _time == SkyTime.night;
      final back = PaperFog(
          amount: air.fog, style: _style, reduceMotion: _reduceMotion, seed: 3);
      final front = PaperFog(
          amount: air.fog,
          colour: night ? 0xFF7D879C : 0xFFE4E7EB,
          style: _style,
          front: true,
          reduceMotion: _reduceMotion,
          seed: 5);
      _game.extras.add(back);
      _game.glows.add(front);
      _lights.addAll([back, front]);
    }
    if (air.shimmer > 0) {
      final shimmer = GoldenShimmer(
          amount: air.shimmer * (0.6 + 0.5 * _strength.value),
          style: _style,
          reduceMotion: _reduceMotion);
      _game.glows.add(shimmer);
      _lights.add(shimmer);
    }
    if (_rainbow && _rainbowComponent == null) {
      _game.extras.add(
          _rainbowComponent = PaperRainbow(style: _style, strength: _strength));
    } else if (!_rainbow && _rainbowComponent != null) {
      _rainbowComponent!.stop();
      _rainbowComponent = null;
    }
  }

  static bool _inEllipse(ui.Rect e, ui.Offset p) {
    final dx = (p.dx - e.center.dx) / (e.width / 2);
    final dy = (p.dy - e.center.dy) / (e.height / 2);
    return dx * dx + dy * dy <= 1;
  }

  static ui.Rect _ellipse(ui.Rect box, double reach) => ui.Rect.fromCenter(
      center: box.center,
      width: box.width * reach * 1.3,
      height: box.height * reach);

  /// The backdrop cut at [box] (0..1 of the drawing) with only its ink kept: the "mask" of a
  /// light source painted on the plate (pixels clearly darker or more colourful than paper).
  Future<ui.Image?> _inkMask(ui.Rect box) async {
    final image = _game.backdropImage;
    if (image == null) return null;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return null;
    final x0 = (box.left * image.width).floor().clamp(0, image.width - 1);
    final y0 = (box.top * image.height).floor().clamp(0, image.height - 1);
    final x1 = (box.right * image.width).ceil().clamp(x0 + 1, image.width);
    final y1 = (box.bottom * image.height).ceil().clamp(y0 + 1, image.height);
    final w = x1 - x0, h = y1 - y0;
    final out = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = ((y0 + y) * image.width + x0 + x) * 4;
        final r = data.getUint8(i),
            g = data.getUint8(i + 1),
            b = data.getUint8(i + 2);
        final hi = math.max(r, math.max(g, b)),
            lo = math.min(r, math.min(g, b));
        final light = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
        final sat = hi == 0 ? 0.0 : (hi - lo) / hi;
        final ink = light < 0.72 || sat > 0.28;
        final o = (y * w + x) * 4;
        out
          ..[o] = 255
          ..[o + 1] = 255
          ..[o + 2] = 255
          ..[o + 3] = ink ? 255 : 0;
      }
    }
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
        out, w, h, ui.PixelFormat.rgba8888, completer.complete);
    return completer.future;
  }

  /// Plays the weather: rain, snow and clouds through the effects spike's [StageEffects]; the
  /// dimming through the grade and the glows.
  void _applyWeather() {
    for (final kind in [EffectKind.rain, EffectKind.snow, EffectKind.clouds]) {
      _effects.stop(kind);
    }
    // Fog is the fog layers' own; no cut-out clouds with it.
    final kind = _air == SceneWeather.foggy
        ? null
        : switch (_weather) {
            StageWeather.rain || StageWeather.thunder => EffectKind.rain,
            StageWeather.snow => EffectKind.snow,
            StageWeather.clouds => EffectKind.clouds,
            StageWeather.clear => null,
          };
    if (kind != null) {
      _effects.play(EffectLook(
          kind: kind,
          intensity: _strength.value,
          mood: _mood,
          style: _style,
          palette: effectPalette(kind, _colours, mood: _mood)));
    }
    if (_weather == StageWeather.thunder) _thunder();
    unawaited(_applyLights());
  }

  void _thunder() {
    _game.root.add(ThunderFlash(
      strength: _strength,
      style: _style,
      reduceMotion: _reduceMotion,
      bolt: const ui.Offset(StageGeometry.width * 0.62, 40),
      // The whole stage shakes: the graded scenery and its glows, effects and particles.
      onShake: (dx) => _game.root.position.x = dx,
    ));
  }

  void _particles(DirectedKind kind) {
    final boxes = _game.figureBoxes;
    if (boxes.length < 3) return;
    final c = switch (kind) {
      DirectedKind.magic => DirectedParticles(
          kind: kind,
          from: boxes[0].centerRight - ui.Offset(0, boxes[0].height * 0.15),
          to: boxes[2].center,
          strength: _strength,
          style: _style,
          mood: _mood,
          budget: _budget,
          reduceMotion: _reduceMotion),
      DirectedKind.impact => DirectedParticles(
          kind: kind,
          from: ui.Offset(boxes[1].left, boxes[1].bottom - 30),
          directionDeg: 200,
          strength: _strength,
          style: _style,
          mood: _mood,
          budget: _budget,
          reduceMotion: _reduceMotion),
      DirectedKind.smoke => DirectedParticles(
          kind: kind,
          from: ui.Offset(
              (boxes[1].right + boxes[2].left) / 2, boxes[2].bottom - 10),
          directionDeg: 0,
          strength: _strength,
          style: _style,
          mood: _mood,
          budget: _budget,
          reduceMotion: _reduceMotion),
    };
    _game.particles.add(c);
  }

  /// Plays a transition: the show's start (from dark), a scene change (to the next backdrop),
  /// or the end (to dark; tap "Start" to come back).
  void _playTransition(TransitionPhase phase, {TransitionKind? kind}) {
    _game.dropTransitions();
    final look = (
      kind: kind ?? _transition,
      pace: _pace,
      colour: _tColour,
      softness: _softness,
    );
    final centre = _game.figureBoxes.isEmpty
        ? const ui.Offset(0.5, 0.55)
        : ui.Offset(_game.figureBoxes[1].center.dx / StageGeometry.width,
            _game.figureBoxes[1].center.dy / StageGeometry.height);
    var kindNow = look.kind;
    if (!kindNow.start && phase != TransitionPhase.between) {
      kindNow = TransitionKind.fade;
    }
    _game.cover.add(StageTransition(
      look: (
        kind: kindNow,
        pace: look.pace,
        colour: look.colour,
        softness: look.softness
      ),
      phase: phase,
      colour: _coverColour,
      program: _transitionProgram,
      centre: centre,
      onMiddle: () {
        final i = _backdrops.indexOf(_backdrop);
        _backdrop = _backdrops[(i + 1) % _backdrops.length];
        if (kindNow == TransitionKind.crossFade) _game.keepOldBackdrop();
        unawaited(_applyBackdrop());
      },
      onCrossFade: (o) => _game.oldOpacity = o,
    ));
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
        'particles ${_budget.used} · grade ${_game.grade.usesShader ? 'shader' : 'flat'}';
  }

  Future<void> _wait(double seconds) =>
      Future<void>.delayed(Duration(milliseconds: (seconds * 1000).round()));

  /// Resets the lab to the plain stage: day-neutral, no weather, no speaker, focus or light.
  Future<void> _reset() async {
    _game.dropTransitions();
    _effects.stopAll();
    _time = SkyTime.neutral;
    _air = SceneWeather.clear;
    _speaker = null;
    _focus = null;
    _lightOn = null;
    _rainbow = false;
    _applyWeather();
    await _applyLights();
  }

  Future<void> _setBackdrop(String label) async {
    final b = _backdrops.where((b) => b.label == label).firstOrNull;
    if (b == null) return;
    _backdrop = b;
    await _applyBackdrop();
  }

  /// Measures the looks one by one and the worst combination, 4 s each after 1.5 s to settle.
  Future<List<BenchCase>> _bench() async {
    final measured = <BenchCase>[];
    await _wait(2);
    final cases = <String, Future<void> Function()>{
      'idle': () async {},
      'glows day (sun, corner sky)': () async {
        _time = SkyTime.day;
        await _applyLights();
      },
      'night flat (curve 0) + glows + corner moon and stars': () async {
        _time = SkyTime.night;
        _curve = 0;
        await _applyLights();
      },
      'night by brightness (shader grade) + glows': () async {
        _time = SkyTime.night;
        _curve = 0.7;
        await _applyLights();
      },
      'night crayon (hatched grade, crayon glows)': () async {
        _time = SkyTime.night;
        _style = EffectStyle.crayon;
        await _applyLights();
      },
      'mask glow (night)': () async {
        _time = SkyTime.night;
        _maskGlow = true;
        await _applyLights();
      },
      'speaker spotlight': () async {
        _speaker = 1;
        _cue = ShadeCue.spotlight;
        await _applyLights();
      },
      'directed light (night)': () async {
        _time = SkyTime.night;
        _lightOn = 2;
        await _applyLights();
      },
      'magic stream (repeated)': () async => _particles(DirectedKind.magic),
      'impact (repeated)': () async => _particles(DirectedKind.impact),
      'smoke (repeated)': () async => _particles(DirectedKind.smoke),
      'stormy (rain, thunder, grade)': () async {
        _air = SceneWeather.stormy;
        _applyWeather();
      },
      'sunny (grade + golden shimmer)': () async {
        _time = SkyTime.day;
        _air = SceneWeather.sunny;
        _applyWeather();
      },
      'foggy (grade + fog layers + clouds)': () async {
        _time = SkyTime.day;
        _air = SceneWeather.foggy;
        _applyWeather();
      },
      'rainbow': () async {
        _rainbow = true;
        await _applyLights();
      },
      'transition paper dissolve (repeated)': () async => _playTransition(
          TransitionPhase.start,
          kind: TransitionKind.paperDissolve),
      'transition iris (repeated)': () async =>
          _playTransition(TransitionPhase.start, kind: TransitionKind.iris),
      'worst: crayon night foggy grade + fog + mask glows + speaker + directed light + rain + snow + magic + smoke + rainbow, 300 cap':
          () async {
        _time = SkyTime.night;
        _style = EffectStyle.crayon;
        _maskGlow = true;
        _speaker = 1;
        _cue = ShadeCue.spotlight;
        _lightOn = 2;
        _rainbow = true;
        _strength = LightStrength.strong;
        _air = SceneWeather.foggy;
        _applyWeather();
        _effects.play(EffectLook(
            kind: EffectKind.rain, intensity: 1, style: EffectStyle.crayon));
        _effects.play(EffectLook(
            kind: EffectKind.snow, intensity: 1, style: EffectStyle.crayon));
        _particles(DirectedKind.magic);
        _particles(DirectedKind.smoke);
      },
    };
    for (final MapEntry(key: name, value: setUp) in cases.entries) {
      if (!mounted) break; // closed while measuring
      await _reset();
      _style = EffectStyle.paper;
      _maskGlow = false;
      _strength = LightStrength.normal;
      await _wait(2);
      await setUp();
      await _wait(1.5);
      _timings.clear();
      var peak = _budget.used;
      for (var i = 0; i < 8; i++) {
        await _wait(0.5);
        peak = math.max(peak, _budget.used);
        if (i.isOdd) {
          if (name.contains('magic')) _particles(DirectedKind.magic);
          if (name.contains('impact')) _particles(DirectedKind.impact);
          if (name.contains('smoke') && i == 5) _particles(DirectedKind.smoke);
          if (name.contains('thunder') && i == 3) _thunder();
          if (name.contains('dissolve')) {
            _playTransition(TransitionPhase.start,
                kind: TransitionKind.paperDissolve);
          }
          if (name.contains('iris')) {
            _playTransition(TransitionPhase.start, kind: TransitionKind.iris);
          }
        }
      }
      final build = _stats([for (final t in _timings) _ms(t.buildDuration)]);
      final raster = _stats([for (final t in _timings) _ms(t.rasterDuration)]);
      measured.add(benchCaseOfTimings('lighting', name, _timings));
      // ignore: avoid_print
      print('LIGHTING_BENCH ${jsonEncode({
            'case': name,
            'frames': _timings.length,
            'peakParticles': peak,
            'gradeShader': _game.grade.usesShader,
            'build': [build.p50, build.p90, build.max],
            'raster': [raster.p50, raster.p90, raster.max],
          })}');
    }
    // ignore: avoid_print
    print('LIGHTING_BENCH done');
    return measured;
  }

  /// Writes the stage as it is now to `<LIGHTING_SHOTS>/<name>.png` (the folder of the
  /// `LIGHTING_SHOTS` define, else `lighting-shots/` in the app's documents folder): the exact
  /// frame, without the log's delay a host screenshot has.
  Future<void> _capture(String name) async {
    await SchedulerBinding.instance.endOfFrame;
    final boundary = _shotKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (png == null) return;
    final dir = _shotsDefine.isNotEmpty
        ? Directory(_shotsDefine)
        : Directory(
            '${(await getApplicationDocumentsDirectory()).path}/lighting-shots');
    final file = File(
        '${dir.path}/${name.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-')}.png');
    await file.create(recursive: true);
    await file.writeAsBytes(png.buffer.asUint8List());
  }

  final GlobalKey _shotKey = GlobalKey();

  /// Shows every look, pausing the stage for a screenshot.
  Future<void> _tour() async {
    await _wait(2.5);
    final only = _onlyDefine.isEmpty ? null : _onlyDefine.split(',');
    Future<void> hold(String name) async {
      if (only != null && !only.any(name.startsWith)) return;
      _game.pauseEngine();
      await _capture(name);
      // ignore: avoid_print
      print('LIGHTING_TOUR $name');
      await _wait(0.3);
      _game.resumeEngine();
    }

    Future<void> show(String name, Future<void> Function() setUp,
        {double settle = 2.2}) async {
      if (only != null && !only.any(name.startsWith)) return;
      await _reset();
      await _wait(1.3);
      await setUp();
      await _wait(settle);
      await hold(name);
    }

    // 1 Glows per kind, day and night, paper and crayon (the demo meadow's sun; the kitchen's
    // lamp and candle; the night camp's fire, moon and stars).
    for (final backdrop in [
      'Demo meadow',
      'boy-in-the-kitchen',
      'night-camp-with-moon'
    ]) {
      if (!_backdrops.any((b) => b.label == backdrop)) continue;
      await _setBackdrop(backdrop);
      for (final style in EffectStyle.values) {
        for (final time in SkyTime.values) {
          await show('glow-$backdrop-${time.name}-${style.name}', () async {
            _style = style;
            _time = time;
            await _applyLights();
          });
        }
      }
      _style = EffectStyle.paper;
      await show('glow-$backdrop-night-mask', () async {
        _time = SkyTime.night;
        _maskGlow = true;
        await _applyLights();
      });
      _maskGlow = false;
      for (final strength in LightStrength.values) {
        await show('glow-$backdrop-night-${strength.name}', () async {
          _time = SkyTime.night;
          _strength = strength;
          await _applyLights();
        });
      }
      _strength = LightStrength.normal;
    }
    // 2 The corner moon and sun on paper.
    await _setBackdrop('Paper');
    for (final time in [SkyTime.day, SkyTime.night]) {
      await show('corner-${time.name}', () async {
        _time = time;
        await _applyLights();
      });
    }
    // 3 Night by brightness: flat multiply vs. by brightness, paper and crayon.
    for (final backdrop in [
      'Demo meadow',
      'sea-animals-in-tanks',
      'boy-in-the-kitchen'
    ]) {
      if (!_backdrops.any((b) => b.label == backdrop)) continue;
      await _setBackdrop(backdrop);
      for (final curve in [0.0, 0.7, 1.0]) {
        await show('night-curve-$backdrop-$curve', () async {
          _time = SkyTime.night;
          _curve = curve;
          _glowsOn = false;
          _cornerOn = false;
          await _applyLights();
        });
      }
      await show('night-curve-$backdrop-0.7-crayon', () async {
        _time = SkyTime.night;
        _curve = 0.7;
        _style = EffectStyle.crayon;
        _glowsOn = false;
        _cornerOn = false;
        await _applyLights();
      });
      _glowsOn = true;
      _cornerOn = true;
      _style = EffectStyle.paper;
    }
    // 4 The scene weather (revision 3): every kind by day on the demo meadow, the gentle ones
    // in crayon and on a real sheet, the night with each; then the mood presets.
    await _setBackdrop('Demo meadow');
    for (final weather in SceneWeather.values) {
      await show('weather-day-${weather.name}', () async {
        _time = SkyTime.day;
        _air = weather;
        _applyWeather();
      }, settle: weather == SceneWeather.stormy ? 0.16 : 2.6);
    }
    for (final weather in [
      SceneWeather.sunny,
      SceneWeather.cloudy,
      SceneWeather.foggy
    ]) {
      await show('weather-day-${weather.name}-crayon', () async {
        _time = SkyTime.day;
        _style = EffectStyle.crayon;
        _air = weather;
        _applyWeather();
      }, settle: 2.6);
    }
    _style = EffectStyle.paper;
    for (final weather in [
      SceneWeather.clear,
      SceneWeather.cloudy,
      SceneWeather.foggy,
      SceneWeather.rainy
    ]) {
      await show('weather-night-${weather.name}', () async {
        _time = SkyTime.night;
        _air = weather;
        _applyWeather();
      }, settle: 2.6);
    }
    final sheet = _backdrops
        .where((b) => b.label.startsWith('pony-under-a-rainbow'))
        .firstOrNull;
    if (sheet != null) {
      await _setBackdrop(sheet.label);
      for (final weather in [
        SceneWeather.clear,
        SceneWeather.sunny,
        SceneWeather.cloudy,
        SceneWeather.foggy
      ]) {
        await show('weather-sheet-${weather.name}', () async {
          _time = SkyTime.day;
          _air = weather;
          _applyWeather();
        }, settle: 2.6);
      }
      await _setBackdrop('Demo meadow');
    }
    await show('weather-day-foggy-looks-off', () async {
      _time = SkyTime.day;
      _air = SceneWeather.foggy;
      _weatherLooks = false;
      _applyWeather();
    }, settle: 2.6);
    await show('weather-day-rainy-looks-off', () async {
      _time = SkyTime.day;
      _air = SceneWeather.rainy;
      _weatherLooks = false;
      _applyWeather();
    }, settle: 2.6);
    _weatherLooks = true;
    for (final mood in EffectMood.values) {
      await show('mood-${mood.name}', () async {
        final m = moodLook(mood);
        _mood = mood;
        _time = SkyTime.day;
        _air = m.weather;
        _strength = m.glow;
        _applyWeather();
      }, settle: 2.6);
    }
    _mood = EffectMood.cheerful;
    _strength = LightStrength.normal;
    // 5 Thunder and the rainbow.
    for (final style in EffectStyle.values) {
      await show('rainbow-${style.name}', () async {
        _style = style;
        _rainbow = true;
        await _applyLights();
      }, settle: 2.6);
      await show('thunder-${style.name}', () async {
        _style = style;
        _thunder();
      }, settle: 0.05);
    }
    _style = EffectStyle.paper;
    // 6 The focus with each hint, on a figure and on the sun.
    for (final hint in FocusHint.values) {
      await show('focus-figure-${hint.name}', () async {
        _focus = 2;
        _hint = hint;
        await _applyLights();
      }, settle: 1.2);
    }
    await show('focus-sun-glow', () async {
      _focus = -1;
      _hint = FocusHint.glow;
      await _applyLights();
    }, settle: 1.2);
    // 7 The speaker: each cue's darkening, normal and strong; the narrator.
    for (final cue in [ShadeCue.spotlight, ShadeCue.glow]) {
      for (final strength in [LightStrength.normal, LightStrength.strong]) {
        await show('speaker-${cue.name}-${strength.name}', () async {
          _speaker = 1;
          _cue = cue;
          _strength = strength;
          await _applyLights();
        }, settle: 1.0);
      }
    }
    await show('speaker-spotlight-night', () async {
      _time = SkyTime.night;
      _speaker = 0;
      _cue = ShadeCue.spotlight;
      await _applyLights();
    });
    await show('speaker-narrator', () async {
      _speaker = -1;
      await _applyLights();
    }, settle: 1.0);
    _strength = LightStrength.normal;
    // 8 Directed coloured light, paper and crayon, by day and night.
    for (final style in EffectStyle.values) {
      for (final time in [SkyTime.neutral, SkyTime.night]) {
        await show('directed-light-${style.name}-${time.name}', () async {
          _style = style;
          _time = time;
          _lightOn = 2;
          _lightColour = 0xFFFFD27A;
          await _applyLights();
        });
      }
    }
    await show('directed-light-pink-night', () async {
      _time = SkyTime.night;
      _lightOn = 0;
      _lightColour = 0xFFFF7FC8;
      await _applyLights();
    });
    _lightColour = 0xFFFFD27A;
    // 9 Directed particles.
    for (final style in EffectStyle.values) {
      await show('particles-magic-${style.name}', () async {
        _style = style;
        _particles(DirectedKind.magic);
      }, settle: 0.9);
      await show('particles-impact-${style.name}', () async {
        _style = style;
        _particles(DirectedKind.impact);
      }, settle: 0.18);
      await show('particles-smoke-${style.name}', () async {
        _style = style;
        _particles(DirectedKind.smoke);
      }, settle: 2.4);
    }
    _style = EffectStyle.paper;
    // 10 Transitions, caught half way.
    for (final kind in TransitionKind.values) {
      final phase =
          kind.start ? TransitionPhase.start : TransitionPhase.between;
      await show('transition-${kind.name}', () async {
        _pace = TransitionPace.slow;
        _playTransition(phase, kind: kind);
      }, settle: phase == TransitionPhase.start ? 0.75 : 0.6);
    }
    _pace = TransitionPace.normal;
    // ignore: avoid_print
    print('LIGHTING_TOUR done');
  }

  /// Plays the transitions and the moving looks without pausing, for a screen recording.
  Future<void> _motion() async {
    await _wait(3);
    void mark(String name) {
      // ignore: avoid_print
      print('LIGHTING_MOTION $name');
    }

    final only = _onlyDefine.isEmpty ? null : _onlyDefine.split(',');
    bool wanted(String name) => only == null || only.any(name.startsWith);
    if (wanted('transitions')) {
      mark('transitions');
      for (final kind in TransitionKind.values) {
        await _reset();
        _transition = kind;
        if (kind.start) {
          mark('start-${kind.name}');
          _playTransition(TransitionPhase.start);
          await _wait(_pace.seconds + 0.8);
        }
        mark('between-${kind.name}');
        _playTransition(TransitionPhase.between);
        await _wait(_pace.seconds + 1.2);
        if (kind.start) {
          mark('end-${kind.name}');
          _playTransition(TransitionPhase.end);
          await _wait(_pace.seconds + 0.6);
        }
      }
      _game.dropTransitions();
      await _setBackdrop('Demo meadow');
    }
    if (wanted('looks')) {
      mark('looks');
      await _reset();
      _time = SkyTime.night;
      await _applyLights();
      await _wait(3);
      mark('speaker');
      for (final who in [0, 1, 2, -1]) {
        _speaker = who;
        await _applyLights();
        await _wait(1.6);
      }
      _speaker = null;
      await _applyLights();
      mark('particles');
      for (final kind in DirectedKind.values) {
        _particles(kind);
        await _wait(2.2);
      }
      mark('thunder');
      _air = SceneWeather.stormy;
      _applyWeather();
      await _wait(3);
    }
    // ignore: avoid_print
    print('LIGHTING_MOTION done');
  }

  @override
  Widget build(BuildContext context) {
    final stage = LayoutBuilder(builder: (context, constraints) {
      final box = StageGeometry.stageBox(constraints.biggest);
      return Stack(children: [
        Positioned.fromRect(
            rect: box,
            child: ClipRect(
                key: const ValueKey('lightingStage'),
                child: RepaintBoundary(
                    key: _shotKey, child: GameWidget(game: _game)))),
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
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 12)),
              ),
            ]),
          ),
          SizedBox(width: 340, child: Material(child: _controls(context))),
        ]),
      ),
    );
  }

  void _set(VoidCallback change) {
    setState(change);
    unawaited(_applyLights());
  }

  Widget _segments<T extends Enum>(
          String label, List<T> values, T value, void Function(T) onChanged) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          SizedBox(
              width: 72,
              child: Text(label, style: const TextStyle(fontSize: 12))),
          Expanded(
            child: Wrap(spacing: 4, runSpacing: 2, children: [
              for (final v in values)
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(v.name, style: const TextStyle(fontSize: 11)),
                  selected: v == value,
                  onSelected: (_) => onChanged(v),
                ),
            ]),
          ),
        ]),
      );

  Widget _figureChoice(String label, int? value, bool narrator,
          void Function(int?) onChanged) =>
      _segments<_Who>(
          label,
          [
            _Who.none,
            _Who.fox,
            _Who.owl,
            _Who.hedgehog,
            if (narrator) _Who.narrator else _Who.light,
          ],
          _Who.of(value),
          (w) => onChanged(w.index_));

  Widget _controls(BuildContext context) => ListView(
        padding: const EdgeInsets.all(8),
        children: [
          Row(children: [
            IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back)),
            const Text('Lighting lab', style: TextStyle(fontSize: 18)),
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
          _segments(
              'Time', SkyTime.values, _time, (v) => _set(() => _time = v)),
          _segments('Look', EffectStyle.values, _style,
              (v) => _set(() => _style = v)),
          _segments('Strength', LightStrength.values, _strength,
              (v) => _set(() => _strength = v)),
          _segments(
              'Mood', EffectMood.values, _mood, (v) => _set(() => _mood = v)),
          Row(children: [
            const SizedBox(
                width: 72,
                child: Text('Night by brightness',
                    style: TextStyle(fontSize: 12))),
            Expanded(
              child: Slider(
                value: _curve,
                divisions: 10,
                label: _curve.toStringAsFixed(1),
                onChanged: (v) => _set(() => _curve = v),
              ),
            ),
          ]),
          _segments('Weather', SceneWeather.values, _air, (v) {
            setState(() => _air = v);
            _applyWeather();
          }),
          SwitchListTile(
              dense: true,
              title: const Text('Weather looks (off: no tint, fog or shimmer)'),
              value: _weatherLooks,
              onChanged: (v) => _set(() => _weatherLooks = v)),
          TextButton(
              key: const ValueKey('moodLook'),
              onPressed: () {
                final m = moodLook(_mood);
                setState(() {
                  _air = m.weather;
                  _strength = m.glow;
                  _pace = m.pace;
                });
                _applyWeather();
              },
              child: const Text('Weather, glow and pace from the mood')),
          SwitchListTile(
              dense: true,
              title: const Text('Glows on light sources'),
              value: _glowsOn,
              onChanged: (v) => _set(() => _glowsOn = v)),
          SwitchListTile(
              dense: true,
              title: const Text('Glow follows the drawn shape (mask)'),
              value: _maskGlow,
              onChanged: (v) => _set(() => _maskGlow = v)),
          SwitchListTile(
              dense: true,
              title: const Text('Corner moon, sun and stars'),
              value: _cornerOn,
              onChanged: (v) => _set(() => _cornerOn = v)),
          SwitchListTile(
              dense: true,
              title: const Text('Rainbow'),
              value: _rainbow,
              onChanged: (v) => _set(() => _rainbow = v)),
          SwitchListTile(
              dense: true,
              title: const Text('Reduced motion'),
              value: _reduceMotion,
              onChanged: (v) => _set(() {
                    _reduceMotion = v;
                    _effects.reduceMotion = v;
                  })),
          const Divider(),
          _figureChoice(
              'Speaker', _speaker, true, (v) => _set(() => _speaker = v)),
          _segments(
              'Cue',
              ShadeCue.values.where((c) => c != ShadeCue.narrator).toList(),
              _cue,
              (v) => _set(() => _cue = v)),
          _figureChoice('Focus', _focus, false, (v) => _set(() => _focus = v)),
          _segments(
              'Hint', FocusHint.values, _hint, (v) => _set(() => _hint = v)),
          _figureChoice('Light on', _lightOn, false,
              (v) => _set(() => _lightOn = v == -1 ? null : v)),
          Wrap(spacing: 6, children: [
            for (final c in const [
              0xFFFFD27A,
              0xFFFF7FC8,
              0xFF7FC8FF,
              0xFF8BE08B
            ])
              GestureDetector(
                onTap: () => _set(() => _lightColour = c),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                      color: Color(c),
                      border: Border.all(
                          width: c == _lightColour ? 3 : 1,
                          color: Colors.black54)),
                ),
              ),
          ]),
          const Divider(),
          Wrap(spacing: 6, runSpacing: 4, children: [
            OutlinedButton(
                onPressed: () => _particles(DirectedKind.magic),
                child: const Text('Magic')),
            OutlinedButton(
                onPressed: () => _particles(DirectedKind.impact),
                child: const Text('Impact')),
            OutlinedButton(
                onPressed: () => _particles(DirectedKind.smoke),
                child: const Text('Smoke')),
            OutlinedButton(onPressed: _thunder, child: const Text('Thunder')),
          ]),
          const Divider(),
          _segments('Transition', TransitionKind.values, _transition,
              (v) => setState(() => _transition = v)),
          _segments('Pace', TransitionPace.values, _pace,
              (v) => setState(() => _pace = v)),
          _segments('Colour', TransitionColour.values, _tColour,
              (v) => setState(() => _tColour = v)),
          _segments('Edge', TransitionSoftness.values, _softness,
              (v) => setState(() => _softness = v)),
          Wrap(spacing: 6, children: [
            FilledButton(
                onPressed: () => _playTransition(TransitionPhase.start),
                child: const Text('Start')),
            FilledButton(
                onPressed: () => _playTransition(TransitionPhase.between),
                child: const Text('Next scene')),
            FilledButton(
                onPressed: () => _playTransition(TransitionPhase.end),
                child: const Text('End')),
          ]),
          const Divider(),
          Wrap(spacing: 6, children: [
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
        ],
      );
}

/// Who a choice points at: none, one of the three figures, the narrator (speaker) or the first
/// light source (focus).
enum _Who {
  none,
  fox,
  owl,
  hedgehog,
  narrator,
  light;

  /// The lab's value: null for none, the figure index, -1 for the narrator or the light source.
  int? get index_ => switch (this) {
        none => null,
        fox => 0,
        owl => 1,
        hedgehog => 2,
        narrator || light => -1,
      };

  static _Who of(int? value) => switch (value) {
        null => none,
        0 => fox,
        1 => owl,
        2 => hedgehog,
        _ => narrator,
      };
}
