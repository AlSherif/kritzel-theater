// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'hint_providers.dart';

/// The parent's hint setting on the "Sound and speech" page (plan screen-hints, Decision 7): the
/// switch "Spoken hints" (on by default; off: no hint plays by itself, the speaker buttons still
/// work) and "Play all hints again" (every hint plays once more by itself). The page sits behind
/// the settings hub's parent gate.
class HintSettingCard extends ConsumerStatefulWidget {
  const HintSettingCard({super.key});

  @override
  ConsumerState<HintSettingCard> createState() => _HintSettingCardState();
}

class _HintSettingCardState extends ConsumerState<HintSettingCard> {
  bool? _on;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final on = await ref.read(hintMemoryProvider).hintsOn();
    if (mounted) setState(() => _on = on);
  }

  Future<void> _set(bool on) async {
    final memory = ref.read(hintMemoryProvider);
    setState(() => _on = on);
    try {
      await memory.setHintsOn(on);
    } on Object {
      if (mounted) setState(() => _on = !on);
    }
  }

  Future<void> _playAllAgain() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final done = AppLocalizations.of(context).hintsPlayAgainDone;
    try {
      await ref.read(hintMemoryProvider).forgetAll();
    } on Object {
      return;
    }
    messenger?.showSnackBar(SnackBar(content: Text(done)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final on = _on;
    return Card(
      key: const ValueKey('hintSetting'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              key: const ValueKey('hintsOn'),
              minTileHeight: 72,
              secondary: Icon(Icons.volume_up_rounded,
                  size: 32, color: theme.colorScheme.primary),
              title:
                  Text(l10n.hintsSetting, style: theme.textTheme.titleMedium),
              subtitle: Text(l10n.hintsSettingHint),
              value: on ?? false,
              onChanged: on == null ? null : (value) => unawaited(_set(value)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: const ValueKey('hintsPlayAgain'),
                  onPressed: () => unawaited(_playAllAgain()),
                  icon: const Icon(Icons.replay),
                  label: Text(l10n.hintsPlayAgain),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 56),
                      textStyle: theme.textTheme.titleMedium),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
