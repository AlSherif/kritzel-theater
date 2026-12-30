// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceOrigin, normalizeTags;

import '../../playback/playback_model.dart' show ClipFormat;

/// Id of a recording in the family's sounds; a story's line refers to it by the same string
/// (`ClipRef`, ADR-0022 note).
extension type const RecordingId(String value) {}

/// A new random recording id: 16 hex digits (`Random.secure()`), safe as a file name.
RecordingId newRecordingId([Random? random]) {
  final source = random ?? Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 8; i++) {
    buffer.write(source.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return RecordingId(buffer.toString());
}

/// What a recording is meant as: a spoken line, or a sound (later: imports, effects, music). A
/// hint for lists and search, not a rule.
enum RecordingKind { line, sound }

/// Limits of a recording (plan record-in-place, Decision 4 and 5).
abstract final class RecordingLimits {
  /// The longest take: the recorder stops by itself after this long.
  static const Duration maxLength = Duration(seconds: 60);

  /// The shortest part trimming may keep.
  static const Duration minTrimmed = Duration(milliseconds: 300);

  /// A recording's name and description, in Unicode code points.
  static const int maxNameLength = 200;
  static const int maxDescriptionLength = 2000;
}

/// One of the family's recordings (ADR-0019): a sound file on this device (AAC in `.m4a`, mono)
/// with its name, tags and trim points. Kept on the device only; never sent, never logged.
///
/// Immutable; the constructor normalizes [name] (trimmed, at most
/// [RecordingLimits.maxNameLength]), [description] and [tags] and keeps the trim inside the
/// sound ([trimmed]).
final class Recording {
  Recording({
    required this.id,
    required String name,
    String? description,
    Iterable<String> tags = const [],
    this.transcript,
    this.kind = RecordingKind.line,
    required this.duration,
    this.format = ClipFormat.m4a,
    Duration trimStart = Duration.zero,
    Duration? trimEnd,
    this.origin = ResourceOrigin.madeHere,
    required this.createdAt,
  })  : name = _clip(name.trim(), RecordingLimits.maxNameLength),
        description = switch (description?.trim()) {
          final d? when d.isNotEmpty =>
            _clip(d, RecordingLimits.maxDescriptionLength),
          _ => null,
        },
        tags = normalizeTags(tags),
        trimStart = trimmed(duration, trimStart, trimEnd).start,
        trimEnd = trimmed(duration, trimStart, trimEnd).end;

  final RecordingId id;

  /// The family's name for it (e.g. the line's first words); may be empty.
  final String name;
  final String? description;
  final List<String> tags;

  /// What is said in it; null until transcripts come (M5).
  final String? transcript;
  final RecordingKind kind;

  /// Length of the whole file.
  final Duration duration;
  final ClipFormat format;

  /// Where it starts and ends when played (stored, the file is never cut; Decision 5); a null
  /// end: the file's end.
  final Duration trimStart;
  final Duration? trimEnd;

  final ResourceOrigin origin;

  /// When it was recorded (UTC).
  final DateTime createdAt;

  /// How long it plays, trim applied.
  Duration get playedLength => (trimEnd ?? duration) - trimStart;

  /// This recording with the given fields changed.
  Recording withChanges({
    String? name,
    Iterable<String>? tags,
    Duration? trimStart,
    Duration? trimEnd,
    bool untrimmedEnd = false,
  }) =>
      Recording(
        id: id,
        name: name ?? this.name,
        description: description,
        tags: tags ?? this.tags,
        transcript: transcript,
        kind: kind,
        duration: duration,
        format: format,
        trimStart: trimStart ?? this.trimStart,
        trimEnd: untrimmedEnd ? null : trimEnd ?? this.trimEnd,
        origin: origin,
        createdAt: createdAt,
      );
}

/// The trim of a sound of [duration] from [start] to [end] (null: its end), kept inside the
/// sound and at least [RecordingLimits.minTrimmed] long (or the whole sound, if it is shorter); an
/// end at the sound's end is stored as null.
({Duration start, Duration? end}) trimmed(
    Duration duration, Duration start, Duration? end) {
  if (duration <= RecordingLimits.minTrimmed) {
    return (start: Duration.zero, end: null);
  }
  Duration clamp(Duration value, Duration low, Duration high) =>
      value < low ? low : (value > high ? high : value);
  var s = clamp(start, Duration.zero, duration - RecordingLimits.minTrimmed);
  var e = clamp(end ?? duration, s + RecordingLimits.minTrimmed, duration);
  if (e > duration) e = duration;
  if (e - s < RecordingLimits.minTrimmed) s = e - RecordingLimits.minTrimmed;
  return (start: s, end: e >= duration ? null : e);
}

String _clip(String text, int max) {
  final runes = text.runes;
  return runes.length <= max ? text : String.fromCharCodes(runes.take(max));
}
