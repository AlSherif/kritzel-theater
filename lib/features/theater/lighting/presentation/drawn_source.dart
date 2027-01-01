// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show
        AmbientSource,
        CanvasBackdrop,
        DrawingRef,
        FigureRef,
        FigureTarget,
        ImageBackdrop,
        LightSourceTarget,
        LightTarget,
        PointTarget,
        RoleTarget;

import '../../effects/effects.dart';
import '../domain/stage_light_source.dart';
import 'lights_now.dart';
import 'lit_backdrop.dart';
import 'plate_sky_cover.dart';

/// A drawn light source of the scene: what it is, where it stands in its view (stage units,
/// relative to the view), the layer or canvas item that shows it (null: painted on the drawing),
/// and the glow drawn for it now.
final class DrawnSource {
  DrawnSource(this.light, this._box,
      {this.item, this.figure, this.cover, this.stepOnly = false});

  final LightWords light;

  /// A scenery figure without a light word: it glows only while a glow step lights it.
  final bool stepOnly;

  /// Where it stands now (a sun or moon layer travels its arc in a change of time).
  ui.Rect get box => _box;
  ui.Rect _box;
  final SpriteComponent? item;
  final FigureRef? figure;

  /// The sky over a sun, moon or star painted on the drawing, which hides it like a layer's
  /// opacity does.
  final PlateSkyCover? cover;

  /// Whether the lights have set [cover] once.
  bool _coverSet = false;

  /// How far it shows now (0..1): a layer's or canvas item's opacity, a painted sky body's cover;
  /// anything else painted on the drawing always shows.
  double get shown => item?.opacity ?? (1 - (cover?.hidden ?? 0));

  /// Whether it shows now: the one answer for everything that depends on a drawn body being
  /// seen (review of the lighting code, S4).
  bool get shows => shown >= 0.5;

  LightSourceKind get kind => lightKindOf(light.kind);
  LightWordKind get wordKind => lightWordKind(light.kind);

  /// Whether it is a light source of [kind] (not a rainbow, a magic light or plain scenery).
  bool isA(LightSourceKind kind) =>
      !stepOnly && wordKind == LightWordKind.source && this.kind == kind;

  /// The kind a light source target names it by (`otherLight` for `other_light` and words
  /// outside the list; `rainbow` and `magic` as they are).
  String get targetKind => switch (wordKind) {
        LightWordKind.source =>
          kind == LightSourceKind.otherLight ? 'otherLight' : kind.name,
        _ => light.kind,
      };

  // --- Hiding -----------------------------------------------------------------------------------

  /// Shows or hides it a step of [dt] further, by what the time shows ([LightsNow.shows]).
  void fade(LightsNow now, double dt) {
    final target = now.shows(light.kind) ? 1.0 : 0.0;
    // A sun, moon or star painted on the drawing hides under its cover of sky (owner,
    // 2026-12-31: "the sun should not be visible at night even a drawn one").
    // Its patch is read after the view is built: the first time it is there, it stands as
    // the time has it at once, as a layer does at a scene's start (code review).
    if (cover case final cover? when cover.ready) {
      cover.hidden =
          _coverSet ? 1 - now.toward(1 - cover.hidden, target, dt) : 1 - target;
      _coverSet = true;
    }
    if (item case final item?) {
      item.opacity = now.toward(item.opacity, target, dt);
    }
  }

  // --- Travelling -------------------------------------------------------------------------------

  /// Where its layer stood before it travelled; null: at its drawn place.
  ({Vector2 position, ui.Rect box})? _home;

  /// Its place in the drawing: [box], or where it stood before a change of time moved it.
  ui.Rect get drawnBox => _home?.box ?? box;

  /// Moves its layer so that its middle stands at [to] (relative to the view).
  void travelTo(ui.Offset to) {
    final item = this.item;
    if (item == null) return;
    final home = _home ??= (position: item.position.clone(), box: box);
    final delta = to - home.box.center;
    item.position = home.position + Vector2(delta.dx, delta.dy);
    _moveBox(home.box.shift(delta));
  }

  /// Puts a travelled layer back at its drawn place (a new scene).
  void goHome() {
    final home = _home;
    if (home == null) return;
    item?.position = home.position;
    _moveBox(home.box);
    _home = null;
  }

  void _moveBox(ui.Rect box) {
    _box = box;
    if (_glow case final LightGlow glow) glow.box = box;
  }

  // --- Its glow ---------------------------------------------------------------------------------

  Component? _glow;
  String? _glowKey;

  /// The light glow it has by the scene's look, before a speaker's light shades it; null: none,
  /// or a magic glow.
  GlowLook? get base => _base;
  GlowLook? _base;

  /// The glow drawn for it now (not one that fades out); null: none.
  Component? get glow => switch (_glow) {
        final Fading glow when glow.stopping => null,
        final glow => glow,
      };

  /// Glows as [wanted] in [layer]: a light glow ([GlowLook]), a magic glow ([MagicGlowLook]) or
  /// not at all (null). [seed] keeps its twinkle its own.
  void glowAs(Object? wanted,
      {required Component layer,
      required int seed,
      required bool reduceMotion}) {
    switch (wanted) {
      case null:
        endGlow();
        _glow = null;
        _base = null;
        _glowKey = null;
      case final GlowLook look:
        if (_glow case final LightGlow glow when !glow.stopping) {
          glow.look = look;
        } else {
          endGlow();
          // Its own handle on the item's image: the scene's drawings may dispose theirs while
          // this glow still fades out.
          final image = item?.sprite?.image.clone();
          layer.add(_glow = LightGlow(
            look: look,
            box: box,
            mask: image,
            mirrored: (item?.scale.x ?? 1) < 0,
            reduceMotion: reduceMotion,
            seed: seed,
          ));
        }
        _base = look;
        _glowKey = null;
      case final MagicGlowLook look:
        final key = '${look.colours.join(',')}/${look.strength}/${look.reach}';
        if (_glowKey == key && _glow is MagicGlow) return;
        endGlow();
        layer.add(_glow = MagicGlow(
            look: look, box: box, reduceMotion: reduceMotion, seed: seed));
        _base = null;
        _glowKey = key;
    }
  }

  /// Lets its glow fade out where it stands.
  void endGlow() {
    if (_glow case final Fading glow) glow.stop();
  }
}

/// The drawn light sources of the view the stage shows now: its plate lights, light layers and
/// the canvas items with a light word, in the view's order.
final class DrawnSources {
  DrawnSources({required this.lightsOf, required this.figureLight});

  /// The light sources of a scene drawing (read before the show).
  final List<StageLightSource> Function(DrawingRef drawing) lightsOf;

  /// The light words of a scenery figure (a canvas item), as its image reported them.
  final LightWords? Function(FigureRef figure) figureLight;

  /// The view they stand in; null: none (a travel scrolls a strip).
  LitBackdrop? get view => _view;
  LitBackdrop? _view;

  final List<DrawnSource> all = [];

  /// Takes the sources of [view] in place of the last one's (null: none), whose glows fade out.
  void attach(LitBackdrop? view) {
    goHome();
    for (final s in all) {
      s.endGlow();
    }
    all.clear();
    _view = view;
    if (view != null) all.addAll(_read(view));
  }

  /// Puts the travelled layers back at their drawn places.
  void goHome() {
    for (final s in all) {
      s.goHome();
    }
  }

  /// The view's offset on the stage (a pan or a travel moves it).
  ui.Offset get offset {
    final view = _view;
    if (view == null || !view.isMounted) return ui.Offset.zero;
    final p = view.absolutePosition;
    return ui.Offset(p.x, p.y);
  }

  /// The stage opening on the stage now (the whole stage without a drawing).
  ui.Rect get picture =>
      _view?.pictureRect?.shift(offset) ??
      const ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height);

  /// The drawn light sources of [kind] that show now.
  Iterable<DrawnSource> showing(LightSourceKind kind) =>
      all.where((s) => s.isA(kind) && s.shows);

  /// The source [target] names; null when the scene has none.
  DrawnSource? of(LightTarget target) {
    switch (target) {
      case LightSourceTarget(:final kind, :final index):
        final matching = all.where((s) => s.targetKind == kind.id).toList();
        return index >= 0 && index < matching.length ? matching[index] : null;
      case FigureTarget(:final figure):
        return all.where((s) => s.figure == figure).firstOrNull;
      default:
        return null;
    }
  }

  /// A scenery figure of the view without a light word, as a source a glow step can light (a
  /// magic glow in the step's colour, as a role gets): kept with the view's sources once found.
  DrawnSource? sceneryOf(LightTarget target) {
    if (target is! FigureTarget) return null;
    final view = _view;
    if (view == null) return null;
    if (view.backdrop case CanvasBackdrop(:final items)) {
      for (final (i, item) in items.indexed) {
        if (item.figure != target.figure || i >= view.items.length) continue;
        final shown = view.items[i];
        final source = DrawnSource(LightWords('magic'), boxOfItem(shown),
            item: shown is SpriteComponent ? shown : null,
            figure: item.figure,
            stepOnly: true);
        all.add(source);
        return source;
      }
    }
    return null;
  }

  /// The key a glow step on [target] lasts under.
  static String keyOf(LightTarget target) => switch (target) {
        RoleTarget(:final role) => 'role:${role.value}',
        PointTarget(:final at) => 'point:${at.x},${at.y}',
        LightSourceTarget(:final kind, :final index) =>
          'source:${kind.id}:$index',
        FigureTarget(:final figure) => 'figure:${figure.id}',
        AmbientSource(:final id) => 'ambient:${id.id}',
      };

  /// The keys ([keyOf]) that name [s], the figure's first: it counts when both have a step.
  Iterable<String> keysOf(DrawnSource s) sync* {
    if (s.figure case final f?) yield 'figure:${f.id}';
    final kind = s.targetKind;
    final same = all.where((o) => o.targetKind == kind).toList();
    yield 'source:$kind:${same.indexOf(s)}';
  }

  List<DrawnSource> _read(LitBackdrop view) {
    final found = <DrawnSource>[];
    switch (view.backdrop) {
      case ImageBackdrop(:final drawing):
        final area = view.drawingRect ??
            const ui.Rect.fromLTWH(
                0, 0, StageGeometry.width, StageGeometry.height);
        for (final light in lightsOf(drawing)) {
          if (light case PlateLight(:final box, light: final words)) {
            found.add(DrawnSource(
                words,
                ui.Rect.fromLTRB(
                    area.left + box.left * area.width,
                    area.top + box.top * area.height,
                    area.left + box.right * area.width,
                    area.top + box.bottom * area.height),
                cover: LightsNow.isSkyBody(words.kind)
                    ? view.skyCovers
                        .where((c) => c.box == box)
                        .firstOrNull
                        ?.cover
                    : null));
          }
        }
        for (final (:light, :item) in view.lightItems) {
          found.add(DrawnSource(light.light, boxOfItem(item),
              item: item, figure: light.figure));
        }
      case CanvasBackdrop(:final items):
        for (final (i, item) in items.indexed) {
          final words = figureLight(item.figure);
          if (words == null || i >= view.items.length) continue;
          final shown = view.items[i];
          found.add(DrawnSource(words, boxOfItem(shown),
              item: shown is SpriteComponent ? shown : null,
              figure: item.figure));
        }
      default:
        break;
    }
    return found;
  }

  /// Where the item [c] of a view stands in it.
  static ui.Rect boxOfItem(PositionComponent c) {
    final w = c.size.x * c.scale.x.abs(), h = c.size.y * c.scale.y.abs();
    return ui.Rect.fromLTWH(
        c.position.x - w * c.anchor.x, c.position.y - h * c.anchor.y, w, h);
  }
}
