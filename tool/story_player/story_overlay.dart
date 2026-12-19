// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:kritzel_theater/features/theater/presentation/effects/effect_look.dart';
import 'package:kritzel_theater/features/theater/presentation/effects/effect_palette.dart';
import 'package:kritzel_theater/features/theater/presentation/effects/stage_effects.dart';
import 'package:kritzel_theater/features/theater/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'bundle.dart';

/// How the story overlay plays a story's requested effects.
final class OverlayOptions {
  const OverlayOptions({
    this.style = EffectStyle.paper,
    this.mood = EffectMood.cheerful,
    this.wishes = true,
  });

  final EffectStyle style;
  final EffectMood mood;

  /// Whether the scenes' stage wishes play too (at the scene start).
  final bool wishes;
}

/// The stage kind an inventory kind plays as; null for figure kinds and unmapped ones.
EffectKind? stageKindOf(String kind) => switch (kind) {
      'sparkle' => EffectKind.sparkle,
      'night' => EffectKind.night,
      'day' => EffectKind.day,
      'light' => EffectKind.light,
      'rain' => EffectKind.rain,
      'wind' => EffectKind.wind,
      'clouds' => EffectKind.clouds,
      'snow' => EffectKind.snow,
      _ => null,
    };

/// One timed play of the overlay: at [at] seconds after the scene began, [kinds] start (or stop,
/// for "rain stops"), shown with [label].
typedef OverlayCue = ({
  double at,
  List<EffectKind> kinds,
  bool stops,
  String label
});

/// The overlay's timed plays for [scene] with [options], in time order from the scene start: its
/// stage wishes (when switched on) once the transition is done, its requested effect steps at
/// their rough time.
List<OverlayCue> overlayCues(SceneEffects scene, OverlayOptions options) => [
      if (options.wishes)
        for (final w in scene.wishes)
          (
            at: scene.transitionSeconds,
            kinds: [...w.kinds.map(stageKindOf).nonNulls],
            stops: false,
            label: 'wish: ${w.text}',
          ),
      for (final s in scene.steps)
        (
          at: scene.transitionSeconds + s.atSeconds,
          kinds: s.target == 'stage'
              ? [...s.kinds.map(stageKindOf).nonNulls]
              : [
                  if (s.kinds.contains('sparkle')) EffectKind.sparkle,
                ],
          stops: RegExp(r'stop|hört auf|vorbei').hasMatch(s.text.toLowerCase()),
          label: '${s.who}: ${s.text}',
        ),
    ]..sort((a, b) => a.at.compareTo(b.at));

/// The story overlay's stage: transparent, over the theater's stage box. It follows the scene
/// the show is in (through the theater's probe), ends its effects when a scene begins and plays
/// the scene's cues ([overlayCues]) at their rough time from the scene start (an approximation:
/// the line lengths are estimated).
///
/// With [playEffects] off (a story in format v2 or later, whose stage plays its own effect steps
/// and ends them at every scene change) the cues only show as a label: the wishes' kinds are
/// keyword guesses ("der Regen ist vorbei" names rain) that would play over, and against, the
/// stage's own effects. On (an older story, whose stage plays no effects) figure effects can't
/// reach the show's figures; they only show as a label too.
class StoryOverlayGame extends FlameGame {
  StoryOverlayGame(this.scenes, this.palettes, this.options,
      {this.playEffects = true})
      : super(
          camera: CameraComponent.withFixedResolution(
              width: StageGeometry.width, height: StageGeometry.height),
        );

  final List<SceneEffects> scenes;
  final List<DrawingColour> Function(String? plate) palettes;
  final OverlayOptions options;

  /// Whether the cues play their effects (else they only show as a label).
  final bool playEffects;
  final StageEffects effects = StageEffects();
  final ValueNotifier<String> label = ValueNotifier('');

  /// The show's stage, read for its scene (a debug tool may use the test probe).
  // ignore: invalid_use_of_visible_for_testing_member
  TheaterProbe? probe;
  int? _scene;
  double _clock = 0;
  List<OverlayCue> _cues = const [];
  int _next = 0;

  @override
  ui.Color backgroundColor() => const ui.Color(0x00000000);

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    effects
      ..program = await loadLightShader()
      ..devicePixelRatio =
          ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
    // Both layers over the stage: the overlay can't reach between the scenery and the figures.
    world.addAll([effects.back, effects.front]);
  }

  @override
  void update(double dt) {
    super.update(dt);
    final scene = probe?.sceneIndex;
    if (scene != _scene) {
      _scene = scene;
      _startScene(scene);
    }
    _clock += dt;
    while (_next < _cues.length && _cues[_next].at <= _clock) {
      _fire(_cues[_next++]);
    }
  }

  void _startScene(int? index) {
    effects.stopAll();
    _clock = 0;
    _next = 0;
    final scene = index == null
        ? null
        : scenes.where((s) => s.scene == index).firstOrNull;
    if (scene == null) {
      _cues = const [];
      return;
    }
    _cues = overlayCues(scene, options);
  }

  void _fire(OverlayCue cue) {
    label.value = cue.label;
    if (!playEffects) return;
    final colours =
        palettes(scenes.where((s) => s.scene == _scene).firstOrNull?.plate);
    if (cue.stops) {
      // "rain stops, sun shines": the weather named stops, a light named starts.
      final lower = cue.label.toLowerCase();
      for (final (kind, words) in [
        (EffectKind.rain, 'rain|regen'),
        (EffectKind.wind, 'wind'),
        (EffectKind.snow, 'snow|schnee'),
      ]) {
        if (RegExp(words).hasMatch(lower)) effects.stop(kind);
      }
    }
    for (final kind in cue.kinds) {
      if (cue.stops && !kind.isLight && kind != EffectKind.sparkle) continue;
      effects.play(EffectLook(
        kind: kind,
        style: options.style,
        mood: options.mood,
        // A sparkle on a figure plays over the stage: the overlay doesn't know where the
        // figure stands.
        palette: effectPalette(kind, colours, mood: options.mood),
      ));
    }
  }
}

/// A story on the theater's stage with its requested stage effects layered over it (played, or
/// for a story whose stage plays its own effects only labelled: [playEffects]).
class StoryWithEffects extends StatefulWidget {
  const StoryWithEffects({
    super.key,
    required this.theater,
    required this.scenes,
    required this.bundle,
    required this.options,
    this.playEffects = true,
  });

  /// Builds the theater screen with the probe callback.
  // ignore: invalid_use_of_visible_for_testing_member
  final Widget Function(void Function(TheaterProbe probe) onProbe) theater;
  final List<SceneEffects> scenes;
  final Bundle bundle;
  final OverlayOptions options;
  final bool playEffects;

  @override
  State<StoryWithEffects> createState() => _StoryWithEffectsState();
}

class _StoryWithEffectsState extends State<StoryWithEffects> {
  late final StoryOverlayGame _game = StoryOverlayGame(
      widget.scenes, widget.bundle.palette, widget.options,
      playEffects: widget.playEffects);

  @override
  void dispose() {
    _game.label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        widget.theater((probe) => _game.probe = probe),
        LayoutBuilder(builder: (context, constraints) {
          final box = StageGeometry.stageBox(constraints.biggest);
          return Stack(children: [
            Positioned.fromRect(
              rect: box,
              child: IgnorePointer(
                  child: ClipRect(
                      key: const ValueKey('effectsOverlay'),
                      child: GameWidget(game: _game))),
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: IgnorePointer(
                child: ValueListenableBuilder<String>(
                  valueListenable: _game.label,
                  builder: (context, text, _) => text.isEmpty
                      ? const SizedBox.shrink()
                      : Container(
                          constraints: const BoxConstraints(maxWidth: 360),
                          padding: const EdgeInsets.all(6),
                          color: const Color(0x99000000),
                          child: Text(text,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  decoration: TextDecoration.none)),
                        ),
                ),
              ),
            ),
          ]);
        }),
      ]);
}
