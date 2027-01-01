// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../stage_sets/stage_sets.dart' show stageSetLibraryProvider;

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/pick_back.dart';
import '../../../../core/widgets/tile_label.dart';
import '../domain/picture_stories.dart';
import '../domain/story.dart';
import '../domain/story_audience.dart';
import '../domain/story_fields.dart';
import '../domain/story_library.dart';
import '../domain/story_versions.dart';
import 'story_audience_chip.dart';
import 'story_page.dart';
import 'story_editing.dart';
import 'report_story.dart';
import 'story_providers.dart';
import 'story_stage.dart';

/// The Stories tab's query, kept for the app run (ADR-0032).
final storiesFindProvider = findProvider();

/// The labels of the stories' fields ([storyFields]). [stageSets], [figures] and [pictures]
/// name the open choices by their ids; [tags] spells a tag.
FindLabels storyFindLabels(AppLocalizations l10n,
    {Map<String, String> stageSets = const {},
    Map<String, String> figures = const {},
    Map<String, String> pictures = const {},
    List<TagCount> tags = const []}) {
  String yesNo(String id, String yes, String no) =>
      id == StoryFind.yes ? yes : no;
  return FindLabels(
    target: (id) => switch (id) {
      StoryFind.title => l10n.findTitle,
      StoryFind.roles => l10n.findRoleNames,
      StoryFind.idea => l10n.findIdea,
      StoryFind.tags => l10n.findTags,
      StoryFind.lines => l10n.findLines,
      _ => id,
    },
    group: (id) => switch (id) {
      StoryFind.state => l10n.findState,
      StoryFind.language => l10n.findLanguage,
      StoryFind.madeHow => l10n.findMadeHow,
      StoryFind.audience => l10n.findAudience,
      StoryFind.ownVoices => l10n.findOwnVoices,
      StoryFind.stageSet => l10n.findHasStageSet,
      StoryFind.figure => l10n.findFigure,
      StoryFind.picture => l10n.findPicture,
      StoryFind.versions => l10n.findVersions,
      StoryFind.tags => l10n.findTags,
      _ => id,
    },
    choice: (group, id) => switch (group) {
      StoryFind.state => switch (id) {
          StoryFind.draft => l10n.storiesFilterDrafts,
          StoryFind.sample => l10n.storiesFilterSamples,
          _ => l10n.findStateFinished,
        },
      StoryFind.language => storyLanguageName(l10n, id),
      StoryFind.madeHow => switch (id) {
          StoryFind.fromPicture => l10n.findBasePicture,
          StoryFind.idea => l10n.findHowIdea,
          StoryFind.ownLines => l10n.findHowOwnLines,
          _ => l10n.findHowBuilt,
        },
      StoryFind.audience => audienceLabels(l10n, StoryAudience(id)).$2,
      StoryFind.ownVoices =>
        yesNo(id, l10n.findOwnVoicesYes, l10n.findOwnVoicesNo),
      StoryFind.stageSet => stageSets[id] ?? l10n.stageSetUnnamed,
      StoryFind.figure => figures[id] ?? l10n.findFigure,
      StoryFind.picture => pictures[id] ?? l10n.libraryOtherDrawing,
      StoryFind.versions => l10n.findNewestVersion,
      StoryFind.tags => tagSpelling(tags, id),
      _ => id,
    },
    sort: (id) => switch (id) {
      StoryFind.changed => l10n.findSortChanged,
      StoryFind.newest => l10n.findSortDate,
      StoryFind.title => l10n.findTitle,
      StoryFind.length => l10n.findLength,
      _ => id,
    },
    grouping: (id) => switch (id) {
      StoryFind.byStageSet => l10n.findHasStageSet,
      StoryFind.byPicture => l10n.findGroupPicture,
      StoryFind.byTag => l10n.findGroupTag,
      _ => id,
    },
    namedInMarks: {
      StoryFind.language,
      StoryFind.audience,
      StoryFind.stageSet,
      StoryFind.figure,
      StoryFind.picture,
      StoryFind.tags,
    },
    quick: (group: StoryFind.state, choice: StoryFind.draft),
  );
}

/// How the things a story names are called, by their ids: its stage sets, its figures and its
/// pictures.
typedef _Names = ({
  Map<String, String> stageSets,
  Map<String, String> figures,
  Map<String, String> pictures,
});

/// What the family picked for a version in the versions sheet.
enum _VersionAction { open, edit, makeNewFrom, translate, delete }

/// The library's Stories tab (a body without a Scaffold; the app shell hosts it): the stored
/// stories as cards (the first source picture, or paper, the title, the language, the marks as
/// chips and the date), found the way every tab is (plan library-filter-sort, ADR-0032): one
/// bar with the search field, its targets, the filters, the sort and the door "Create a story"
/// ([onMakeStory]), the filters in use as marks ("Drafts" is always offered), and the
/// groupings "by stage set", "by picture" and "by tag". While nothing is searched or
/// filtered, the stories linked by "based on" (versions and translations, plan
/// versions-and-translation) share one card: the newest version with its number ("Version
/// 3"), a badge with the chain's languages when it has more than one, and "Versions", a sheet
/// listing every version with its number, language, date and marks, each with the card's
/// actions; a search or a filter lists every story by itself (the filter "Newest version only"
/// keeps the others out). Tapping a story opens its page ([StoryPage], plan
/// item-pages-and-links); its round "Play" button plays it in its own language (in the
/// theater, through [StoryStage]); tapping a draft opens it in the review ([onOpenDraft]).
/// Every card offers "Edit" (the story editor, through [StoryEditing]; plan record-in-place) and
/// a menu with "Make a new story from this" ([onMakeNewFrom]) and "Translate into …"
/// ([onTranslate]); deleting is behind the
/// parent gate, which says how many stories were made from it (they are rebased). A story of a
/// newer app version or a damaged one shows, but doesn't play. Without stories it says where
/// they come from. The writer's doors come from the app shell: this part doesn't use `maker` or `writing`.
///
/// Pick mode (a long press or "Pick"): taps pick, and the one pick bar deletes the picked
/// stories behind one gate.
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
  final _followed = <ResourceKind, StreamSubscription<void>>{};
  // Only the newest load's result is shown.
  var _generation = 0;
  List<StorySummary>? _stories;

  /// The whole stories that could be read, for the search and the filters, by id.
  Map<StoryId, Story> _whole = const {};
  _Names _names = (stageSets: const {}, figures: const {}, pictures: const {});

  /// The ids of the pictures each story comes from.
  Map<StoryId, Set<String>> _fromPictures = const {};

  /// Whether what the search and the filters read was read once.
  var _complete = false;
  List<TagCount> _tags = const [];

  /// Null: not picking; else the picked stories.
  List<StoryId>? _picked;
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
    for (final subscription in _followed.values) {
      subscription.cancel();
    }
    super.dispose();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    try {
      final stories = await _library.stories();
      if (!mounted || generation != _generation) return;
      setState(() => _stories = stories);
      // The cards show at once; what the search reads of the whole stories follows.
      final whole = <StoryId, Story>{};
      for (final summary in stories) {
        if (summary.problem != null) continue;
        try {
          if (await _library.story(summary.id) case final story?) {
            whole[summary.id] = story;
          }
        } on Object {
          // Found by its row only.
        }
        if (!mounted || generation != _generation) return;
      }
      final (names, fromPictures) = await _thingsOf();
      if (!mounted || generation != _generation) return;
      setState(() {
        _whole = whole;
        _names = names;
        _fromPictures = fromPictures;
        _complete = true;
        _tags = countTags([for (final story in whole.values) story.tags]);
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() => _failed = true);
    }
  }

  /// What the stories use, as the filters read it: the names, and which pictures each story
  /// comes from; what can't be read keeps its plain label.
  Future<(_Names, Map<StoryId, Set<String>>)> _thingsOf() async {
    final stageSets = <String, String>{};
    final figures = <String, String>{};
    final pictures = <String, String>{};
    final fromPictures = <StoryId, Set<String>>{};
    final names = (stageSets: stageSets, figures: figures, pictures: pictures);
    try {
      final users = await usersOfPictureThings(_library);
      // Read only what a story names: a library nothing asks stays closed.
      if (users.isEmpty || !mounted) return (names, fromPictures);
      final catalog = ref.read(figureCatalogProvider);
      final stageSetLibrary =
          users.keys.any((thing) => thing.kind == ResourceKind.stageSet)
              ? ref.read(stageSetLibraryProvider)
              : null;
      _follow(ResourceKind.drawing, catalog.changes);
      if (stageSetLibrary != null) {
        _follow(ResourceKind.stageSet, stageSetLibrary.changes);
      }
      final cut = {
        for (final figure in await catalog.figures(withPlates: true))
          figure.id: figure,
      };
      for (final figure in cut.values) {
        if (figure.name case final name?) figures[figure.id.value] = name;
      }
      final sets = await stageSetLibrary?.stageSets() ?? const [];
      for (final set in sets) {
        if (set.title case final title?) stageSets[set.id.value] = title;
      }
      final drawings = await catalog.drawings();
      final stored = {for (final drawing in drawings) drawing.id};
      for (final MapEntry(key: story, value: from)
          in picturesOfStories(users, stageSets: sets, figures: cut).entries) {
        // A picture deleted since is no choice.
        final there = {
          for (final picture in from)
            if (stored.contains(picture)) picture.value,
        };
        if (there.isNotEmpty) fromPictures[story] = there;
      }
      if (fromPictures.isEmpty) return (names, fromPictures);
      final scanned = scannedDrawings(drawings);
      final titles = <DrawingId, String>{};
      for (final drawing in scanned) {
        final title = (await catalog.drawingMetadata(drawing.id))
            ?.description
            ?.title
            ?.trim();
        if (title != null && title.isNotEmpty) titles[drawing.id] = title;
      }
      if (mounted) pictures.addAll(pictureLabelsOf(context, scanned, titles));
    } on Object {
      // Named as far as read.
    }
    return (names, fromPictures);
  }

  /// Reads again when [changes] of a library the stories' things come from says so (a picture
  /// renamed or deleted, a stage set changed), from the first time it was asked.
  void _follow(ResourceKind library, Stream<void> changes) {
    _followed[library] ??= changes.listen((_) => _reload());
  }

  /// A tap on a story's card: its page ([StoryPage], plan item-pages-and-links); a draft's
  /// page is its review ([StoriesTab.onOpenDraft]).
  Future<void> _open(StorySummary story) => _once(() => openStory(
      context, story.id,
      doors: StoryDoors(
          onOpenDraft: widget.onOpenDraft,
          onMakeNewFrom: widget.onMakeNewFrom,
          onTranslate: widget.onTranslate)));

  /// The round "Play" button and a version's "Play": the show, or a draft's review.
  Future<void> _play(StorySummary story) {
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

  /// Deletes every picked story: one question to the parent, which says how many other stories
  /// were made from them (they are rebased).
  Future<void> _deletePicked() async {
    final l10n = AppLocalizations.of(context);
    final picked = {...?_picked};
    final basedOn = (_stories ?? const <StorySummary>[])
        .where((s) => picked.contains(s.basedOn) && !picked.contains(s.id))
        .length;
    if (await confirmByParent(context,
        action: l10n.deleteStoriesQuestion(picked.length),
        detail: basedOn == 0 ? null : l10n.deleteStoriesBasedOn(basedOn))) {
      for (final id in picked) {
        await _library.delete(id);
      }
      if (mounted) setState(() => _picked = null);
    }
  }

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
        await _play(story);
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
    final picked = await showPaperSheet<(StorySummary, _VersionAction)>(context,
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
    Widget makeButton() => KritzelButton(
          key: const ValueKey('storiesMakeStory'),
          label: l10n.createStory,
          icon: KIcons.storyCreate,
          onPressed: () => make!(context),
        );
    if (stories.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const DrawnIcon(KIcons.stories, size: 96),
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
    final query = ref.watch(storiesFindProvider);
    // "Nothing found" is not said before what the search and the filters read is there (the tab
    // can open with a filter set); the bar stays in place, so typing goes on.
    final stillReading = query.isNarrowing && !_complete && !_failed;
    void setQuery(ResourceQuery q) =>
        ref.read(storiesFindProvider.notifier).set(q);
    final chains = storyChains(stories);
    final versions = {
      for (final chain in chains)
        for (final v in chain.versions) v.story.id: v,
    };
    final chainOf = {
      for (final chain in chains)
        if (chain.versions.length > 1) chain.shown.story.id: chain,
    };
    final newest = {for (final chain in chains) chain.shown.story.id};
    final facts = [
      for (final story in stories)
        StoryListing(story,
            story: _whole[story.id],
            pictures: _fromPictures[story.id] ?? const {},
            newest: newest.contains(story.id)),
    ];
    // Nothing searched or filtered: one card per chain (its newest version); else each story.
    final byChain = !query.isNarrowing;
    final items = byChain
        ? [
            for (final f in facts)
              if (f.newest) f
          ]
        : facts;
    final labels = storyFindLabels(l10n,
        stageSets: _names.stageSets,
        figures: _names.figures,
        pictures: _names.pictures,
        tags: _tags);
    // Stories deleted meanwhile drop out of the picking.
    _picked?.removeWhere((id) => !stories.any((s) => s.id == id));
    final picked = _picked;
    final grouping = storyFields.groupingOf(query)?.id;
    final groups = _inHeadingOrder(
        applyQuery(items, storyFields, query), grouping, _names);
    final shown = [for (final g in groups) ...g.items];
    // Higher than wide: under the picture stand the name, the date and the actions' row.
    final grid = libraryGridOf(context, childAspectRatio: 0.78);
    Widget plainCard(StoryListing facts) {
      final story = facts.summary;
      final chain = byChain ? chainOf[story.id] : null;
      return _StoryCard(
        story: story,
        version: chain == null ? null : versions[story.id]!.number,
        languages: chain == null || chain.languages.length < 2
            ? null
            : chain.languages,
        onVersions: chain == null ? null : () => _versions(chain),
        picked: picked?.contains(story.id),
        onPick: picked == null
            ? null
            : () => setState(() => picked.contains(story.id)
                ? picked.remove(story.id)
                : picked.add(story.id)),
        // A long press starts picking, with this story.
        onLongPress:
            picked != null ? null : () => setState(() => _picked = [story.id]),
        onOpen: () => _open(story),
        onPlay: () => _act(story, _VersionAction.open),
        onDelete: () => _act(story, _VersionAction.delete),
        onEdit: story.problem == null
            ? () => _act(story, _VersionAction.edit)
            : null,
        onMakeNewFrom: widget.onMakeNewFrom != null && story.problem == null
            ? () => _act(story, _VersionAction.makeNewFrom)
            : null,
        onTranslate: widget.onTranslate != null && story.problem == null
            ? () => _act(story, _VersionAction.translate)
            : null,
        onReport: story.problem == null ? () => _report(story) : null,
      );
    }

    // Made in this app run and not opened yet: the "New" mark (Decision 8).
    Widget card(StoryListing facts) => NewMark(
        item: ResourceRef(ResourceKind.story, facts.summary.id.value),
        createdAt: facts.summary.createdAt,
        child: plainCard(facts));

    String headerOf(String? key) => switch (grouping) {
          StoryFind.byStageSet => key == null
              ? l10n.findNoStageSet
              : _names.stageSets[key] ?? l10n.stageSetUnnamed,
          StoryFind.byPicture => key == null
              ? l10n.findNoPicture
              : _names.pictures[key] ?? l10n.libraryOtherDrawing,
          _ => key == null ? l10n.libraryNoTag : tagSpelling(_tags, key),
        };
    final scroll = CustomScrollView(
      key: const ValueKey('libraryStories'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          sliver: SliverToBoxAdapter(
            child: LibraryFindBar<StoryListing>(
              items: facts,
              fields: storyFields,
              query: query,
              onQuery: setQuery,
              labels: labels,
              door: make == null || picked != null
                  ? null
                  : ActionSpec(
                      key: const ValueKey('storiesMakeStory'),
                      label: l10n.createStory,
                      icon: KIcons.storyCreate,
                      onPressed: () => make(context)),
              extras: [
                if (picked == null)
                  pickButton(context,
                      keyName: 'storiesPick',
                      onPressed: () => setState(() => _picked = [])),
              ],
            ),
          ),
        ),
        if (picked != null)
          PinnedHeaderSliver(child: _pickBar(context, picked, shown)),
        if (shown.isEmpty && stillReading)
          const SliverToBoxAdapter(
              child: Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ))
        else if (shown.isEmpty)
          SliverToBoxAdapter(
              child: nothingFoundOf(context, facts, storyFields, query, labels,
                  onQuery: setQuery))
        else if (grouping == null)
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverGrid.builder(
              gridDelegate: grid,
              itemCount: shown.length,
              itemBuilder: (context, index) => card(shown[index]),
            ),
          )
        else
          for (final (:key, :items) in groups)
            ...librarySection(
                'storySection-${key ?? 'none'}',
                libraryLabelHeader(
                    context,
                    switch (grouping) {
                      StoryFind.byStageSet => KIcons.stageSets,
                      StoryFind.byPicture => KIcons.pictures,
                      _ => key == null ? KIcons.noTag : KIcons.tag,
                    },
                    headerOf(key)),
                [for (final f in items) card(f)],
                grid),
      ],
    );
    // Back leaves the picking, not the library.
    return PickBack(
        picking: picked != null,
        onLeave: () => setState(() => _picked = null),
        child: scroll);
  }

  /// [groups] of stories by stage set or by picture in the order of their headings (the keys
  /// are ids; code review): the named ones by name, then the others (stage sets without a
  /// title; pictures that are gone, as one group), then the stories without any.
  static List<ResourceGroup<StoryListing>> _inHeadingOrder(
          List<ResourceGroup<StoryListing>> groups,
          String? grouping,
          _Names names) =>
      switch (grouping) {
        StoryFind.byStageSet => groupsByLabel(groups, names.stageSets),
        StoryFind.byPicture =>
          groupsByLabel(groups, names.pictures, unknownAs: _goneKey),
        _ => groups,
      };

  /// The group of the stories whose picture is gone.
  static const _goneKey = 'gone';

  /// The pick bar: how many, all, none, delete and "Done".
  Widget _pickBar(
      BuildContext context, List<StoryId> picked, List<StoryListing> shown) {
    final l10n = AppLocalizations.of(context);
    final none = picked.isEmpty;
    return Material(
      key: const ValueKey('storiesPickBar'),
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: PickBar(
          count: picked.length,
          onAll: () => setState(() => picked.addAll([
                for (final f in shown)
                  if (!picked.contains(f.summary.id)) f.summary.id,
              ])),
          onNone: none ? null : () => setState(picked.clear),
          onDone: () => setState(() => _picked = null),
          actions: [
            ActionSpec(
                key: const ValueKey('storiesPickDelete'),
                label: l10n.pickDelete(picked.length),
                icon: KIcons.delete,
                onPressed: none ? null : _deletePicked),
          ],
        ),
      ),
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
      required this.onPlay,
      required this.onDelete,
      this.onEdit,
      this.onMakeNewFrom,
      this.onTranslate,
      this.onReport,
      this.version,
      this.languages,
      this.onVersions,
      this.picked,
      this.onPick,
      this.onLongPress});

  final StorySummary story;

  /// In pick mode: whether it is picked ([onPick] toggles it); null outside pick mode.
  final bool? picked;
  final VoidCallback? onPick;
  final VoidCallback? onLongPress;

  /// "Report this" (plan language-check).
  final VoidCallback? onReport;

  /// A tap on the card: the story's page.
  final VoidCallback onOpen;

  /// The round "Play" button.
  final VoidCallback onPlay;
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
      StoryRowProblem.outdated => l10n.storyOutdated,
      StoryRowProblem.damaged => l10n.storyDamaged,
      null => null,
    };
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(story.createdAt.toLocal());
    final title = story.title.isEmpty ? l10n.storyUnnamed : story.title;
    return KeyedSubtree(
      key: ValueKey('story-$id'),
      child: PaperCard(
        key: ValueKey('playStory-$id'),
        selected: picked,
        onTap: onPick ?? (problem == null ? onOpen : null),
        onLongPress: onLongPress,
        child: Column(
          children: [
            Expanded(
              child: Stack(children: [
                Positioned.fill(
                  child: StoryPicture(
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
                          avatar: const DrawnIcon(KIcons.versions, size: 22),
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
                        label: l10n.storyLanguages(all
                            .map((l) => storyLanguageName(l10n, l))
                            .join(', ')),
                        excludeSemantics: true,
                        child: Chip(
                          key: ValueKey('storyLanguages-$id'),
                          avatar: const DrawnIcon(KIcons.translate, size: 22),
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
                          (mark, KIcons.draft, l10n.markDraft)
                        else if (mark == SystemMark.sample)
                          (mark, KIcons.sample, l10n.markSample),
                    ])
                      Chip(
                        key: ValueKey('storyMark-$id-${mark.name}'),
                        avatar: DrawnIcon(icon, size: 22),
                        label: Text(label),
                        visualDensity: VisualDensity.compact,
                        backgroundColor: theme.colorScheme.tertiaryContainer,
                      ),
                  ]),
                ),
                if (picked ?? false)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: DrawnIcon(KIcons.doneCircle,
                        key: ValueKey('storyPicked-$id'), size: 42),
                  )
                else if (problem == null && onPick == null)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: story.isDraft
                        // A draft opens its review: its mark is the card's.
                        ? Tooltip(
                            message: l10n.storyReviewTitle,
                            child: const SizedBox.square(
                              dimension: 48,
                              child: Center(
                                  child: DrawnIcon(KIcons.edit, size: 40)),
                            ),
                          )
                        // A real round "Play" button (plan one-tap-story): at least 64 dp.
                        // Its own node for the screen reader, beside the card's.
                        // On a disc of the card's paper, so it reads on any picture.
                        : DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: theme.colorScheme.surface
                                  .withValues(alpha: 0.92),
                              boxShadow: const [
                                BoxShadow(
                                    color: Color(0x33000000),
                                    blurRadius: 4,
                                    offset: Offset(0, 1)),
                              ],
                            ),
                            child: IconAction(
                              key: ValueKey('playStoryButton-$id'),
                              icon: KIcons.storyPlay,
                              label: l10n.playStoryNamed(title),
                              size: 44,
                              target: 64,
                              onPressed: onPlay,
                            ),
                          ),
                  ),
              ]),
            ),
            _StoryFoot(
              words: Column(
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
              actions: [
                if (onEdit != null)
                  IconAction(
                    key: ValueKey('editStory-$id'),
                    icon: KIcons.edit,
                    label: l10n.editStory,
                    size: 26,
                    target: 48,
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
                IconAction(
                  key: ValueKey('deleteStory-$id'),
                  icon: KIcons.delete,
                  label: l10n.delete,
                  size: 26,
                  target: 48,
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

/// The foot of a story's tile: its [words] (the title and the date) and its [actions]. Side
/// by side where the tile has room for the words beside the actions; else the words above
/// and the actions under them, so a title is never squeezed away. On a tile narrower than
/// its actions they reach into the card's rim, and shrink only when that isn't enough.
class _StoryFoot extends StatelessWidget {
  const _StoryFoot({required this.words, required this.actions});

  final Widget words;
  final List<Widget> actions;

  /// What the words need beside the actions.
  static const _wordsRoom = 84.0;

  /// How far the actions may reach into the card's rim, per side.
  static const _reach = 10.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      final needed = actions.length * 48.0;
      final buttons = Row(mainAxisSize: MainAxisSize.min, children: actions);
      if (width - needed >= _wordsRoom) {
        return Row(children: [Expanded(child: words), buttons]);
      }
      final room = width + 2 * ((needed - width) / 2).clamp(0.0, _reach);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          words,
          SizedBox(
            height: 48,
            child: OverflowBox(
              minWidth: room,
              maxWidth: room,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: buttons,
              ),
            ),
          ),
        ],
      );
    });
  }
}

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
      icon: const DrawnIcon(KIcons.more, size: 28),
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        if (onMakeNewFrom case final make?)
          PopupMenuItem(
            key: ValueKey('makeNewFromStory-$id'),
            value: make,
            height: 56,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const DrawnIcon(KIcons.storyFromLibrary, size: 28),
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
              leading: const DrawnIcon(KIcons.translate, size: 28),
              title: Text(storyTranslateLabel(l10n, language)),
            ),
          ),
        if (onReport case final report?)
          PopupMenuItem(
            key: ValueKey('reportStory-$id'),
            value: report,
            height: 56,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const DrawnIcon(KIcons.report, size: 28),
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
            Padding(
              key: ValueKey('storyVersion-${story.id.value}'),
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _VersionCard(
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
                                avatar: const DrawnIcon(KIcons.draft, size: 22),
                                label: Text(l10n.markDraft),
                                visualDensity: VisualDensity.compact,
                              )
                            else if (mark == SystemMark.sample)
                              Chip(
                                avatar:
                                    const DrawnIcon(KIcons.sample, size: 22),
                                label: Text(l10n.markSample),
                                visualDensity: VisualDensity.compact,
                              ),
                        ]),
                    if (story.problem == null)
                      Wrap(spacing: 4, runSpacing: 4, children: [
                        IconAction(
                          key: ValueKey('storyVersionOpen-${story.id.value}'),
                          icon: story.isDraft ? KIcons.edit : KIcons.play,
                          label: story.isDraft
                              ? l10n.storyReviewTitle
                              : l10n.playStory,
                          size: 30,
                          target: 56,
                          onPressed: () => pick(story, _VersionAction.open),
                        ),
                        IconAction(
                          key: ValueKey('storyVersionEdit-${story.id.value}'),
                          icon: KIcons.edit,
                          label: l10n.editStory,
                          size: 30,
                          target: 56,
                          onPressed: () => pick(story, _VersionAction.edit),
                        ),
                        if (makeNewFrom)
                          IconAction(
                            key: ValueKey('storyVersionNew-${story.id.value}'),
                            icon: KIcons.storyFromLibrary,
                            label: l10n.makeNewFromStory,
                            size: 30,
                            target: 56,
                            onPressed: () =>
                                pick(story, _VersionAction.makeNewFrom),
                          ),
                        if (translate)
                          IconAction(
                            key: ValueKey(
                                'storyVersionTranslate-${story.id.value}'),
                            icon: KIcons.translate,
                            label: storyTranslateLabel(l10n, story.language),
                            size: 30,
                            target: 56,
                            onPressed: () =>
                                pick(story, _VersionAction.translate),
                          ),
                        IconAction(
                          key: ValueKey('storyVersionDelete-${story.id.value}'),
                          icon: KIcons.delete,
                          label: l10n.delete,
                          size: 30,
                          target: 56,
                          onPressed: () => pick(story, _VersionAction.delete),
                        ),
                      ])
                    else
                      Align(
                        alignment: Alignment.centerRight,
                        child: IconAction(
                          key: ValueKey('storyVersionDelete-${story.id.value}'),
                          icon: KIcons.delete,
                          label: l10n.delete,
                          size: 30,
                          target: 56,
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

/// A version's card in the look: the look's card surface, as high as its contents.
class _VersionCard extends StatelessWidget {
  const _VersionCard({required this.padding, required this.child});

  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => KritzelThemeScope.of(context)
      .shapes
      .surface(SurfaceKind.card, Padding(padding: padding, child: child));
}
