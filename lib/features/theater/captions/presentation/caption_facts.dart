// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';

import '../../effects/effects.dart' show StageGeometry;
import '../domain/caption_rules.dart';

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
