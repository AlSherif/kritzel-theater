// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show DrawnIcon, KIcons;
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';

/// Whether the chosen provider allows `:free` models (plan provider-port: a definition with
/// `allowsFreeModels: false` never lists them; tests override it).
final aiAllowsFreeModelsProvider = FutureProvider.autoDispose<bool>(
    (ref) async => (await ref.watch(aiModelCatalogProvider).definition())
        .allowsFreeModels);

/// The parent's switch "Show unmeasured free models" (off by default), with its action.
class AiShowUnmeasuredFreeNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() =>
      ref.watch(modelPreferencesProvider).showUnmeasuredFree();

  /// Switches the unmeasured free models on or off.
  Future<void> set(bool show) async {
    state = AsyncData(show);
    await ref.read(modelPreferencesProvider).setShowUnmeasuredFree(show);
  }
}

final aiShowUnmeasuredFreeProvider =
    AsyncNotifierProvider<AiShowUnmeasuredFreeNotifier, bool>(
        AiShowUnmeasuredFreeNotifier.new);

/// The models the picker lists for a slot: the [measured] ones (the slot's default and
/// recommended models from `models.json`, plus the one in use so a choice never vanishes) and,
/// with the switch on, the [unmeasured] free ones (OpenRouter's other `:free` models that meet
/// the slot's requirements). Paid models not in `models.json` stay hidden (owner, 2026-12-20).
typedef PickerModels = ({
  List<AiModelInfo> measured,
  List<AiModelInfo> unmeasured,
});

/// The [PickerModels] of [all] for [slot]; [listed] are the slot's models from `models.json`
/// and the one in use, [inUse] the model in use (listed while the gateway may send to it).
PickerModels pickerModels(
  List<AiModelInfo> all, {
  required AiModelSlot slot,
  required Set<String> listed,
  required bool showUnmeasuredFree,
  required bool allowsFreeModels,
  String? inUse,
}) {
  final requirements = SlotRequirements.of(slot);
  final measured = <AiModelInfo>[];
  final unmeasured = <AiModelInfo>[];
  for (final model in all) {
    if (model.id == inUse &&
        requirements.sendable(model, allowsFreeModels: allowsFreeModels)) {
      // The model in use never vanishes, even when it falls short of what the picker offers
      // today (e.g. a smaller context): the gateway still sends to it.
      measured.add(model);
      continue;
    }
    if (!requirements.accepts(model, allowsFreeModels: allowsFreeModels)) {
      continue;
    }
    if (listed.contains(model.id)) {
      measured.add(model);
    } else if (showUnmeasuredFree && model.id.endsWith(':free')) {
      unmeasured.add(model);
    }
  }
  return (measured: measured, unmeasured: unmeasured);
}

/// The switch "Show unmeasured free models" with its warning (the AI settings are behind the
/// settings hub's parent gate); hidden when the provider allows no free models.
class FreeModelsSwitch extends ConsumerWidget {
  const FreeModelsSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final allows = ref.watch(aiAllowsFreeModelsProvider).value;
    final show = ref.watch(aiShowUnmeasuredFreeProvider).value;
    if (allows != true || show == null) return const SizedBox.shrink();
    return SwitchListTile(
      key: const ValueKey('aiShowUnmeasuredFree'),
      contentPadding: EdgeInsets.zero,
      value: show,
      onChanged: (on) =>
          ref.read(aiShowUnmeasuredFreeProvider.notifier).set(on),
      title: Text(l10n.aiShowUnmeasuredFree),
      subtitle: Text(l10n.aiShowUnmeasuredFreeHint),
    );
  }
}

/// The warning above the unmeasured free models in the picker.
class UnmeasuredWarning extends StatelessWidget {
  const UnmeasuredWarning({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DrawnIcon(KIcons.warning, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Text(l10n.aiUnmeasuredWarning,
                style: Theme.of(context).textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}
