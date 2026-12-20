// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/tile_label.dart';
import '../domain/story.dart';
import '../domain/story_library.dart';
import 'story_editing.dart';
import 'story_providers.dart';
import 'story_stage.dart';

/// Opens story [story] somewhere else (wired by the app: the writer's review, "Make a new story
/// from this").
/// Completes when what it opened is closed again (the tab opens one thing at a time).
typedef OpenStory = Future<void> Function(BuildContext context, StoryId story);

/// Which stories the Stories tab shows (plan prompt-screen, Decision 14).
enum StoriesFilter { all, drafts, samples }

/// The library's Stories tab (a body without a Scaffold; the app shell hosts it): "Create a
/// story" ([onMakeStory]), a filter row (all, drafts, and samples once there are any), then the
/// stored stories as cards (the first source picture, or paper, the title, the language, the
/// marks as chips and the date), newest first. Tapping a story or its round "Play" button
/// plays it in its own language (in the theater, through [StoryStage]); tapping a draft opens it in the review ([onOpenDraft]).
/// Every card offers "Edit" (the story editor, through [StoryEditing]; plan record-in-place) and
/// "Make a new story from this" ([onMakeNewFrom]); deleting is behind the
/// parent gate, which says how many stories were made from it (they are rebased). A story of a
/// newer app version or a damaged one shows, but doesn't play. Without stories it says where
/// they come from. The writer's doors come from the app shell: this part doesn't use `writing`.
class StoriesTab extends ConsumerStatefulWidget {
  const StoriesTab(
      {super.key, this.onMakeStory, this.onOpenDraft, this.onMakeNewFrom});

  /// Null: no "Create a story" button.
  final void Function(BuildContext context)? onMakeStory;

  /// Null: a draft plays like any story.
  final OpenStory? onOpenDraft;

  /// Null: no "Make a new story from this".
  final OpenStory? onMakeNewFrom;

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
  var _filter = StoriesFilter.all;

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

  Future<void> _open(StorySummary story) {
    final open = widget.onOpenDraft;
    return _once(story.isDraft && open != null
        ? () => open(context, story.id)
        : () => ref.read(storyStageProvider).playStory(context, story.id));
  }

  /// Runs [action] unless one is already running: a double tap opens one show, one review or
  /// makes one new story.
  Future<void> _once(Future<void> Function() action) async {
    if (_playing) return;
    _playing = true;
    try {
      await action();
    } finally {
      _playing = false;
    }
  }

  Future<void> _delete(StorySummary story) async {
    final l10n = AppLocalizations.of(context);
    final basedOn = (_stories ?? const <StorySummary>[])
        .where((s) => s.basedOn == story.id && s.id != story.id)
        .length;
    if (await confirmByParent(context,
        action: l10n.deleteStoryQuestion,
        detail: basedOn == 0 ? null : l10n.deleteStoryBasedOn(basedOn))) {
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
    final make = widget.onMakeStory;
    Widget makeButton() => FilledButton.icon(
          key: const ValueKey('storiesMakeStory'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 64)),
          onPressed: () => make!(context),
          icon: const Icon(Icons.auto_stories, size: 32),
          label: Text(l10n.createStory),
        );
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
              if (make != null) ...[
                const SizedBox(height: 24),
                makeButton(),
              ],
            ],
          ),
        ),
      );
    }
    final samples = stories.any((s) => s.marks.contains(SystemMark.sample));
    final filter = _filter == StoriesFilter.samples && !samples
        ? StoriesFilter.all
        : _filter;
    final shown = [
      for (final story in stories)
        if (switch (filter) {
          StoriesFilter.all => true,
          StoriesFilter.drafts => story.isDraft,
          StoriesFilter.samples => story.marks.contains(SystemMark.sample),
        })
          story,
    ];
    return CustomScrollView(
      key: const ValueKey('libraryStories'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          sliver: SliverToBoxAdapter(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (make != null) makeButton(),
                Wrap(
                  key: const ValueKey('storiesFilter'),
                  spacing: 8,
                  children: [
                    for (final (value, label) in [
                      (StoriesFilter.all, l10n.storiesFilterAll),
                      (StoriesFilter.drafts, l10n.storiesFilterDrafts),
                      if (samples)
                        (StoriesFilter.samples, l10n.storiesFilterSamples),
                    ])
                      ChoiceChip(
                        key: ValueKey('storiesFilter-${value.name}'),
                        label: Text(label),
                        selected: filter == value,
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        onSelected: (_) => setState(() => _filter = value),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (shown.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l10n.storiesNoneInFilter,
                  key: const ValueKey('storiesNoneInFilter'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverGrid.builder(
            gridDelegate: libraryGridOf(context, childAspectRatio: 0.9),
            itemCount: shown.length,
            itemBuilder: (context, index) => _StoryCard(
              story: shown[index],
              onOpen: () => _open(shown[index]),
              onDelete: () => _delete(shown[index]),
              onEdit: shown[index].problem == null
                  ? () => _once(() => ref
                      .read(storyEditingProvider)
                      .edit(context, shown[index].id))
                  : null,
              onMakeNewFrom: switch (widget.onMakeNewFrom) {
                final make? when shown[index].problem == null => () =>
                    _once(() => make(context, shown[index].id)),
                _ => null,
              },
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
      {required this.story,
      required this.onOpen,
      required this.onDelete,
      this.onEdit,
      this.onMakeNewFrom});

  final StorySummary story;
  final VoidCallback onOpen;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onMakeNewFrom;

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
    final title = story.title.isEmpty ? l10n.storyUnnamed : story.title;
    return Card(
      key: ValueKey('story-$id'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('playStory-$id'),
        onTap: problem == null ? onOpen : null,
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
                  right: 8,
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    Chip(
                      key: ValueKey('storyLanguage-$id'),
                      label: Text(story.language.toUpperCase()),
                      visualDensity: VisualDensity.compact,
                    ),
                    // Only the marks this version knows show; others are kept (ADR-0026).
                    for (final (mark, icon, label) in [
                      for (final mark in story.marks)
                        if (mark == SystemMark.draft)
                          (mark, Icons.edit_note, l10n.markDraft)
                        else if (mark == SystemMark.sample)
                          (mark, Icons.star_outline, l10n.markSample),
                    ])
                      Chip(
                        key: ValueKey('storyMark-$id-${mark.name}'),
                        avatar: Icon(icon),
                        label: Text(label),
                        visualDensity: VisualDensity.compact,
                        backgroundColor: theme.colorScheme.tertiaryContainer,
                      ),
                  ]),
                ),
                if (problem == null)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: story.isDraft
                        // A draft opens its review: its mark is the card's.
                        ? Tooltip(
                            message: l10n.storyReviewTitle,
                            child: CircleAvatar(
                              radius: 24,
                              backgroundColor: theme.colorScheme.primary,
                              child: Icon(Icons.edit,
                                  size: 32, color: theme.colorScheme.onPrimary),
                            ),
                          )
                        // A real round "Play" button (plan one-tap-story): at least 64 dp.
                        : Semantics(
                            // Its own node: the card's tap merges the rest.
                            container: true,
                            label: l10n.playStoryNamed(title),
                            button: true,
                            excludeSemantics: true,
                            child: IconButton.filled(
                              key: ValueKey('playStoryButton-$id'),
                              tooltip: l10n.playStory,
                              iconSize: 40,
                              constraints: const BoxConstraints(
                                  minWidth: 64, minHeight: 64),
                              onPressed: onOpen,
                              icon: const Icon(Icons.play_arrow),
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
                      TileLabel(title, maxLines: 1, textAlign: TextAlign.start),
                      Text(
                          problem ??
                              (story.madeByNewerVersion
                                  ? l10n.storyMadeByNewerVersion
                                  : date),
                          key: problem != null
                              ? ValueKey('storyProblem-$id')
                              : story.madeByNewerVersion
                                  ? ValueKey('storyNewer-$id')
                                  : null,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                if (onEdit != null)
                  IconButton(
                    key: ValueKey('editStory-$id'),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    tooltip: l10n.editStory,
                    icon: const Icon(Icons.edit_note),
                    onPressed: onEdit,
                  ),
                if (onMakeNewFrom != null)
                  IconButton(
                    key: ValueKey('makeNewFromStory-$id'),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    tooltip: l10n.makeNewFromStory,
                    icon: const Icon(Icons.call_split),
                    onPressed: onMakeNewFrom,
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
