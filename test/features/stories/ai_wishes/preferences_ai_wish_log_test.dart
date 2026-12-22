// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/ai_wishes/ai_wishes_model.dart';
import 'package:kritzel_theater/features/stories/ai_wishes/data/preferences_ai_wish_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const aurora = AiWish(AiWishKind.weather, 'aurora');
  const effect = AiWish(AiWishKind.effect, null);
  final day = DateTime.utc(2026, 12, 22, 23, 30);

  PreferencesAiWishLog log() => PreferencesAiWishLog(now: () => day);

  Future<Map<String, Object?>> stored() async =>
      jsonDecode((await SharedPreferences.getInstance())
          .getString(PreferencesAiWishLog.key)!) as Map<String, Object?>;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('counts each distinct wish of one write once', () async {
    await log().record(const [aurora, aurora, effect]);
    await log().record(const [aurora]);
    final wishes = await log().read();
    expect(wishes.rows, const [
      AiWishCount(AiWishKind.weather, 'aurora', 2),
      AiWishCount(AiWishKind.effect, null, 1),
    ]);
    expect(wishes.since, DateTime(2026, 12, 22));
    expect(await stored(), {
      'version': 1,
      'since': '2026-12-22',
      'rows': [
        {'kind': 'weather', 'word': 'aurora', 'count': 2},
        {'kind': 'effect', 'count': 1},
      ],
    });
  });

  test('an empty write changes nothing', () async {
    await log().record(const []);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  test('clears, and starts a new since date', () async {
    await log().record(const [aurora]);
    await log().clear();
    expect((await log().read()).isEmpty, isTrue);
    expect((await log().read()).since, isNull);
    await PreferencesAiWishLog(now: () => DateTime.utc(2027, 1, 2))
        .record(const [effect]);
    expect((await log().read()).since, DateTime(2027, 1, 2));
  });

  test('caps the list: a new named wish counts in its kind without a name',
      () async {
    SharedPreferences.setMockInitialValues({
      PreferencesAiWishLog.key: jsonEncode({
        'version': 1,
        'since': '2026-12-01',
        'rows': [
          for (var i = 0; i < PreferencesAiWishLog.maxRows; i++)
            {'kind': 'action', 'word': 'a$i', 'count': 1},
        ],
      }),
    });
    await log().record(const [aurora, AiWish(AiWishKind.action, 'a3')]);
    await log().record(const [AiWish(AiWishKind.weather, 'fog')]);
    final rows = (await log().read()).rows;
    expect(rows, contains(const AiWishCount(AiWishKind.weather, null, 2)));
    expect(rows, contains(const AiWishCount(AiWishKind.action, 'a3', 2)));
    expect(rows.where((r) => r.word == 'aurora' || r.word == 'fog'), isEmpty);
  });

  test('keeps unknown kinds and keys when written again', () async {
    SharedPreferences.setMockInitialValues({
      PreferencesAiWishLog.key: jsonEncode({
        'version': 1,
        'since': '2026-12-01',
        'device': 'kept',
        'rows': [
          {'kind': 'sound', 'word': 'bell', 'count': 4, 'extra': true},
        ],
      }),
    });
    await log().record(const [aurora]);
    final json = await stored();
    expect(json['device'], 'kept');
    expect(json['since'], '2026-12-01');
    expect(json['rows'], [
      {'kind': 'sound', 'word': 'bell', 'count': 4, 'extra': true},
      {'kind': 'weather', 'word': 'aurora', 'count': 1},
    ]);
    expect((await log().read()).rows.first,
        const AiWishCount(AiWishKind('sound'), 'bell', 4));
  });

  test('reads a newer version and never writes it', () async {
    final newer = jsonEncode({
      'version': 2,
      'since': '2026-12-01',
      'rows': [
        {'kind': 'weather', 'word': 'fog', 'count': 1},
      ],
    });
    SharedPreferences.setMockInitialValues({PreferencesAiWishLog.key: newer});
    await log().record(const [aurora]);
    expect(
        (await SharedPreferences.getInstance())
            .getString(PreferencesAiWishLog.key),
        newer);
    expect((await log().read()).rows,
        const [AiWishCount(AiWishKind.weather, 'fog', 1)]);
  });

  test('broken JSON reads as empty and is replaced on the next record',
      () async {
    for (final broken in ['{', '[]', '{"version":"x"}', 'null']) {
      SharedPreferences.setMockInitialValues(
          {PreferencesAiWishLog.key: broken});
      expect((await log().read()).isEmpty, isTrue, reason: broken);
      await log().record(const [effect]);
      expect((await log().read()).rows,
          const [AiWishCount(AiWishKind.effect, null, 1)],
          reason: broken);
    }
  });

  test('leaves out broken rows', () async {
    SharedPreferences.setMockInitialValues({
      PreferencesAiWishLog.key: jsonEncode({
        'version': 1,
        'rows': [
          {'kind': 'weather', 'word': 'fog', 'count': 'x'},
          {'kind': '', 'count': 1},
          {'kind': 'mood', 'word': 3, 'count': 1},
          'row',
          {'kind': 'action', 'word': 'jump', 'count': 2},
        ],
      }),
    });
    expect((await log().read()).rows,
        const [AiWishCount(AiWishKind.action, 'jump', 2)]);
  });

  test('a store that fails never throws', () async {
    final failing = PreferencesAiWishLog(store: () => throw StateError('x'));
    await failing.record(const [aurora]);
    expect((await failing.read()).isEmpty, isTrue);
    await failing.clear();
  });
}
