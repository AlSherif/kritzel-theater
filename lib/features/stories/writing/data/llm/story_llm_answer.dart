// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

// Reading an answer of the writer's LLM format as written: nothing is cut or dropped; what
// can't be read is kept in the reader's extras (and the whole answer stays with the authored
// story).

final class DraftCast {
  const DraftCast(this.role, this.name, this.figure, this.voice);

  final String role, name, figure;
  final String? voice;
}

final class DraftStart {
  const DraftStart(
      this.role, this.figure, this.x, this.y, this.size, this.looks);

  final String role, figure;
  final double x, y, size;
  final String? looks;
}

final class DraftStep {
  DraftStep(this.action, this.who, this.text, this.x, this.y, this.side,
      this.seconds, this.amount,
      [List<DraftStep> parts = const []])
      : parts = List.unmodifiable(parts);

  final String? action;
  final String who, text;
  final double x, y, seconds, amount;
  final String? side;

  /// The steps of a together group.
  final List<DraftStep> parts;
}

final class DraftScene {
  DraftScene(this.number, this.id, this.place, this.transition, this.journey,
      List<DraftStart> start, List<DraftStep> steps, this.stageWish)
      : start = List.unmodifiable(start),
        steps = List.unmodifiable(steps);

  final int number;

  /// The scene's id as written ("" for a new scene).
  final String id;
  final String place;
  final String? transition;
  final bool journey;
  final List<DraftStart> start;
  final List<DraftStep> steps;
  final String stageWish;
}

typedef DraftOutline = ({int scene, String id, String place, String summary});

/// One answer as written; [extras]: what couldn't be read.
final class DraftStory {
  DraftStory(this.title, this.mood, this.look, List<DraftOutline> outline,
      List<DraftCast> cast, List<DraftScene> scenes, this.extras)
      : outline = List.unmodifiable(outline),
        cast = List.unmodifiable(cast),
        scenes = List.unmodifiable(scenes);

  final String title;

  /// The mood and look as written; null when missing or not a word.
  final String? mood, look;
  final List<DraftOutline> outline;
  final List<DraftCast> cast;
  final List<DraftScene> scenes;
  final Map<String, Object?> extras;
}

double _number(AnswerReader r, String key) {
  final value = r.take(key);
  if (value is num && value.isFinite) return value.toDouble();
  r.keep(key);
  return 0;
}

List<Map<Object?, Object?>> _objects(AnswerReader r, String key) {
  final value = r.take(key);
  if (value is! List) {
    r.keep(key);
    return const [];
  }
  return [
    for (final item in value)
      if (item is Map) item,
  ];
}

/// [key] as a word as written; any other value is kept as an extra.
String? _word(AnswerReader r, String key) {
  final value = r.take(key);
  if (value is String) return value;
  r.keep(key);
  return null;
}

DraftStep _step(Map<Object?, Object?> json, {bool group = true}) {
  final r = AnswerReader(json);
  return DraftStep(
    _word(r, 'action'),
    r.text('who') ?? '',
    r.text('text') ?? '',
    _number(r, 'x'),
    _number(r, 'y'),
    _word(r, 'side'),
    _number(r, 'seconds'),
    _number(r, 'amount'),
    group
        ? [for (final p in _objects(r, 'parts')) _step(p, group: false)]
        : const [],
  );
}

DraftScene readScene(Map<Object?, Object?> json) {
  final r = AnswerReader(json);
  return DraftScene(
    r.integer('scene') ?? 0,
    r.text('id') ?? '',
    r.text('place') ?? '',
    _word(r, 'transition'),
    r.flag('journey') ?? false,
    [
      for (final s in _objects(r, 'start'))
        () {
          final sr = AnswerReader(s);
          return DraftStart(
              sr.text('role') ?? '',
              sr.text('figure') ?? '',
              _number(sr, 'x'),
              _number(sr, 'y'),
              _number(sr, 'size'),
              _word(sr, 'looks'));
        }(),
    ],
    [for (final s in _objects(r, 'steps')) _step(s)],
    r.text('stageWish') ?? '',
  );
}

/// The answer [json] as written.
DraftStory readStory(Map<String, Object?> json) {
  final r = AnswerReader(json);
  return DraftStory(
    r.text('title') ?? '',
    _word(r, 'mood'),
    _word(r, 'look'),
    [
      for (final o in _objects(r, 'outline'))
        () {
          final or = AnswerReader(o);
          return (
            scene: or.integer('scene') ?? 0,
            id: or.text('id') ?? '',
            place: or.text('place') ?? '',
            summary: or.text('summary') ?? '',
          );
        }(),
    ],
    [
      for (final c in _objects(r, 'cast'))
        () {
          final cr = AnswerReader(c);
          return DraftCast(cr.text('role') ?? '', cr.text('name') ?? '',
              cr.text('figure') ?? '', _word(cr, 'voice'));
        }(),
    ],
    [for (final s in _objects(r, 'scenes')) readScene(s)],
    r.extras,
  );
}
