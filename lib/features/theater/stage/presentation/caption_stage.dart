// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show RoleId;

import '../../captions/captions.dart'
    show CaptionFacts, CaptionLight, captionToneFor;
import '../../effects/effects_model.dart' show StageLook;
import 'figure_component.dart';
import 'speaker_head_writer.dart';

/// Gives the caption overlay the stage's facts as listenables, written after the frame (see
/// [AfterBuildWriter]): the speaking figure's [head] point and the [facts]. The game calls
/// [update] after every frame's update; the figures, the speaker, the openings and the look
/// stay the game's and are read through the functions given.
///
/// The tone is read when a line appears and kept while it shows (Decision 7: a caption never
/// changes its tone under the reader's eyes).
final class CaptionStage {
  CaptionStage({
    required bool Function() attached,
    required Map<RoleId, FigureComponent> Function() figures,
    required ({Object? line, RoleId? role}) Function() line,
    required List<Rect> Function() openings,
    required StageLook Function() look,
  })  : _figures = figures,
        _line = line,
        _openings = openings,
        _look = look {
    _head = AfterBuildWriter(head, attached: attached);
    _facts = AfterBuildWriter(facts, attached: attached);
  }

  final Map<RoleId, FigureComponent> Function() _figures;
  final ({Object? line, RoleId? role}) Function() _line;
  final List<Rect> Function() _openings;
  final StageLook Function() _look;

  /// The speaking figure's head point (top centre of its bounds), while a role on stage
  /// speaks; null otherwise. Disposed by the screen that owns the game.
  final ValueNotifier<Offset?> head = ValueNotifier(null);

  /// The stage's facts for the captions. Disposed by the screen that owns the game.
  final ValueNotifier<CaptionFacts> facts = ValueNotifier(CaptionFacts.none);

  late final AfterBuildWriter<Offset?> _head;
  late final AfterBuildWriter<CaptionFacts> _facts;
  Object? _toneOf;
  var _tone = CaptionLight.day;

  void update() {
    final (:line, :role) = _line();
    final onStage = _figures();
    final figure = role == null ? null : onStage[role];
    final speaking = figure == null || !figure.isMounted ? null : figure;
    final point = speaking?.headPoint;
    _head.write(point == null ? null : Offset(point.x, point.y));
    if (line == null) {
      _toneOf = null;
    } else if (!identical(line, _toneOf)) {
      _toneOf = line;
      _tone = captionToneFor(_look());
    }
    Rect? opening;
    for (final o in _openings()) {
      final inside = o.intersect(CaptionFacts.stage);
      if (inside.width <= 0 || inside.height <= 0) continue;
      opening = opening?.expandToInclude(inside) ?? inside;
    }
    final mouth = speaking?.mouthPoint;
    _facts.write(CaptionFacts(
      line: line,
      tone: _tone,
      opening: opening ?? CaptionFacts.stage,
      // The boxes matter only for a bubble's place: gathered while a role on stage speaks.
      figures: speaking == null
          ? const []
          : [
              for (final f in onStage.values)
                if (f.isMounted) f.stageBounds,
            ],
      speaker: speaking?.stageBounds,
      mouth: mouth == null ? null : Offset(mouth.x, mouth.y),
    ));
  }

  /// The stage is gone: nothing is written from now on.
  void close() {
    _head.close();
    _facts.close();
  }
}
