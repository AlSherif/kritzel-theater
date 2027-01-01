// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show DrawnIcon, KIcons, PaperCard;
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';

/// The cost gate (owner, 2026-12-17): "Ask a parent before paid requests", off by default; when
/// on, the daily limit in USD and what today's paid requests cost so far.
class CostGateCard extends ConsumerStatefulWidget {
  const CostGateCard({super.key});

  @override
  ConsumerState<CostGateCard> createState() => _CostGateCardState();
}

class _CostGateCardState extends ConsumerState<CostGateCard> {
  final _limit = TextEditingController();

  /// Why the typed limit isn't used (null: it is).
  String? Function(AppLocalizations)? _error;
  double? _shown;

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  /// [text] as an amount in USD (a comma or a point before the cents); null unless above 0.
  static double? _amountOf(String text) {
    final value = double.tryParse(text.trim().replaceAll(',', '.'));
    return value != null && value.isFinite && value > 0 ? value : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final language = Localizations.localeOf(context).toLanguageTag();
    final gate = ref.watch(aiCostGateProvider).value;
    if (gate != null && gate.dailyLimitUsd != _shown) {
      // The stored limit, unless the field already says it (no jump while typing).
      if (_amountOf(_limit.text) != gate.dailyLimitUsd) {
        _limit.text = usdAmount(gate.dailyLimitUsd, language);
      }
      _shown = gate.dailyLimitUsd;
    }
    final spent = ref.watch(aiSpentTodayProvider).value;
    return PaperCard(
      key: const ValueKey('aiCostGate'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const DrawnIcon(KIcons.limit, size: 36),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(l10n.aiCostGateHeading,
                      style: textTheme.headlineSmall)),
            ]),
            const SizedBox(height: 8),
            if (gate == null)
              const LinearProgressIndicator()
            else ...[
              SwitchListTile(
                key: const ValueKey('aiCostGateSwitch'),
                contentPadding: EdgeInsets.zero,
                value: gate.enabled,
                onChanged: (on) =>
                    ref.read(aiCostGateProvider.notifier).setEnabled(on),
                title: Text(l10n.aiCostGateSwitch),
                subtitle: Text(l10n.aiCostGateHint),
              ),
              if (gate.enabled) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: TextField(
                      key: const ValueKey('aiCostGateLimit'),
                      controller: _limit,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: l10n.aiCostGateLimit,
                        errorText: _error?.call(l10n),
                        errorMaxLines: 3,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (text) {
                        final typed = _amountOf(text);
                        // At least one cent (plan exploration-fixes, U19).
                        final amount =
                            typed != null && typed >= CostGate.minLimitUsd
                                ? typed
                                : null;
                        setState(() => _error = typed == null
                            ? (l) => l.aiCostGateLimitInvalid
                            : amount == null
                                ? (l) => l.aiCostGateLimitTooSmall
                                : null);
                        if (amount != null) {
                          _shown = amount;
                          ref
                              .read(aiCostGateProvider.notifier)
                              .setLimit(amount);
                        }
                      },
                    ),
                  ),
                ),
                if (spent != null) ...[
                  const SizedBox(height: 12),
                  Text(l10n.aiCostGateSpentToday(usdAmount(spent, language)),
                      key: const ValueKey('aiCostGateSpent')),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}
