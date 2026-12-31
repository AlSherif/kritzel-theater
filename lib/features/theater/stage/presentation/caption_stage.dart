// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show RoleId;

import '../../effects/effects.dart' show StageGeometry;
import '../../effects/effects_model.dart' show StageLook;
import '../domain/caption_rules.dart';
import 'figure_component.dart';
import 'speaker_head_writer.dart';

/// What the caption overlay needs to know of the stage (plan design-settings-theater, T4c),
/// in stage units: the [tone] the scene's light asks for, the stage [opening] (the picture's
/// rectangle; the whole stage without one), every figure's box on stage ([figures]) and, while
/// a role on stage speaks, its box ([speaker]) and the middle of its mouth ([mouth]; null for
/// a figure without one); [line] says which line they belong to.
@immutable
final class CaptionFacts {
  const CaptionFacts({
    this.line,
    this.tone = CaptionLight.day,
    this.opening = stage,
    this.figures = const [],
    this.speaker,
    this.mouth,
  });

  static const stage =
      Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height);

  /// Nothing known yet: a day, the whole stage, nobody on it.
  static const none = CaptionFacts();

  /// The line these facts were gathered for (the stage's caption object; null: none). The
  /// overlay waits for the facts of the line it shows, so a bubble never shows as a subtitle
  /// for the frame before the stage has told where its speaker stands.
  final Object? line;

  final CaptionLight tone;
  final Rect opening;
  final List<Rect> figures;
  final Rect? speaker;
  final Offset? mouth;

  @override
  bool operator ==(Object other) =>
      other is CaptionFacts &&
      identical(other.line, line) &&
      other.tone == tone &&
      other.opening == opening &&
      other.speaker == speaker &&
      other.mouth == mouth &&
      listEquals(other.figures, figures);

  @override
  int get hashCode =>
      Object.hash(tone, opening, speaker, mouth, Object.hashAll(figures));
}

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
