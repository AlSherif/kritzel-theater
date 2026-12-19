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
typedef _Cue = ({double at, List<EffectKind> kinds, bool stops, String label});

/// The story overlay's stage: transparent, over the theater's stage box. It follows the scene
/// the show is in (through the theater's probe) and plays the scene's requested stage effects at
/// their rough time from the scene start (an approximation: the line lengths are estimated).
/// Figure effects can't reach the show's figures before the format change; they only show as a
/// label.
class StoryOverlayGame extends FlameGame {
  StoryOverlayGame(this.scenes, this.palettes, this.options)
      : super(
          camera: CameraComponent.withFixedResolution(
              width: StageGeometry.width, height: StageGeometry.height),
        );

  final List<SceneEffects> scenes;
  final List<DrawingColour> Function(String? plate) palettes;
  final OverlayOptions options;
  final StageEffects effects = StageEffects();
  final ValueNotifier<String> label = ValueNotifier('');

  /// The show's stage, read for its scene (a debug tool may use the test probe).
  // ignore: invalid_use_of_visible_for_testing_member
  TheaterProbe? probe;
  int? _scene;
  double _clock = 0;
  List<_Cue> _cues = const [];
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
    _cues = [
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
  }

  void _fire(_Cue cue) {
    label.value = cue.label;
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

/// A story on the theater's stage with its requested stage effects layered over it.
class StoryWithEffects extends StatefulWidget {
  const StoryWithEffects({
    super.key,
    required this.theater,
    required this.scenes,
    required this.bundle,
    required this.options,
  });

  /// Builds the theater screen with the probe callback.
  // ignore: invalid_use_of_visible_for_testing_member
  final Widget Function(void Function(TheaterProbe probe) onProbe) theater;
  final List<SceneEffects> scenes;
  final Bundle bundle;
  final OverlayOptions options;

  @override
  State<StoryWithEffects> createState() => _StoryWithEffectsState();
}

class _StoryWithEffectsState extends State<StoryWithEffects> {
  late final StoryOverlayGame _game =
      StoryOverlayGame(widget.scenes, widget.bundle.palette, widget.options);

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
