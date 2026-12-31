// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show AudienceLimits;
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/weather/domain/effect_looks_lab.dart';
import 'package:material_ui/material_ui.dart';

/// The effect ids lab (plan effects-round-2, T9): the real stage on the demo meadow with three
/// roles, and every effect id the theater's definitions declare as a chip; a tap plays it (a
/// figure effect on the fox, a light from the scene, a shadow area around the owl), "End all"
/// ends every lasting effect. A row of times sets the scene's light (day, sunset, night, the
/// dark room); a trail's fox walks to and fro; "New looks" builds the stage with the looks of plan
/// effect-looks. For watching each effect by eye; "Measure all" measures them through
/// `LightsBench(round2: true)`.
class EffectIdsLab extends StatefulWidget {
  const EffectIdsLab({super.key});

  @override
  State<EffectIdsLab> createState() => _EffectIdsLabState();
}

const _fox = RoleId('fox');
const _owl = RoleId('owl');
const _hedgehog = RoleId('hedgehog');

Scene _scene(LookId time) => Scene(
      id: 'lab',
      transition: const Cut(),
      backdrop: const ImageBackdrop(DrawingRef('demo-meadow')),
      look: SceneLook(time: time, weather: LookIds.clear),
      onStage: const [
        Placement(role: _fox, at: StagePoint(0.25, 0.85)),
        Placement(role: _owl, at: StagePoint(0.55, 0.8)),
        Placement(
            role: _hedgehog, at: StagePoint(0.8, 0.88), facing: Facing.left),
      ],
      timeline: const [WaitStep(Duration(milliseconds: 100))],
    );

class _EffectIdsLabState extends State<EffectIdsLab> {
  TheaterGame? _game;
  LookCatalog? _catalog;
  String _last = '';
  bool _newLooks = false;

  @override
  void initState() {
    super.initState();
    unawaited(SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]));
    unawaited(_load());
  }

  @override
  void dispose() {
    EffectLooksLab.newLooks = false;
    unawaited(SystemChrome.setPreferredOrientations(const []));
    super.dispose();
  }

  Future<void> _load() async {
    final texts = {
      for (final name in lookFileNames)
        name: await rootBundle.loadString('$lookAssetDir/$name'),
    };
    final catalog = lookCatalogOf(texts);
    EffectLooksLab.newLooks = _newLooks;
    final game = TheaterGame(
      cast: const [
        CastMember(id: _fox, name: 'Fox', figure: FigureRef('demo-fox')),
        CastMember(id: _owl, name: 'Owl', figure: FigureRef('demo-owl')),
        CastMember(
            id: _hedgehog,
            name: 'Hedgehog',
            figure: FigureRef('demo-hedgehog')),
      ],
      scenes: [_scene(LookIds.day)],
      images: const DemoImages(),
      // The lab shows every variant as written, the scary ones too (a harness, no audience).
    )..useLooks(catalog, limits: AudienceLimits.asWritten);
    setState(() {
      _catalog = catalog;
      _game = game;
    });
    await game.loaded;
    await game.beginScene(0, _scene(LookIds.day));
  }

  void _play(EffectEntry entry) {
    final game = _game;
    if (game == null) return;
    setState(() => _last = entry.id.id);
    if (entry.on == EffectPlace.figure) {
      unawaited(game.animate(FigureEffectStep(_fox, entry.id)));
      if (entry.id.category == 'trail') unawaited(_walk(game));
      return;
    }
    final category = entry.id.category;
    unawaited(game.effect(StageEffectStep(entry.id,
        target: _atOwl.contains(category) ? _owl : null)));
  }

  /// The categories whose effects play around the owl.
  static const _atOwl = {
    'shadow',
    'magic',
    'fire',
    'dust',
    'smoke',
    'sparks',
    'impact',
  };

  /// The fox walks to and fro, so its trail shows.
  Future<void> _walk(TheaterGame game) async {
    for (final x in const [0.75, 0.25]) {
      await game.animate(MoveStep(_fox, StagePoint(x, 0.85),
          duration: const Duration(seconds: 2)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = _game, catalog = _catalog;
    final entries = catalog?.effects.entries ?? const <EffectEntry>[];
    return MediaQuery(
      // The emulators run with animations off, which the stage reads as reduced motion.
      data: MediaQuery.of(context).copyWith(disableAnimations: false),
      child: Scaffold(
        appBar: AppBar(title: Text('Effect ids (${entries.length}) $_last')),
        body: game == null
            ? const Center(child: CircularProgressIndicator())
            : Row(children: [
                Expanded(
                    flex: 3,
                    child: GameWidget(key: ObjectKey(game), game: game)),
                Expanded(
                  flex: 2,
                  child: ListView(padding: const EdgeInsets.all(8), children: [
                    Wrap(spacing: 6, children: [
                      for (final time in const [
                        'day',
                        'sunset',
                        'night',
                        'moonlitNight',
                        'darkRoom'
                      ])
                        ActionChip(
                            label: Text(time),
                            onPressed: () => unawaited(
                                game.beginScene(0, _scene(LookId(time))))),
                      FilterChip(
                          key: const ValueKey('newLooks'),
                          label: const Text('New looks'),
                          selected: _newLooks,
                          onSelected: (on) {
                            _newLooks = on;
                            unawaited(_load());
                          }),
                      ActionChip(
                          key: const ValueKey('endAll'),
                          label: const Text('End all'),
                          onPressed: () =>
                              unawaited(game.effect(const StageEffectEnd()))),
                    ]),
                    const Divider(),
                    Wrap(spacing: 6, runSpacing: 2, children: [
                      for (final entry in entries)
                        ActionChip(
                            key: ValueKey('effect:${entry.id.id}'),
                            label: Text(entry.id.id),
                            onPressed: () => _play(entry)),
                    ]),
                  ]),
                ),
              ]),
      ),
    );
  }
}
