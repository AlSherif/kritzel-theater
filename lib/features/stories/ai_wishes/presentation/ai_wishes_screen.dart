// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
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
    final shapes = KritzelThemeScope.of(context).shapes;
    return PaperScreen(
      title: l10n.aiWishesTitle,
      screenId: 'aiWishes',
      body: FutureBuilder<AiWishes>(
        future: _wishes,
        builder: (context, snapshot) {
          final wishes = snapshot.data;
          if (wishes == null) {
            return const Center(child: WaitingMark());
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
                      KeyedSubtree(
                        key: const ValueKey('aiWishesEmpty'),
                        child: shapes.surface(
                          SurfaceKind.note,
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(l10n.aiWishesEmpty,
                                textAlign: TextAlign.center,
                                style: textTheme.titleMedium),
                          ),
                        ),
                      )
                    else ...[
                      if (wishes.since case final since?)
                        Text(l10n.aiWishesSince(since),
                            key: const ValueKey('aiWishesSince'),
                            style: textTheme.titleMedium),
                      const SizedBox(height: 8),
                      shapes.surface(
                        SurfaceKind.card,
                        Column(
                          children: [
                            for (final (i, row) in wishes.rows.indexed)
                              ListTile(
                                key: ValueKey('aiWish-$i'),
                                minTileHeight: 56,
                                title: Text(wishKindLabel(l10n, row.kind)),
                                subtitle: Text(row.word ?? l10n.aiWishesNoName,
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
                          KritzelButton(
                            key: const ValueKey('aiWishesCopy'),
                            onPressed: () => _copy(wishes),
                            icon: KIcons.duplicate,
                            label: l10n.aiWishesCopy,
                          ),
                          KritzelButton(
                            key: const ValueKey('aiWishesClear'),
                            rank: ActionRank.secondary,
                            onPressed: _clear,
                            icon: KIcons.delete,
                            label: l10n.aiWishesClear,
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
    );
  }

  Future<void> _copy(AiWishes wishes) async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(
        ClipboardData(text: wishesText(l10n, wishes, today: DateTime.now())));
    if (mounted) showNote(context, l10n.aiWishesCopied);
  }

  Future<void> _clear() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showPaperDialog<bool>(
      context,
      builder: (context) => PaperDialog(
        title: l10n.aiWishesClear,
        body: Text(l10n.aiWishesClearQuestion),
        actions: [
          ActionSpec(
            key: const ValueKey('aiWishesClearYes'),
            rank: ActionRank.secondary,
            label: l10n.aiWishesClearYes,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          // the safe choice last
          ActionSpec(
            key: const ValueKey('aiWishesClearNo'),
            label: MaterialLocalizations.of(context).cancelButtonLabel,
            onPressed: () => Navigator.of(context).pop(false),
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
