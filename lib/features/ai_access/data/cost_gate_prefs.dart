// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/cost_gate.dart';

/// The cost gate's setting and today's spend in `shared_preferences`: `ai_access.costGate.on`,
/// `ai_access.costGate.limitUsd`, `ai_access.spend.day` and `ai_access.spend.usd` (one day, one
/// number; nothing about the requests themselves).
final class CostGatePrefs implements CostGateStore {
  CostGatePrefs(
      {Future<SharedPreferences> Function()? store, DateTime Function()? clock})
      : _store = store ?? SharedPreferences.getInstance,
        _clock = clock ?? DateTime.now;

  final Future<SharedPreferences> Function() _store;
  final DateTime Function() _clock;

  static const _on = 'ai_access.costGate.on';
  static const _limit = 'ai_access.costGate.limitUsd';
  static const _day = 'ai_access.spend.day';
  static const _usd = 'ai_access.spend.usd';

  @override
  Future<CostGate> gate() async {
    final store = await _store();
    return CostGate(
      enabled: store.getBool(_on) ?? false,
      // A limit under one cent (typed before the rule) reads as one cent.
      dailyLimitUsd:
          CostGate.limitOf(store.getDouble(_limit)) ?? CostGate.defaultLimitUsd,
    );
  }

  @override
  Future<void> saveGate(CostGate gate) async {
    final store = await _store();
    await store.setBool(_on, gate.enabled);
    await store.setDouble(_limit, gate.dailyLimitUsd);
  }

  Future<DailySpend?> _spend() async {
    final store = await _store();
    final day = store.getString(_day);
    final usd = store.getDouble(_usd);
    return day == null || usd == null ? null : DailySpend(day: day, usd: usd);
  }

  @override
  Future<double> spentToday() async => (await _spend())?.totalOn(_clock()) ?? 0;

  @override
  Future<void> addSpent(double costUsd) async {
    if (!costUsd.isFinite || costUsd <= 0) return;
    final now = _clock();
    final next = (await _spend())?.adding(now, costUsd) ??
        DailySpend(day: DailySpend.dayOf(now), usd: costUsd);
    final store = await _store();
    await store.setString(_day, next.day);
    await store.setDouble(_usd, next.usd);
  }
}
