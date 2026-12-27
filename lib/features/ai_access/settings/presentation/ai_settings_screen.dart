// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';
import 'audience_card.dart';
import 'connection_card.dart';
import 'consent_card.dart';
import 'cost_gate_card.dart';
import 'fine_words_card.dart';
import 'free_models.dart';
import 'model_slot_tile.dart';
import 'way_card.dart';

/// The model slots in the order the AI settings show them: pictures, then the story's two steps
/// in the order they run, "Writes the story" before "Sets the stage" (plan writer-slot).
const settingsSlots = [
  AiModelSlot.vision,
  AiModelSlot.writer,
  AiModelSlot.story,
];

/// The grown-ups' AI settings ("AI (OpenRouter)", behind the parent gate of the settings hub;
/// ADR-0016): connect by signing in on OpenRouter or by pasting a key (the consent follows right
/// after), see the key's label, limit and usage, give or withdraw the consent, switch the cost
/// gate on with its daily limit, choose who the stories are for ([AudienceCard]), choose the
/// model per slot with its price, disconnect.
class AiSettingsScreen extends ConsumerWidget {
  const AiSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final connection = ref.watch(aiConnectionProvider);
    final managed = ref.watch(managedAiAccessProvider);
    final way = ref.watch(aiWayProvider).value;
    final managedWay = managed != null && way == managed.providerId;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsAi)),
      body: SafeArea(
        child: SingleChildScrollView(
          key: const ValueKey('aiSettingsList'),
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(managed == null ? l10n.aiIntro : l10n.aiIntroManaged,
                      style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 24),
                  if (managed != null) ...[
                    WayCard(managed: managed, way: way),
                    const SizedBox(height: 16),
                  ],
                  if (managedWay)
                    managed.settingsSection()
                  else if (managed == null || way != null)
                    switch (connection) {
                      AsyncData(:final value) => ConnectionCard(value),
                      AsyncError() => const ConnectionCard(AiDisconnected()),
                      _ => const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                    },
                  const SizedBox(height: 16),
                  const ConsentCard(),
                  const SizedBox(height: 16),
                  const CostGateCard(),
                  const SizedBox(height: 16),
                  const AudienceCard(),
                  const SizedBox(height: 16),
                  const FineWordsCard(),
                  if (connection.value is AiConnected) ...[
                    const SizedBox(height: 32),
                    Text(l10n.aiModels,
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    for (final slot in settingsSlots) SlotTile(slot),
                    const SizedBox(height: 8),
                    const FreeModelsSwitch(),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
