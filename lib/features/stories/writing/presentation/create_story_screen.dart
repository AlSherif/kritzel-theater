// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiTextLanguageOf;
import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/story_making.dart';
import 'one_tap_screen.dart';
import 'story_doors.dart' show openStoryMaker;
import 'writing_providers.dart';
import 'writing_widgets.dart';

/// One way to create a story in the chooser: its icon, title, line and what it opens. The list
/// is [createStoryWays]; plan 4 adds "One idea, one tap".
final class CreateStoryWay {
  const CreateStoryWay({
    required this.making,
    required this.key,
    required this.icon,
    required this.title,
    required this.line,
    required this.open,
  });

  final StoryMaking making;
  final String key;
  final IconData icon;
  final String Function(AppLocalizations l10n) title;
  final String Function(AppLocalizations l10n) line;

  /// Opens the way in place of the chooser.
  final Future<void> Function(BuildContext context) open;
}

/// The ways to create a story, in their fixed order (moving them would confuse a child).
final List<CreateStoryWay> createStoryWays = [
  CreateStoryWay(
    making: StoryMaking.picture,
    key: 'createFromPicture',
    icon: Icons.photo_camera,
    title: (l10n) => l10n.createFromPicture,
    line: (l10n) => l10n.createFromPictureLine,
    open: (context) => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => OneTapScreen(language: aiTextLanguageOf(context)))),
  ),
  CreateStoryWay(
    making: StoryMaking.picks,
    key: 'createFromLibrary',
    icon: Icons.collections_bookmark,
    title: (l10n) => l10n.createFromLibrary,
    line: (l10n) => l10n.createFromLibraryLine,
    open: (context) => openStoryMaker(context),
  ),
];

/// "Create a story" (plan one-tap-story, Decision 13): the home's and the Stories tab's button.
Future<void> openCreateStory(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const CreateStoryScreen()));

/// The chooser of the ways to create a story: one big card per way; the way used last on this
/// device is marked "Last time" and has the focus. Choosing one remembers it and opens it in
/// place of the chooser. A choice made while creating, never a setting.
class CreateStoryScreen extends ConsumerStatefulWidget {
  const CreateStoryScreen({super.key});

  @override
  ConsumerState<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _CreateStoryScreenState extends ConsumerState<CreateStoryScreen> {
  StoryMaking? _last;
  var _loaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(createStoryChoicesProvider).last().then((last) {
      if (mounted) {
        setState(() {
          _last = last;
          _loaded = true;
        });
      }
    }));
  }

  Future<void> _choose(CreateStoryWay way) async {
    unawaited(ref.read(createStoryChoicesProvider).remember(way.making));
    final navigator = Navigator.of(context);
    // The way replaces the chooser: back from it returns to where the family came from.
    navigator.pop();
    await way.open(navigator.context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
          title: Text(l10n.createStory),
          actions: [ScreenHint(id: 'createStory', text: l10n.hintCreateStory)]),
      body: SafeArea(
        child: !_loaded
            ? const SizedBox.shrink()
            : writingColumn(ListView(
                key: const ValueKey('createStoryWays'),
                padding: const EdgeInsets.all(16),
                children: [
                  for (final way in createStoryWays)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _WayCard(
                        way: way,
                        last: way.making == _last,
                        onTap: () => _choose(way),
                      ),
                    ),
                ],
              )),
      ),
    );
  }
}

class _WayCard extends StatelessWidget {
  const _WayCard({required this.way, required this.last, required this.onTap});

  final CreateStoryWay way;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      key: ValueKey(way.key),
      clipBehavior: Clip.antiAlias,
      color: last ? colors.primaryContainer : null,
      child: InkWell(
        autofocus: last,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Icon(way.icon, size: 48, color: colors.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (last)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Chip(
                          key: ValueKey('${way.key}-last'),
                          label: Text(l10n.createStoryLastTime),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    Text(way.title(l10n), style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(way.line(l10n), style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 32),
            ]),
          ),
        ),
      ),
    );
  }
}
