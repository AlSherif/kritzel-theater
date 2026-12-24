// SPDX-License-Identifier: AGPL-3.0-or-later

/// The parent's cost gate for paid requests (owner, 2026-12-17; architecture review A7): off by
/// default; when on, a send whose estimated cost would take today's spend over [dailyLimitUsd]
/// asks for the parent gate first. Free models never trigger it.
final class CostGate {
  const CostGate({this.enabled = false, this.dailyLimitUsd = defaultLimitUsd})
      : assert(dailyLimitUsd >= minLimitUsd);

  /// The daily limit a parent starts with.
  static const defaultLimitUsd = 0.50;

  /// The smallest daily limit: one cent (plan exploration-fixes, U19; amounts show two
  /// decimals, so a smaller limit would read "0.00 USD").
  static const minLimitUsd = 0.01;

  /// [usd] as a daily limit: at least [minLimitUsd] (a smaller one, stored before this rule,
  /// reads as one cent); null when it isn't a usable amount (not finite, 0 or below).
  static double? limitOf(double? usd) =>
      usd == null || !usd.isFinite || usd <= 0
          ? null
          : usd < minLimitUsd
              ? minLimitUsd
              : usd;

  /// Whether a parent is asked before paid requests over the limit.
  final bool enabled;

  /// Today's limit in USD.
  final double dailyLimitUsd;

  /// Whether a send with [model] that costs at most [estimateUsd] needs the parent gate after
  /// [spentTodayUsd]: only when the gate is on and the model is paid ([isFreeModel]), and then
  /// when the sum is over the limit or the cost is unknown ([estimateUsd] null: offline, prices
  /// not readable, a picture that can't be prepared), so nothing paid slips through uncounted.
  bool needsParent(
      {required String model,
      required double spentTodayUsd,
      double? estimateUsd}) {
    if (!enabled || isFreeModel(model)) return false;
    if (estimateUsd == null) return true;
    return spentTodayUsd + estimateUsd > dailyLimitUsd;
  }

  CostGate copyWith({bool? enabled, double? dailyLimitUsd}) => CostGate(
      enabled: enabled ?? this.enabled,
      dailyLimitUsd: dailyLimitUsd ?? this.dailyLimitUsd);

  @override
  bool operator ==(Object other) =>
      other is CostGate &&
      other.enabled == enabled &&
      other.dailyLimitUsd == dailyLimitUsd;

  @override
  int get hashCode => Object.hash(enabled, dailyLimitUsd);
}

/// Whether [model] is one of OpenRouter's free variants (its id ends in `:free`).
bool isFreeModel(String model) => model.endsWith(':free');

/// What the paid requests of one day cost, as the device keeps it: the day (local date,
/// `yyyy-mm-dd`) and its total in USD. Nothing else: no prompts, images or model names.
final class DailySpend {
  const DailySpend({required this.day, required this.usd});

  final String day;
  final double usd;

  /// The local date of [time] as [day] is written.
  static String dayOf(DateTime time) {
    final local = time.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  /// The total spent on [now]'s day: [usd] when [day] is today, otherwise nothing (a new day).
  double totalOn(DateTime now) => day == dayOf(now) ? usd : 0;

  /// The spend after [costUsd] more on [now]'s day (a new day starts from nothing).
  DailySpend adding(DateTime now, double costUsd) =>
      DailySpend(day: dayOf(now), usd: totalOn(now) + costUsd);
}

/// Where the cost gate's setting and today's spend are kept on the device.
abstract interface class CostGateStore {
  Future<CostGate> gate();
  Future<void> saveGate(CostGate gate);

  /// What today's paid requests cost so far, in USD.
  Future<double> spentToday();

  /// Adds [costUsd] to today's spend.
  Future<void> addSpent(double costUsd);
}
