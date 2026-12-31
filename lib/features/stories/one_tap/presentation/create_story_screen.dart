// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiTextLanguageOf;
import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show figureCatalogProvider;
import 'package:kritzel_theater/features/themes/themes.dart'
    show DrawnTile, IconId, KIcons, PaperScreen, componentScaleOf, themedRoute;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../maker/maker.dart'
    show createStoryChoicesProvider, openStoryMaker, writingColumn;
import '../../stage_sets/stage_sets.dart' show stageSetLibraryProvider;
import '../../writing/writing.dart' show StoryMaking;
import 'library_doors.dart' show openOneTapOnStageSet;
import 'one_tap_providers.dart';
import 'one_tap_screen.dart';

/// One way to create a story in the chooser: its icon, title, line and what it opens. The list
/// is [createStoryWays].
final class CreateStoryWay {
  const CreateStoryWay({
    required this.making,
    required this.key,
    required this.icon,
    required this.title,
    required this.line,
    required this.open,
    this.needsFigures = false,
    this.needsStageSets = false,
  });

  final StoryMaking making;
  final String key;
  final IconId icon;
  final String Function(AppLocalizations l10n) title;
  final String Function(AppLocalizations l10n) line;

  /// Shown disabled, with "Scan a picture first", while the library has no cut-out figure
  /// ("One idea, one tap", plan story-types-b-c, Decision 9).
  final bool needsFigures;

  /// Shown disabled, with "Make a stage set first", while the library has no stage set, and
  /// left out while the app has not wired the way into the library ("From a stage set", plan
  /// one-tap-from-anywhere).
  final bool needsStageSets;

  /// Why the way can't be chosen while it is disabled.
  String disabledLine(AppLocalizations l10n) => needsStageSets
      ? l10n.createFromStageSetNeedsOne
      : l10n.createFromIdeaNeedsFigures;

  /// Opens the way in place of the chooser.
  final Future<void> Function(BuildContext context) open;
}

/// The ways to create a story, in their fixed order (moving them would confuse a child).
final List<CreateStoryWay> createStoryWays = [
  CreateStoryWay(
    making: StoryMaking.picture,
    key: 'createFromPicture',
    icon: KIcons.storyFromPicture,
    title: (l10n) => l10n.createFromPicture,
    line: (l10n) => l10n.createFromPictureLine,
    open: (context) => Navigator.of(context).push(themedRoute<void>(
        (_) => OneTapScreen(language: aiTextLanguageOf(context)))),
  ),
  CreateStoryWay(
    making: StoryMaking.idea,
    key: 'createFromIdea',
    icon: KIcons.storyFromIdea,
    title: (l10n) => l10n.createFromIdea,
    line: (l10n) => l10n.createFromIdeaLine,
    needsFigures: true,
    open: (context) => Navigator.of(context).push(themedRoute<void>((_) =>
        OneTapScreen(
            language: aiTextLanguageOf(context), making: StoryMaking.idea))),
  ),
  CreateStoryWay(
    making: StoryMaking.picks,
    key: 'createFromLibrary',
    icon: KIcons.storyFromLibrary,
    title: (l10n) => l10n.createFromLibrary,
    line: (l10n) => l10n.createFromLibraryLine,
    open: (context) => openStoryMaker(context),
  ),
  CreateStoryWay(
    making: StoryMaking.picture,
    key: 'createFromStageSet',
    icon: KIcons.storyFromStageSet,
    title: (l10n) => l10n.createFromStageSet,
    line: (l10n) => l10n.createFromStageSetLine,
    needsStageSets: true,
    open: (context) async {
      final pick = ProviderScope.containerOf(context, listen: false)
          .read(pickForOneTapProvider);
      final stageSet = await pick?.stageSet(context);
      if (stageSet != null && context.mounted) {
        openOneTapOnStageSet(context, stageSet);
      }
    },
  ),
];

/// "Create a story" (plan one-tap-story, Decision 13): the home's and the Stories tab's button.
Future<void> openCreateStory(BuildContext context) => Navigator.of(context)
    .push(themedRoute<void>((_) => const CreateStoryScreen()));

/// The chooser of the ways to create a story: one big card per way; the way used last on this
/// device is marked "Last time" and has the focus. Choosing one remembers it and opens it in
/// place of the chooser. A choice made while creating, never a setting.
class CreateStoryScreen extends ConsumerStatefulWidget {
  const CreateStoryScreen({super.key});

  @override
  ConsumerState<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _CreateStoryScreenState extends ConsumerState<CreateStoryScreen> {
  /// The key of the card to mark "Last time".
  String? _last;
  var _hasFigures = false;
  var _hasStageSets = false;
  var _loaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final choices = ref.read(createStoryChoicesProvider);
    // The card taken last; from a version that stored only the way, the way's first card.
    final making = await choices.last();
    final last = await choices.lastWay() ??
        createStoryWays.where((w) => w.making == making).firstOrNull?.key;
    bool hasStageSets;
    try {
      hasStageSets =
          (await ref.read(stageSetLibraryProvider).stageSets()).isNotEmpty;
    } on Object {
      // Offered anyway: the picker shows what is there.
      hasStageSets = true;
    }
    bool hasFigures;
    try {
      hasFigures = (await ref.read(figureCatalogProvider).figures()).isNotEmpty;
    } on Object {
      // Offered anyway: the run says so if there is nothing to choose from.
      hasFigures = true;
    }
    if (!mounted) return;
    setState(() {
      _last = last;
      _hasFigures = hasFigures;
      _hasStageSets = hasStageSets;
      _loaded = true;
    });
  }

  Future<void> _choose(CreateStoryWay way) async {
    final choices = ref.read(createStoryChoicesProvider);
    unawaited(choices.remember(way.making));
    unawaited(choices.rememberWay(way.key));
    final navigator = Navigator.of(context);
    // The way replaces the chooser: back from it returns to where the family came from.
    navigator.pop();
    await way.open(navigator.context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canPick = ref.watch(pickForOneTapProvider) != null;
    final ways = [
      for (final way in createStoryWays)
        if (!way.needsStageSets || canPick) way,
    ];
    return PaperScreen(
      title: l10n.createStory,
      screenId: 'createStory',
      actions: [ScreenHint(id: 'createStory', text: l10n.hintCreateStory)],
      body: !_loaded
          ? const SizedBox.shrink()
          : writingColumn(LayoutBuilder(builder: (context, box) {
              // Two tiles beside each other; all in one row where the screen is wide and
              // low (a phone held sideways), so the four ways are on the first screen.
              final size = MediaQuery.sizeOf(context);
              final perRow = size.width > size.height && size.height < 600
                  ? ways.length
                  : 2;
              const gap = 12.0;
              final width = (box.maxWidth - 32 - gap * (perRow - 1)) / perRow;
              final k = componentScaleOf(context);
              final tile = (width * 0.86).clamp(96.0, 190.0 * k);
              return ListView(
                key: const ValueKey('createStoryWays'),
                padding: const EdgeInsets.all(16),
                children: [
                  for (var i = 0; i < ways.length; i += perRow)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var j = i; j < i + perRow; j++) ...[
                            if (j > i) const SizedBox(width: gap),
                            Expanded(
                              child: j >= ways.length
                                  ? const SizedBox.shrink()
                                  : _Way(
                                      way: ways[j],
                                      last: ways[j].key == _last,
                                      tileHeight: tile,
                                      onTap: (ways[j].needsFigures &&
                                                  !_hasFigures) ||
                                              (ways[j].needsStageSets &&
                                                  !_hasStageSets)
                                          ? null
                                          : () => _choose(ways[j]),
                                    ),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              );
            })),
    );
  }
}

/// One way: its drawn tile (the icon over the title), under it "Last time", what the way
/// does, and why it can't be chosen while it is disabled.
class _Way extends StatelessWidget {
  const _Way(
      {required this.way,
      required this.last,
      required this.tileHeight,
      required this.onTap});

  final CreateStoryWay way;
  final bool last;
  final double tileHeight;

  /// Null: the way is disabled (it says why).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final enabled = onTap != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: enabled ? 1 : 0.45,
          child: SizedBox(
            height: tileHeight,
            child: DrawnTile(
              key: ValueKey(way.key),
              label: way.title(l10n),
              icon: way.icon,
              selected: last && enabled ? true : null,
              autofocus: last && enabled,
              onTap: onTap,
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (last)
          Text(l10n.createStoryLastTime,
              key: ValueKey('${way.key}-last'),
              textAlign: TextAlign.center,
              style:
                  theme.textTheme.labelLarge?.copyWith(color: colors.primary)),
        Text(way.line(l10n),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: enabled ? null : theme.disabledColor)),
        if (!enabled) ...[
          const SizedBox(height: 4),
          Text(way.disabledLine(l10n),
              key: ValueKey('${way.key}-disabled'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.error)),
        ],
      ],
    );
  }
}
