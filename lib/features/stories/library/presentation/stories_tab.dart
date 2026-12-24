// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/full_sheet.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/tile_label.dart';
import '../domain/story.dart';
import '../domain/story_library.dart';
import '../domain/story_versions.dart';
import 'story_audience_chip.dart';
import 'story_editing.dart';
import 'report_story.dart';
import 'story_providers.dart';
import 'story_stage.dart';

/// Opens story [story] somewhere else (wired by the app: the writer's review, "Make a new story
/// from this").
/// Completes when what it opened is closed again (the tab opens one thing at a time).
typedef OpenStory = Future<void> Function(BuildContext context, StoryId story);

/// Which stories the Stories tab shows (plan prompt-screen, Decision 14): "All" groups a story's
/// versions into one card (plan versions-and-translation), the others list stories singly.
enum StoriesFilter { all, drafts, samples }

/// What the family picked for a version in the versions sheet.
enum _VersionAction { open, edit, makeNewFrom, translate, delete }

/// The library's Stories tab (a body without a Scaffold; the app shell hosts it): "Create a
/// story" ([onMakeStory]), a filter row (all, drafts, and samples once there are any), then the
/// stored stories as cards (the first source picture, or paper, the title, the language, the
/// marks as chips and the date), newest first. Under "All", the stories linked by "based on"
/// (versions and translations, plan versions-and-translation) share one card: the newest version
/// with its number ("Version 3"), a badge with the chain's languages when it has more than one,
/// and "Versions", a sheet listing every version with its number, language, date and marks,
/// each with the card's actions. Tapping a story or its round "Play" button
/// plays it in its own language (in the theater, through [StoryStage]); tapping a draft opens it in the review ([onOpenDraft]).
/// Every card offers "Edit" (the story editor, through [StoryEditing]; plan record-in-place) and
/// a menu with "Make a new story from this" ([onMakeNewFrom]) and "Translate into …"
/// ([onTranslate]); deleting is behind the
/// parent gate, which says how many stories were made from it (they are rebased). A story of a
/// newer app version or a damaged one shows, but doesn't play. Without stories it says where
/// they come from. The writer's doors come from the app shell: this part doesn't use `maker` or `writing`.
class StoriesTab extends ConsumerStatefulWidget {
  const StoriesTab(
      {super.key,
      this.onMakeStory,
      this.onOpenDraft,
      this.onMakeNewFrom,
      this.onTranslate});

  /// Null: no "Create a story" button.
  final void Function(BuildContext context)? onMakeStory;

  /// Null: a draft plays like any story.
  final OpenStory? onOpenDraft;

  /// Null: no "Make a new story from this".
  final OpenStory? onMakeNewFrom;

  /// Null: no "Translate into …" (plan versions-and-translation).
  final OpenStory? onTranslate;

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

  /// Does [action] for [story] (from its card or the versions sheet).
  /// "Report this" for [story] (plan language-check): read whole, then the report's gate.
  Future<void> _report(StorySummary story) async {
    try {
      final full = await _library.story(story.id);
      if (full == null || !mounted) return;
      await reportStory(context, full);
    } on Object {
      // Can't be read now: nothing to report.
    }
  }

  Future<void> _act(StorySummary story, _VersionAction action) async {
    switch (action) {
      case _VersionAction.open:
        await _open(story);
      case _VersionAction.edit:
        await _once(
            () => ref.read(storyEditingProvider).edit(context, story.id));
      case _VersionAction.makeNewFrom:
        if (widget.onMakeNewFrom case final make?) {
          await _once(() => make(context, story.id));
        }
      case _VersionAction.translate:
        if (widget.onTranslate case final translate?) {
          await _once(() => translate(context, story.id));
        }
      case _VersionAction.delete:
        await _delete(story);
    }
  }

  /// The versions sheet of [chain]: every version with its number, language, date and marks;
  /// what the family picks there is done once the sheet is closed.
  Future<void> _versions(StoryChain chain) async {
    final picked = await showFullSheet<(StorySummary, _VersionAction)>(context,
        closeKey: 'storyVersionsClose',
        builder: (context) => _VersionsSheet(
              chain: chain,
              makeNewFrom: widget.onMakeNewFrom != null,
              translate: widget.onTranslate != null,
            ));
    if (picked == null || !mounted) return;
    await _act(picked.$1, picked.$2);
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
    final versions = {
      for (final chain in storyChains(stories))
        for (final v in chain.versions) v.story.id: v,
    };
    // "All": one card per chain (its newest version); the other filters: each story.
    final List<({StoryVersion version, StoryChain? chain})> cards =
        filter == StoriesFilter.all
            ? [
                for (final chain in storyChains(stories))
                  (
                    version: chain.shown,
                    chain: chain.versions.length > 1 ? chain : null
                  ),
              ]
            : [
                for (final story in stories)
                  if (switch (filter) {
                    StoriesFilter.all => true,
                    StoriesFilter.drafts => story.isDraft,
                    StoriesFilter.samples =>
                      story.marks.contains(SystemMark.sample),
                  })
                    (version: versions[story.id]!, chain: null),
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
        if (cards.isEmpty)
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
            itemCount: cards.length,
            itemBuilder: (context, index) {
              final (:version, :chain) = cards[index];
              final story = version.story;
              return _StoryCard(
                story: story,
                version: chain == null ? null : version.number,
                languages: chain == null || chain.languages.length < 2
                    ? null
                    : chain.languages,
                onVersions: chain == null ? null : () => _versions(chain),
                onOpen: () => _act(story, _VersionAction.open),
                onDelete: () => _act(story, _VersionAction.delete),
                onEdit: story.problem == null
                    ? () => _act(story, _VersionAction.edit)
                    : null,
                onMakeNewFrom:
                    widget.onMakeNewFrom != null && story.problem == null
                        ? () => _act(story, _VersionAction.makeNewFrom)
                        : null,
                onTranslate: widget.onTranslate != null && story.problem == null
                    ? () => _act(story, _VersionAction.translate)
                    : null,
                onReport: story.problem == null ? () => _report(story) : null,
              );
            },
          ),
        ),
      ],
    );
  }
}

/// A story's card: its first source picture (or paper), title, language and date; a note
/// instead of playing when it can't be read here. The newest version of a chain also shows its
/// [version] number, the chain's [languages] when there are several, and "Versions"
/// ([onVersions]).
class _StoryCard extends StatelessWidget {
  const _StoryCard(
      {required this.story,
      required this.onOpen,
      required this.onDelete,
      this.onEdit,
      this.onMakeNewFrom,
      this.onTranslate,
      this.onReport,
      this.version,
      this.languages,
      this.onVersions});

  final StorySummary story;

  /// "Report this" (plan language-check).
  final VoidCallback? onReport;
  final VoidCallback onOpen;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onMakeNewFrom;
  final VoidCallback? onTranslate;

  /// The version's number in its chain; null for a story without other versions.
  final int? version;

  /// The chain's languages when it has more than one; null otherwise.
  final List<String>? languages;
  final VoidCallback? onVersions;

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
                    // The newest version's number; a tap lists every version.
                    if ((version, onVersions) case (final n?, final open?))
                      Tooltip(
                        message: l10n.storyVersions,
                        child: ActionChip(
                          key: ValueKey('storyVersions-$id'),
                          avatar: const Icon(Icons.layers),
                          label: Text(l10n.storyVersionNumber(n)),
                          materialTapTargetSize: MaterialTapTargetSize.padded,
                          onPressed: open,
                        ),
                      ),
                    if (languages == null)
                      Chip(
                        key: ValueKey('storyLanguage-$id'),
                        label: Text(story.language.toUpperCase()),
                        visualDensity: VisualDensity.compact,
                      )
                    else if (languages case final all?)
                      Semantics(
                        label: l10n.storyLanguages(
                            all.map((l) => _languageName(l10n, l)).join(', ')),
                        excludeSemantics: true,
                        child: Chip(
                          key: ValueKey('storyLanguages-$id'),
                          avatar: const Icon(Icons.translate),
                          label:
                              Text(all.map((l) => l.toUpperCase()).join(' · ')),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    if (story.audience case final audience?)
                      StoryAudienceChip(audience,
                          key: ValueKey('storyAudience-$id')),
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
                if (onMakeNewFrom != null ||
                    onTranslate != null ||
                    onReport != null)
                  _StoryMenu(
                      id: id,
                      language: story.language,
                      onMakeNewFrom: onMakeNewFrom,
                      onTranslate: onTranslate,
                      onReport: onReport),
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

/// The language [tag]'s name ("German", "English"), or the tag itself.
String _languageName(AppLocalizations l10n, String tag) => switch (tag) {
      'de' => l10n.storyLanguageGerman,
      'en' => l10n.storyLanguageEnglish,
      _ => tag.toUpperCase(),
    };

/// "Translate into English" / "Ins Deutsche übersetzen" for a story in [language].
String _translateLabel(AppLocalizations l10n, String language) =>
    translationTargetOf(language) == 'de'
        ? l10n.translateIntoGerman
        : l10n.translateIntoEnglish;

/// A story's menu (key `storyMenu-<id>`): "Make a new story from this", "Translate into …" and
/// "Report this" (plan language-check).
class _StoryMenu extends StatelessWidget {
  const _StoryMenu(
      {required this.id,
      required this.language,
      this.onMakeNewFrom,
      this.onTranslate,
      this.onReport});

  final String id;
  final String language;
  final VoidCallback? onMakeNewFrom;
  final VoidCallback? onTranslate;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<VoidCallback>(
      key: ValueKey('storyMenu-$id'),
      tooltip: l10n.storyMore,
      constraints: const BoxConstraints(minWidth: 200),
      icon: const Icon(Icons.more_vert),
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        if (onMakeNewFrom case final make?)
          PopupMenuItem(
            key: ValueKey('makeNewFromStory-$id'),
            value: make,
            height: 56,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.call_split),
              title: Text(l10n.makeNewFromStory),
            ),
          ),
        if (onTranslate case final translate?)
          PopupMenuItem(
            key: ValueKey('translateStory-$id'),
            value: translate,
            height: 56,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.translate),
              title: Text(_translateLabel(l10n, language)),
            ),
          ),
        if (onReport case final report?)
          PopupMenuItem(
            key: ValueKey('reportStory-$id'),
            value: report,
            height: 56,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.flag_outlined),
              title: Text(l10n.reportThis),
            ),
          ),
      ],
    );
  }
}

/// The versions of a chain (plan versions-and-translation): newest first, each with its
/// number, language, date and marks, and the card's actions; picking one closes the sheet with
/// the story and the action.
class _VersionsSheet extends StatelessWidget {
  const _VersionsSheet(
      {required this.chain,
      required this.makeNewFrom,
      required this.translate});

  final StoryChain chain;
  final bool makeNewFrom;
  final bool translate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final shown = chain.shown.story;
    void pick(StorySummary story, _VersionAction action) =>
        Navigator.of(context).pop((story, action));
    return SingleChildScrollView(
      key: const ValueKey('storyVersionsSheet'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
              l10n.storyVersionsOf(
                  shown.title.isEmpty ? l10n.storyUnnamed : shown.title),
              key: const ValueKey('storyVersionsTitle'),
              style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final (:story, :number) in chain.versions)
            Card(
              key: ValueKey('storyVersion-${story.id.value}'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(story.title.isEmpty ? l10n.storyUnnamed : story.title,
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(l10n.storyVersionNumber(number),
                              key: ValueKey(
                                  'storyVersionNumber-${story.id.value}'),
                              style: theme.textTheme.labelLarge),
                          Chip(
                            label: Text(story.language.toUpperCase()),
                            visualDensity: VisualDensity.compact,
                          ),
                          Text(MaterialLocalizations.of(context)
                              .formatMediumDate(story.updatedAt.toLocal())),
                          if (story.audience case final audience?)
                            StoryAudienceChip(audience,
                                key: ValueKey(
                                    'storyVersionAudience-${story.id.value}')),
                          for (final mark in story.marks)
                            if (mark == SystemMark.draft)
                              Chip(
                                avatar: const Icon(Icons.edit_note),
                                label: Text(l10n.markDraft),
                                visualDensity: VisualDensity.compact,
                              )
                            else if (mark == SystemMark.sample)
                              Chip(
                                avatar: const Icon(Icons.star_outline),
                                label: Text(l10n.markSample),
                                visualDensity: VisualDensity.compact,
                              ),
                        ]),
                    if (story.problem == null)
                      Wrap(spacing: 4, runSpacing: 4, children: [
                        IconButton.filled(
                          key: ValueKey('storyVersionOpen-${story.id.value}'),
                          tooltip: story.isDraft
                              ? l10n.storyReviewTitle
                              : l10n.playStory,
                          constraints:
                              const BoxConstraints(minWidth: 56, minHeight: 56),
                          icon: Icon(
                              story.isDraft ? Icons.edit : Icons.play_arrow),
                          onPressed: () => pick(story, _VersionAction.open),
                        ),
                        IconButton(
                          key: ValueKey('storyVersionEdit-${story.id.value}'),
                          tooltip: l10n.editStory,
                          constraints:
                              const BoxConstraints(minWidth: 56, minHeight: 56),
                          icon: const Icon(Icons.edit_note),
                          onPressed: () => pick(story, _VersionAction.edit),
                        ),
                        if (makeNewFrom)
                          IconButton(
                            key: ValueKey('storyVersionNew-${story.id.value}'),
                            tooltip: l10n.makeNewFromStory,
                            constraints: const BoxConstraints(
                                minWidth: 56, minHeight: 56),
                            icon: const Icon(Icons.call_split),
                            onPressed: () =>
                                pick(story, _VersionAction.makeNewFrom),
                          ),
                        if (translate)
                          IconButton(
                            key: ValueKey(
                                'storyVersionTranslate-${story.id.value}'),
                            tooltip: _translateLabel(l10n, story.language),
                            constraints: const BoxConstraints(
                                minWidth: 56, minHeight: 56),
                            icon: const Icon(Icons.translate),
                            onPressed: () =>
                                pick(story, _VersionAction.translate),
                          ),
                        IconButton(
                          key: ValueKey('storyVersionDelete-${story.id.value}'),
                          tooltip: l10n.delete,
                          constraints:
                              const BoxConstraints(minWidth: 56, minHeight: 56),
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => pick(story, _VersionAction.delete),
                        ),
                      ])
                    else
                      Align(
                        alignment: Alignment.centerRight,
                        child: IconButton(
                          key: ValueKey('storyVersionDelete-${story.id.value}'),
                          tooltip: l10n.delete,
                          constraints:
                              const BoxConstraints(minWidth: 56, minHeight: 56),
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => pick(story, _VersionAction.delete),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
