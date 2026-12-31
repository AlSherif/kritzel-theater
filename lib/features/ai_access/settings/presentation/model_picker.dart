// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/search_field.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show DrawnIcon, KIcons, PaperScreen, ParentAreaScope, WaitingMark;
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';
import 'free_models.dart';
import 'model_slot_tile.dart';

/// The recommended models first, in [recommended]'s order, then the others cheapest first.
int Function(AiModelInfo, AiModelInfo) _byRecommendation(
        List<String> recommended, AiModelSlot slot) =>
    (a, b) {
      int rank(AiModelInfo model) {
        final index = recommended.indexOf(model.id);
        return index < 0 ? recommended.length : index;
      }

      final byRank = rank(a).compareTo(rank(b));
      if (byRank != 0) return byRank;
      final typical = typicalRequestOf(slot);
      return estimateCost(typical, a)
          .maxUsd
          .compareTo(estimateCost(typical, b).maxUsd);
    };

/// The mark of [model] in the picker: "Default", else "Recommended", else none.
Widget? _marks(AppLocalizations l10n, String model, SlotModel? current) =>
    model == current?.defaultModel
        ? Chip(label: Text(l10n.aiModelDefault))
        : (current?.recommended.contains(model) ?? false)
            ? Chip(label: Text(l10n.aiModelRecommended))
            : null;

/// The models that fit [slot], searchable: the measured ones from `models.json` (recommended
/// first, in their order; the default and the recommended ones marked), then, with the switch
/// on, the unmeasured free ones under a warning (plan provider-port).
class ModelPicker extends ConsumerStatefulWidget {
  const ModelPicker(this.slot, {super.key});

  final AiModelSlot slot;

  @override
  ConsumerState<ModelPicker> createState() => _ModelPickerState();
}

class _ModelPickerState extends ConsumerState<ModelPicker> {
  var _query = '';

  Future<void> _choose(String model) async {
    await ref.read(modelPreferencesProvider).choose(widget.slot, model);
    // The parent may have gone back while the choice was saved.
    if (!mounted) return;
    ref.invalidate(aiSlotModelProvider(widget.slot));
    await Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).toLanguageTag();
    final current = ref.watch(aiSlotModelProvider(widget.slot)).value;
    final models = ref.watch(aiModelsProvider);
    final allowsFree = ref.watch(aiAllowsFreeModelsProvider);
    final showFree = ref.watch(aiShowUnmeasuredFreeProvider);
    final query = _query.trim().toLowerCase();
    bool matches(AiModelInfo model) =>
        query.isEmpty ||
        model.id.toLowerCase().contains(query) ||
        model.name.toLowerCase().contains(query);
    Widget tile(AiModelInfo model, {bool unmeasured = false}) {
      final chosen = model.id == current?.model;
      return ListTile(
        key: ValueKey('aiModel-${model.id}'),
        minTileHeight: 72,
        selected: chosen,
        leading: DrawnIcon(chosen ? KIcons.doneCircle : KIcons.radio),
        title: Text(model.name),
        subtitle: Text(
            '${model.id}\n${typicalPrice(l10n, model, language, widget.slot)}'),
        isThreeLine: true,
        trailing: unmeasured
            ? Chip(label: Text(l10n.aiModelUnmeasured))
            : _marks(l10n, model.id, current),
        onTap: () => _choose(model.id),
      );
    }

    return ParentAreaScope(
      child: PaperScreen(
        title: l10n.aiChooseModel,
        screenId: 'aiModelPicker',
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SearchField(
                    key: const ValueKey('aiModelSearch'),
                    hintText: l10n.aiSearchModels,
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ),
                Expanded(
                  child: switch ((models, allowsFree, showFree)) {
                    (
                      AsyncData(value: final list),
                      AsyncData(value: final allows),
                      AsyncData(value: final show),
                    ) =>
                      () {
                        final listed = {
                          if (current != null) ...[
                            current.model,
                            current.defaultModel,
                            ...current.recommended,
                          ],
                        };
                        final picked = pickerModels(list,
                            slot: widget.slot,
                            listed: listed,
                            showUnmeasuredFree: show,
                            allowsFreeModels: allows,
                            inUse: current?.model);
                        final order = _byRecommendation(
                            current?.recommended ?? const [], widget.slot);
                        final measured = picked.measured.where(matches).toList()
                          ..sort(order);
                        final unmeasured = picked.unmeasured
                            .where(matches)
                            .toList()
                          ..sort(order);
                        if (measured.isEmpty && unmeasured.isEmpty) {
                          return Center(child: Text(l10n.aiNoModels));
                        }
                        final rows = [
                          for (final model in measured) tile(model),
                          if (unmeasured.isNotEmpty)
                            const UnmeasuredWarning(
                                key: ValueKey('aiUnmeasuredWarning')),
                          for (final model in unmeasured)
                            tile(model, unmeasured: true),
                        ];
                        return ListView.builder(
                          key: const ValueKey('aiModelList'),
                          itemCount: rows.length,
                          itemBuilder: (context, index) => rows[index],
                        );
                      }(),
                    (AsyncError(), _, _) => Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(l10n.aiModelsOffline,
                            key: const ValueKey('aiModelsOffline')),
                      ),
                    _ => const Center(child: WaitingMark()),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
