// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show VoiceSource;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/tile_label.dart';
import '../domain/story.dart';
import '../domain/story_library.dart';
import 'story_play.dart';
import 'story_providers.dart';

/// The library's Stories tab (a body without a Scaffold; the app shell hosts it): the stored
/// stories as cards (the first source picture, or paper, the title, the language and the date),
/// newest first. Tapping a card plays the story in its own language; deleting is behind the
/// parent gate. A story of a newer app version or a damaged one shows, but doesn't play. Without
/// stories it says where they will come from (the story writer).
class StoriesTab extends ConsumerStatefulWidget {
  const StoriesTab({super.key, this.voice});

  /// Speaks the played stories; null = the theater's voice (tests pass a fake).
  @visibleForTesting
  final VoiceSource? voice;

  @override
  ConsumerState<StoriesTab> createState() => _StoriesTabState();
}

class _StoriesTabState extends ConsumerState<StoriesTab>
    with AutomaticKeepAliveClientMixin {
  late final StoryLibrary _library = ref.read(storyLibraryProvider);
  StreamSubscription<void>? _changes;
  // Only the newest load's result is shown.
  var _generation = 0;
  List<StorySummary>? _stories;
  var _failed = false;
  // A play is starting or running: further taps wait for it (no second theater on a double tap).
  var _playing = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _changes = _library.changes.listen((_) => _reload());
    _reload();
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    try {
      final stories = await _library.stories();
      if (!mounted || generation != _generation) return;
      setState(() => _stories = stories);
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _play(StoryId id) async {
    if (_playing) return;
    _playing = true;
    try {
      await playStoredStory(context, ref, id, voice: widget.voice);
    } finally {
      _playing = false;
    }
  }

  Future<void> _delete(StorySummary story) async {
    final l10n = AppLocalizations.of(context);
    if (await confirmByParent(context, action: l10n.deleteStoryQuestion)) {
      await _library.delete(story.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final stories = _stories;
    if (stories == null) {
      return _failed
          ? const SizedBox.shrink()
          : const Center(child: CircularProgressIndicator());
    }
    final l10n = AppLocalizations.of(context);
    if (stories.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_stories,
                  size: 96, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text(
                l10n.storiesEmpty,
                key: const ValueKey('storiesEmpty'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
        ),
      );
    }
    return CustomScrollView(
      key: const ValueKey('libraryStories'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverGrid.builder(
            gridDelegate: libraryGridOf(context, childAspectRatio: 0.9),
            itemCount: stories.length,
            itemBuilder: (context, index) => _StoryCard(
              story: stories[index],
              onPlay: () => _play(stories[index].id),
              onDelete: () => _delete(stories[index]),
            ),
          ),
        ),
      ],
    );
  }
}

/// A story's card: its first source picture (or paper), title, language and date; a note
/// instead of playing when it can't be read here.
class _StoryCard extends StatelessWidget {
  const _StoryCard(
      {required this.story, required this.onPlay, required this.onDelete});

  final StorySummary story;
  final VoidCallback onPlay;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final id = story.id.value;
    final problem = switch (story.problem) {
      StoryRowProblem.newerVersion => l10n.storyNeedsUpdate,
      StoryRowProblem.damaged => l10n.storyDamaged,
      null => null,
    };
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(story.createdAt.toLocal());
    return Card(
      key: ValueKey('story-$id'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('playStory-$id'),
        onTap: problem == null ? onPlay : null,
        child: Column(
          children: [
            Expanded(
              child: Stack(children: [
                Positioned.fill(
                  child: _SourcePicture(
                      key: ValueKey('storyPicture-$id'),
                      source: story.sources.firstOrNull),
                ),
                Positioned(
                  left: 8,
                  top: 8,
                  child: Chip(
                    key: ValueKey('storyLanguage-$id'),
                    label: Text(story.language.toUpperCase()),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                if (problem == null)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Tooltip(
                      message: l10n.playStory,
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: theme.colorScheme.primary,
                        child: Icon(Icons.play_arrow,
                            size: 32, color: theme.colorScheme.onPrimary),
                      ),
                    ),
                  ),
              ]),
            ),
            Row(
              children: [
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TileLabel(
                          story.title.isEmpty ? l10n.storyUnnamed : story.title,
                          maxLines: 1,
                          textAlign: TextAlign.start),
                      Text(problem ?? date,
                          key: problem == null
                              ? null
                              : ValueKey('storyProblem-$id'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                IconButton(
                  key: ValueKey('deleteStory-$id'),
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  tooltip: l10n.delete,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: onDelete,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The story's first source picture as the library shows it, or paper when it has none or the
/// picture is gone.
class _SourcePicture extends ConsumerStatefulWidget {
  const _SourcePicture({super.key, required this.source});

  final DrawingRef? source;

  @override
  ConsumerState<_SourcePicture> createState() => _SourcePictureState();
}

class _SourcePictureState extends ConsumerState<_SourcePicture> {
  late Future<Drawing?> _drawing = _find();

  Future<Drawing?> _find() async {
    final source = widget.source;
    if (source == null) return null;
    try {
      return await ref
          .read(figureCatalogProvider)
          .drawing(DrawingId(source.id));
    } catch (_) {
      return null;
    }
  }

  @override
  void didUpdateWidget(_SourcePicture old) {
    super.didUpdateWidget(old);
    if (old.source != widget.source) _drawing = _find();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Drawing?>(
        future: _drawing,
        builder: (context, snapshot) => switch (snapshot.data) {
          final drawing? => DrawingThumbnail(drawing: drawing),
          null => const _Paper(),
        },
      );
}

/// The paper placeholder of a story without a picture.
class _Paper extends StatelessWidget {
  const _Paper();

  @override
  Widget build(BuildContext context) => Card(
        key: const ValueKey('storyPaper'),
        color: const Color(0xFFFFF8E7),
        child: Center(
          child: Icon(Icons.auto_stories,
              size: 48, color: Theme.of(context).colorScheme.primary),
        ),
      );
}
