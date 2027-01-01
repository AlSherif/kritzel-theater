// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show ActionRank, KIcons, KritzelButton, PaperCard, themedRoute;
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';
import 'model_picker.dart';
import 'settings_common.dart';

/// The OpenRouter models offered for any slot (tests override it).
final aiModelsProvider = FutureProvider.autoDispose<List<AiModelInfo>>(
    (ref) => ref.watch(aiModelCatalogProvider).models());

/// The model of a slot: the one in use, the default and the recommended ones (best first).
typedef SlotModel = ({
  String model,
  String defaultModel,
  List<String> recommended,
});

/// The model in use per slot (the parent's choice, for the writer without one the story choice,
/// or the default).
final aiSlotModelProvider = FutureProvider.autoDispose
    .family<SlotModel, AiModelSlot>((ref, slot) async {
  final settings = ref.watch(modelPreferencesProvider);
  final defaultModel = await settings.defaultFor(slot);
  return (
    model: await settings.chosenFor(slot) ?? defaultModel,
    defaultModel: defaultModel,
    recommended: await settings.recommendedFor(slot),
  );
});

/// The price of [slot]'s typical request with [model]: per picture ("about USD 0.0015 per
/// picture"), per story (the writing and the staging each show their own step's price), or
/// "free, with a daily limit" for a model without any price (OpenRouter's free models).
String typicalPrice(AppLocalizations l10n, AiModelInfo model, String language,
    AiModelSlot slot) {
  final price = estimateCost(typicalRequestOf(slot), model).maxUsd;
  if (price == 0) return l10n.aiPriceFree;
  final amount = formatUsd(price, language);
  return switch (slot) {
    AiModelSlot.vision => l10n.aiPricePerPicture(amount),
    AiModelSlot.story || AiModelSlot.writer => l10n.aiPricePerStory(amount),
  };
}

String _slotTitle(AppLocalizations l10n, AiModelSlot slot) => switch (slot) {
      AiModelSlot.vision => l10n.aiSlotVision,
      AiModelSlot.writer => l10n.aiSlotWriter,
      AiModelSlot.story => l10n.aiSlotStory,
    };

String _slotHint(AppLocalizations l10n, AiModelSlot slot) => switch (slot) {
      AiModelSlot.vision => l10n.aiSlotVisionHint,
      AiModelSlot.writer => l10n.aiSlotWriterHint,
      AiModelSlot.story => l10n.aiSlotStoryHint,
    };

/// One slot: its model, the default mark, the price per picture, and "Choose a model".
class SlotTile extends ConsumerWidget {
  const SlotTile(this.slot, {super.key});

  final AiModelSlot slot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).toLanguageTag();
    final textTheme = Theme.of(context).textTheme;
    final current = ref.watch(aiSlotModelProvider(slot)).value;
    final models = ref.watch(aiModelsProvider);
    final info = switch ((current, models.value)) {
      (final current?, final list?) =>
        list.where((model) => model.id == current.model).firstOrNull,
      _ => null,
    };
    return PaperCard(
      key: ValueKey('aiSlot-${slot.name}'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_slotTitle(l10n, slot), style: textTheme.titleLarge),
            Text(_slotHint(l10n, slot)),
            const SizedBox(height: 12),
            if (current == null)
              const LinearProgressIndicator()
            else ...[
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(info?.name ?? current.model,
                      key: ValueKey('aiSlotModel-${slot.name}'),
                      style: textTheme.titleMedium),
                  if (current.model == current.defaultModel)
                    Chip(label: Text(l10n.aiModelDefault)),
                ],
              ),
              if (info != null)
                Text(typicalPrice(l10n, info, language, slot))
              else if (models.hasError)
                Text(l10n.aiModelsOffline),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: KritzelButton(
                key: ValueKey('aiChooseModel-${slot.name}'),
                label: l10n.aiChooseModel,
                icon: KIcons.tune,
                rank: ActionRank.secondary,
                onPressed: current == null
                    ? null
                    : () => Navigator.of(context).push(themedRoute<void>(
                          (_) => ModelPicker(slot),
                        )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
