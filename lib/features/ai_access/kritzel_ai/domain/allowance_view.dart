// SPDX-License-Identifier: AGPL-3.0-or-later

/// The allowance left shown as stories, not money (decision 2, plan kritzel-ai-provider): the
/// remaining USD divided by what one story costs ([storyCostUsd], config), rounded down to tens
/// ("about 40 stories"); [fewerThanTen] near the end, [usedUp] at nothing left.
final class AllowanceView {
  const AllowanceView._(this.stories, {required this.monthly});

  /// The view of [remainingUsd] (null: unknown, e.g. offline) at [storyCostUsd] per story; null
  /// when either is unknown or the cost isn't above 0.
  static AllowanceView? of(double? remainingUsd,
      {required double storyCostUsd, required bool monthly}) {
    if (remainingUsd == null || !remainingUsd.isFinite || storyCostUsd <= 0) {
      return null;
    }
    final stories =
        remainingUsd <= 0 ? 0 : (remainingUsd / storyCostUsd).floor();
    return AllowanceView._(stories, monthly: monthly);
  }

  /// The whole stories left.
  final int stories;

  /// Renewed each month ("left this month"); false: a one-off amount ("left").
  final bool monthly;

  bool get usedUp => stories <= 0;
  bool get fewerThanTen => stories > 0 && stories < 10;

  /// The number shown: [stories] rounded down to tens.
  int get aboutStories => stories ~/ 10 * 10;
}
