// SPDX-License-Identifier: AGPL-3.0-or-later

/// The subscription as the settings show it (plan subscription): active while the period the
/// service last confirmed lasts, renewed on the day after its last day, and its allowance as
/// stories ("about 150 stories a month", decision 2; never euros of credit).
final class SubscriptionView {
  const SubscriptionView._(
      {required this.active, required this.renewsOn, required this.stories});

  /// The view for the period's last day [periodEnd] (`YYYY-MM-DD`, UTC; null: no subscription)
  /// on [today], with [allowanceUsd] a period at [storyCostUsd] a story.
  static SubscriptionView of(String? periodEnd,
      {required DateTime today,
      required double allowanceUsd,
      required double storyCostUsd}) {
    final stories = storyCostUsd > 0 && allowanceUsd > 0
        ? (allowanceUsd / storyCostUsd).floor() ~/ 10 * 10
        : 0;
    final last = periodEnd == null ? null : DateTime.tryParse(periodEnd);
    if (last == null) {
      return SubscriptionView._(
          active: false, renewsOn: null, stories: stories);
    }
    final day = DateTime.utc(today.year, today.month, today.day);
    final end = DateTime.utc(last.year, last.month, last.day);
    final active = !day.isAfter(end);
    return SubscriptionView._(
        active: active,
        renewsOn: active ? end.add(const Duration(days: 1)) : null,
        stories: stories);
  }

  /// Within the period the service last confirmed.
  final bool active;

  /// The day the next period starts (null when not active).
  final DateTime? renewsOn;

  /// The allowance of a period as stories, rounded down to tens.
  final int stories;
}
