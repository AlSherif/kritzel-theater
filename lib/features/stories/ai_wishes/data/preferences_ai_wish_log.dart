// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ai_wish.dart';

/// The wishes list on this device (`shared_preferences`, key [key]; plan
/// ai-wishes-and-test-stories, Decision 4): `{"version":1,"since":"2026-12-22","rows":[{"kind":
/// "weather","word":"aurora","count":3},{"kind":"effect","count":2}]}`. `since` is the UTC date
/// of the first record after a clear.
///
/// At most [maxRows] rows: when the list is full, a new named wish counts in its kind's row
/// without a name. Reads never fail: unreadable JSON reads as empty; unknown keys (of the list
/// and of its rows) and unknown kinds are kept when it is written again (ADR-0026); a list of a
/// newer [version] is read and never written (records then go nowhere). Writes fail quietly.
class PreferencesAiWishLog implements AiWishLog {
  PreferencesAiWishLog(
      {Future<SharedPreferences> Function()? store, DateTime Function()? now})
      : _store = store ?? SharedPreferences.getInstance,
        _now = now ?? DateTime.now;

  final Future<SharedPreferences> Function() _store;
  final DateTime Function() _now;

  static const key = 'stories.aiWishes';
  static const version = 1;
  static const maxRows = 200;

  @override
  Future<void> record(Iterable<AiWish> asked) async {
    try {
      final wishes = asked.toSet();
      if (wishes.isEmpty) return;
      final prefs = await _store();
      final stored = _decode(prefs.getString(key));
      if (stored.newer) return;
      final json = stored.json;
      final rows = stored.rows;
      for (final wish in wishes) {
        var row = _find(rows, wish.kind, wish.word);
        if (row == null && wish.word != null && rows.length >= maxRows) {
          row = _find(rows, wish.kind, null);
          if (row == null) {
            rows.add(row = {'kind': wish.kind.name, 'count': 0});
          }
        } else if (row == null) {
          rows.add(row = {
            'kind': wish.kind.name,
            if (wish.word != null) 'word': wish.word,
            'count': 0,
          });
        }
        row['count'] = (row['count'] as int) + 1;
      }
      json['version'] = version;
      json['since'] ??= _date(_now().toUtc());
      json['rows'] = rows;
      await prefs.setString(key, jsonEncode(json));
    } on Object {
      // Not counted: the list misses this write.
    }
  }

  @override
  Future<AiWishes> read() async {
    try {
      final stored = _decode((await _store()).getString(key));
      return AiWishes([
        for (final row in stored.rows)
          AiWishCount(AiWishKind(row['kind'] as String), row['word'] as String?,
              row['count'] as int),
      ], since: DateTime.tryParse('${stored.json['since']}'));
    } on Object {
      return AiWishes.empty;
    }
  }

  @override
  Future<void> clear() async {
    try {
      await (await _store()).remove(key);
    } on Object {
      // Not cleared: the list stays as it was.
    }
  }

  static Map<String, Object?>? _find(
          List<Map<String, Object?>> rows, AiWishKind kind, String? word) =>
      rows
          .where((r) => r['kind'] == kind.name && r['word'] == word)
          .firstOrNull;

  static String _date(DateTime utc) => '${utc.year.toString().padLeft(4, '0')}-'
      '${utc.month.toString().padLeft(2, '0')}-'
      '${utc.day.toString().padLeft(2, '0')}';

  /// The stored list: its whole JSON (unknown keys kept), its well-formed rows (rows with an
  /// unknown kind or unknown keys kept as they are; broken rows left out) and whether it is of a
  /// newer version than this app writes.
  static ({
    Map<String, Object?> json,
    List<Map<String, Object?>> rows,
    bool newer
  }) _decode(String? text) {
    Map<String, Object?> json;
    try {
      final decoded = text == null ? null : jsonDecode(text);
      json = decoded is Map<String, Object?> ? decoded : {};
    } on FormatException {
      json = {};
    }
    final v = json['version'];
    if (json.isNotEmpty && v is! int) json = {};
    final rows = <Map<String, Object?>>[
      if (json['rows'] case final List<Object?> list)
        for (final row in list)
          if (row is Map<String, Object?> &&
              row['kind'] is String &&
              (row['kind'] as String).isNotEmpty &&
              (row['word'] == null || row['word'] is String) &&
              row['count'] is int &&
              (row['count'] as int) > 0)
            Map.of(row),
    ];
    return (
      json: json,
      rows: rows,
      newer: v is int && v > version,
    );
  }
}
