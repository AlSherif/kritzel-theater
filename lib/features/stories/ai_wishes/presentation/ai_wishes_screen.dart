// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../data/preferences_ai_wish_log.dart';
import '../domain/ai_wish.dart';

/// The wishes list on this device ([PreferencesAiWishLog]); tests override it.
final aiWishLogProvider = Provider<AiWishLog>((_) => PreferencesAiWishLog());

/// "What the AI asked for" (plan ai-wishes-and-test-stories): the words the writer's AI used
/// that the app doesn't know yet, with how many stories asked for each, since when; **Copy**
/// puts the list on the clipboard as plain text, **Clear** forgets it after a confirmation.
/// Opened from the settings hub, behind the parent gate.
class AiWishesScreen extends ConsumerStatefulWidget {
  const AiWishesScreen({super.key});

  @override
  ConsumerState<AiWishesScreen> createState() => _AiWishesScreenState();
}

class _AiWishesScreenState extends ConsumerState<AiWishesScreen> {
  late Future<AiWishes> _wishes = ref.read(aiWishLogProvider).read();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.aiWishesTitle)),
      body: SafeArea(
        child: FutureBuilder<AiWishes>(
          future: _wishes,
          builder: (context, snapshot) {
            final wishes = snapshot.data;
            if (wishes == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l10n.aiWishesIntro, style: textTheme.bodyLarge),
                      const SizedBox(height: 16),
                      if (wishes.isEmpty)
                        Card(
                          key: const ValueKey('aiWishesEmpty'),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(l10n.aiWishesEmpty,
                                textAlign: TextAlign.center,
                                style: textTheme.titleMedium),
                          ),
                        )
                      else ...[
                        if (wishes.since case final since?)
                          Text(l10n.aiWishesSince(since),
                              key: const ValueKey('aiWishesSince'),
                              style: textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Card(
                          child: Column(
                            children: [
                              for (final (i, row) in wishes.rows.indexed)
                                ListTile(
                                  key: ValueKey('aiWish-$i'),
                                  minTileHeight: 56,
                                  title: Text(wishKindLabel(l10n, row.kind)),
                                  subtitle: Text(
                                      row.word ?? l10n.aiWishesNoName,
                                      style: row.word == null
                                          ? const TextStyle(
                                              fontStyle: FontStyle.italic)
                                          : null),
                                  trailing: Text('${row.count}',
                                      style: textTheme.titleLarge),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 16,
                          runSpacing: 12,
                          children: [
                            FilledButton.icon(
                              key: const ValueKey('aiWishesCopy'),
                              style: FilledButton.styleFrom(
                                  minimumSize: const Size(160, 56)),
                              icon: const Icon(Icons.copy),
                              label: Text(l10n.aiWishesCopy),
                              onPressed: () => _copy(wishes),
                            ),
                            OutlinedButton.icon(
                              key: const ValueKey('aiWishesClear'),
                              style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(160, 56)),
                              icon: const Icon(Icons.delete_outline),
                              label: Text(l10n.aiWishesClear),
                              onPressed: _clear,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _copy(AiWishes wishes) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(
        ClipboardData(text: wishesText(l10n, wishes, today: DateTime.now())));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.aiWishesCopied)));
  }

  Future<void> _clear() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.aiWishesClearQuestion),
        actions: [
          TextButton(
            key: const ValueKey('aiWishesClearNo'),
            style: TextButton.styleFrom(minimumSize: const Size(88, 56)),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            key: const ValueKey('aiWishesClearYes'),
            style: FilledButton.styleFrom(minimumSize: const Size(88, 56)),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.aiWishesClearYes),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    final log = ref.read(aiWishLogProvider);
    await log.clear();
    if (!mounted) return;
    final wishes = log.read();
    setState(() {
      _wishes = wishes;
    });
  }
}

/// The label of [kind]; an unknown kind shows its word.
String wishKindLabel(AppLocalizations l10n, AiWishKind kind) => switch (kind) {
      AiWishKind.weather => l10n.aiWishKindWeather,
      AiWishKind.time => l10n.aiWishKindTime,
      AiWishKind.mood => l10n.aiWishKindMood,
      AiWishKind.season => l10n.aiWishKindSeason,
      AiWishKind.variant => l10n.aiWishKindVariant,
      AiWishKind.colour => l10n.aiWishKindColour,
      AiWishKind.wash => l10n.aiWishKindWash,
      AiWishKind.particles => l10n.aiWishKindParticles,
      AiWishKind.transition => l10n.aiWishKindTransition,
      AiWishKind.action => l10n.aiWishKindAction,
      AiWishKind.effect => l10n.aiWishKindEffect,
      AiWishKind.effectTail => l10n.aiWishKindEffectTail,
      AiWishKind.storyMood => l10n.aiWishKindStoryMood,
      AiWishKind.storyLook => l10n.aiWishKindStoryLook,
      _ => l10n.aiWishKindOther(kind.name),
    };

/// The list as plain text for the clipboard: a first line naming the app and [today], then one
/// row per line, `<kind>: <word> (<count>)`. Nothing else.
String wishesText(AppLocalizations l10n, AiWishes wishes,
        {required DateTime today}) =>
    [
      l10n.aiWishesCopyHeader(today),
      for (final row in wishes.rows)
        '${wishKindLabel(l10n, row.kind)}: '
            '${row.word ?? l10n.aiWishesNoName} (${row.count})',
    ].join('\n');
