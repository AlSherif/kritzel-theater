// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/usage_unknown.dart';
import '../../../../core/widgets/full_sheet.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/pick_back.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_fields.dart';
import '../domain/stage_set_library.dart';
import 'show_stage.dart';
import 'stage_set_ai.dart';
import 'stage_set_canvas.dart';
import 'stage_set_editor_screen.dart';
import 'stage_set_users.dart';
import 'stage_sets_providers.dart';

/// Plays a show with a stage set (wired by the app: the try-on-stage screen).
typedef TryStageSet = void Function(BuildContext context, StageSetId stageSet);

/// "Make a story" on a stage set (wired by the app: the writer's maker, pre-filled; plan
/// prompt-screen, Decision 1).
typedef MakeStoryOnStageSet = void Function(
    BuildContext context, StageSetId stageSet);

/// The Stage sets tab's query, kept for the app run (ADR-0032).
final stageSetsFindProvider = findProvider();

/// Narrows the Stage sets tab to the stage sets made from [drawing], as the filter "From
/// picture" (the app switches the tab; plan library-filter-sort, Decision 6): whatever was
/// searched or filtered there before is dropped.
void showStageSetsOf(WidgetRef ref, DrawingId drawing) {
  final find = ref.read(stageSetsFindProvider.notifier);
  find.set(ref
      .read(stageSetsFindProvider)
      .cleared()
      .withGroup(null)
      .withChosen(StageSetFind.picture, {drawing.value}));
}

/// The labels of the stage sets' fields ([stageSetFields]). [pictures] and [tags] name the
/// open choices: a picture by its label, a tag by its spelling.
FindLabels stageSetFindLabels(AppLocalizations l10n,
    {Map<String, String> pictures = const {}, List<TagCount> tags = const []}) {
  String yesNo(String id, String yes, String no) =>
      id == StageSetFind.yes ? yes : no;
  return FindLabels(
    target: (id) => switch (id) {
      StageSetFind.title => l10n.findTitle,
      StageSetFind.setting => l10n.findSetting,
      StageSetFind.figures => l10n.findFigureNames,
      StageSetFind.tags => l10n.findTags,
      _ => id,
    },
    group: (id) => switch (id) {
      StageSetFind.tags => l10n.findTags,
      StageSetFind.scenes => l10n.findScenes,
      StageSetFind.base => l10n.findBase,
      StageSetFind.actors => l10n.findActors,
      StageSetFind.used => l10n.findUsed,
      StageSetFind.picture => l10n.findPicture,
      _ => id,
    },
    choice: (group, id) => switch (group) {
      StageSetFind.tags => tagSpelling(tags, id),
      StageSetFind.scenes => id == StageSetFind.several
          ? l10n.findScenesSeveral
          : l10n.findScenesOne,
      StageSetFind.base =>
        id == StageSetFind.paper ? l10n.findBasePaper : l10n.findBasePicture,
      StageSetFind.actors => yesNo(id, l10n.findActorsYes, l10n.findActorsNo),
      StageSetFind.used => yesNo(id, l10n.findUsedYes, l10n.findUsedNo),
      StageSetFind.picture => pictures[id] ?? l10n.libraryOtherDrawing,
      _ => id,
    },
    sort: (id) => switch (id) {
      StageSetFind.changed => l10n.findSortChanged,
      StageSetFind.newest => l10n.findSortDate,
      StageSetFind.title => l10n.findTitle,
      StageSetFind.mostScenes => l10n.findSortScenes,
      _ => id,
    },
    grouping: (id) => switch (id) {
      StageSetFind.byPicture => l10n.findGroupPicture,
      StageSetFind.byTag => l10n.findGroupTag,
      StageSetFind.byStory => l10n.findHasStory,
      _ => id,
    },
    namedInMarks: {StageSetFind.picture, StageSetFind.tags},
    quick: (group: StageSetFind.used, choice: StageSetFind.no),
  );
}

/// [sets] with what finding them reads ([StageSetListing]): the picture of the first scene's
/// plate and the placed figures' names from [figures], the stories from [uses] (by stage set
/// id).
List<StageSetListing> stageSetListingsOf(List<StageSet> sets,
        Map<FigureId, Figure> figures, Map<String, List<ResourceUse>> uses) =>
    [
      for (final set in sets)
        StageSetListing(set,
            picture: switch (set.screens.first.base) {
              PlateScreenBase(:final plate) =>
                figures[FigureId(plate.id)]?.drawing.value,
              PaperScreenBase() => null,
            },
            figureNames: [
              for (final screen in set.screens)
                for (final placed in screen.figures)
                  if (placed.name ?? figures[FigureId(placed.figure.id)]?.name
                      case final name?)
                    name,
            ],
            stories: [
              for (final u in uses[set.id.value] ?? const <ResourceUse>[])
                if (u.user.kind == ResourceKind.story) u,
            ]),
    ];

typedef _Contents = ({
  List<StageSetListing> stageSets,
  List<Drawing> drawings,
  Map<DrawingId, String> titles,
  Map<FigureId, Figure> figures,
  List<TagCount> tags,
  Map<StageSetId, DateTime> analysed,
});

SliverGridDelegate _grid(BuildContext context) =>
    libraryGridOf(context, extent: 280, childAspectRatio: 1.3);

/// The library's stage sets (a tab body without a Scaffold; the app shell hosts it, ADR-0015),
/// found the way every tab is (plan library-filter-sort, ADR-0032): one bar with the search
/// field, its targets, the filters, the sort and the door "New stage set", the filters in use
/// as marks, and the groupings "by picture" (the drawing of the first scene's plate), "by tag"
/// and "by story". A stage set with several screens shows an "N screens" badge, one the AI
/// described a small mark. A stage set's sheet edits its tags and offers try on stage, "Play
/// through" (several screens), "Make a story" (plan prompt-screen), edit, "Let the AI describe
/// this stage set" (plan stage-set-drafts), duplicate and edit, rename and delete (behind the
/// parent gate). With [addToStory] (the library opened from the story maker, plan
/// story-types-b-c) "Make a story" reads "Add to my story" and adds the stage set to that story.
///
/// Pick mode (a long press or "Pick"): taps pick, and the one pick bar adds tags to the picked
/// stage sets or deletes them all behind one gate.
class StageSetsTab extends ConsumerStatefulWidget {
  const StageSetsTab(
      {super.key, this.onTry, this.onMakeStory, this.addToStory = false});

  /// Null: no "try on stage" action.
  final TryStageSet? onTry;

  /// Null: no "Make a story" action.
  final MakeStoryOnStageSet? onMakeStory;

  /// Whether [onMakeStory] adds to the story being made ("Add to my story").
  final bool addToStory;

  @override
  ConsumerState<StageSetsTab> createState() => _StageSetsTabState();
}

class _StageSetsTabState extends ConsumerState<StageSetsTab>
    with AutomaticKeepAliveClientMixin {
  late final StageSetLibrary _stageSets = ref.read(stageSetLibraryProvider);
  late final FigureCatalog _library = ref.read(figureCatalogProvider);
  late final ResourceUsage _usage = ref.read(stageSetUsageProvider);

  /// Null: not picking; else the picked stage sets.
  List<StageSetId>? _picked;
  final _subscriptions = <StreamSubscription<void>>[];
  var _generation = 0;
  _Contents? _contents;
  var _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // Reloads after a change of stage sets and of figures (tiles show their sprites).
    _subscriptions
      ..add(_stageSets.changes.listen((_) => _reload()))
      ..add(_library.changes.listen((_) => _reload()))
      ..add(_usage.changes.listen((_) => _reload()));
    _reload();
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    try {
      final figures = {
        for (final f in await _library.figures(withPlates: true)) f.id: f
      };
      final drawings = await _library.drawings();
      Map<String, List<ResourceUse>> uses;
      try {
        uses = {
          for (final MapEntry(:key, :value)
              in (await _usage.allUses(ResourceKind.stageSet)).entries)
            key.id: value,
        };
      } catch (_) {
        uses = const {}; // Unknown users: none shown.
      }
      final titles = <DrawingId, String>{};
      for (final drawing in drawings) {
        try {
          final title = (await _library.drawingMetadata(drawing.id))
              ?.description
              ?.title
              ?.trim();
          if (title != null && title.isNotEmpty) titles[drawing.id] = title;
        } on Object {
          // Named by its date.
        }
      }
      final contents = (
        stageSets:
            stageSetListingsOf(await _stageSets.stageSets(), figures, uses),
        drawings: drawings,
        titles: titles,
        figures: figures,
        tags: await _stageSets.allTags(),
        analysed: await _stageSets.analysedStageSets(),
      );
      if (!mounted || generation != _generation) return;
      setState(() => _contents = contents);
    } catch (_) {
      // A failed reload keeps the contents shown before.
      if (!mounted || generation != _generation) return;
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final query = ref.watch(stageSetsFindProvider);
    final contents = _contents;
    if (contents == null) {
      return _failed
          ? const SizedBox.shrink()
          : const Center(child: CircularProgressIndicator());
    }
    return _body(context, query, contents);
  }

  Widget _body(BuildContext context, ResourceQuery query, _Contents contents) {
    final l10n = AppLocalizations.of(context);
    void setQuery(ResourceQuery q) =>
        ref.read(stageSetsFindProvider.notifier).set(q);
    final byId = {for (final d in contents.drawings) d.id.value: d};
    final scanned = scannedDrawings(contents.drawings);
    final stories = <String, ResourceUse>{
      for (final s in contents.stageSets)
        for (final u in s.stories) u.user.id: u,
    };
    final fields = stageSetFields(
        pictures: [for (final d in scanned) d.id.value],
        storyTitles: {for (final u in stories.values) u.user.id: u.title});
    final labels = stageSetFindLabels(l10n,
        pictures: pictureLabelsOf(context, scanned, contents.titles),
        tags: contents.tags);
    // Stage sets deleted meanwhile drop out of the picking.
    _picked
        ?.removeWhere((id) => !contents.stageSets.any((s) => s.set.id == id));
    final picked = _picked;
    Widget tile(StageSetListing facts) {
      final set = facts.set;
      return _StageSetTile(
        key: ValueKey('stageSet-${set.id.value}'),
        stageSet: set,
        figures: contents.figures,
        analysed: contents.analysed.containsKey(set.id),
        label: set.title ?? l10n.stageSetUnnamed,
        picked: picked?.contains(set.id),
        onTap: picked == null
            ? () => _actions(context, set, contents)
            : () => setState(() => picked.contains(set.id)
                ? picked.remove(set.id)
                : picked.add(set.id)),
        // A long press starts picking, with this stage set.
        onLongPress:
            picked != null ? null : () => setState(() => _picked = [set.id]),
      );
    }

    final groups = applyQuery(contents.stageSets, fields, query);
    final shown = [for (final g in groups) ...g.items];
    final grouping = fields.groupingOf(query)?.id;
    final List<Widget> body;
    if (contents.stageSets.isEmpty) {
      body = [
        SliverFillRemaining(
            hasScrollBody: false,
            child: libraryEmpty(context, l10n.stageSetNone,
                const ValueKey('libraryNoStageSets')))
      ];
    } else if (shown.isEmpty) {
      body = [
        SliverToBoxAdapter(
            child: nothingFoundOf(
                context, contents.stageSets, fields, query, labels,
                onQuery: setQuery))
      ];
    } else if (grouping == null) {
      body = [
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverGrid.builder(
            gridDelegate: _grid(context),
            itemCount: shown.length,
            itemBuilder: (context, index) => tile(shown[index]),
          ),
        ),
      ];
    } else {
      body = [
        for (final (:key, :items) in groups)
          ...switch (grouping) {
            StageSetFind.byPicture => librarySection(
                'stageSetSection-${key ?? 'paper'}',
                switch (byId[key]) {
                  final drawing? => libraryDrawingHeader(context, drawing),
                  null => libraryLabelHeader(
                      context, Icons.crop_landscape, l10n.libraryEmptyPaper),
                },
                [for (final s in items) tile(s)],
                _grid(context)),
            StageSetFind.byTag => librarySection(
                key == null
                    ? 'stageSetSection-noTag'
                    : 'stageSetSection-tag-${tagSpelling(contents.tags, key)}',
                libraryLabelHeader(
                    context,
                    key == null ? Icons.label_off : Icons.sell,
                    key == null
                        ? l10n.libraryNoTag
                        : tagSpelling(contents.tags, key)),
                [for (final s in items) tile(s)],
                _grid(context)),
            _ => librarySection(
                key == null
                    ? 'stageSetSection-noStory'
                    : 'stageSetSection-story-$key',
                libraryLabelHeader(
                    context,
                    key == null ? Icons.do_not_disturb_on : Icons.auto_stories,
                    key == null
                        ? l10n.libraryNotInStory
                        : stories[key]?.title ?? l10n.storyUnnamed),
                [for (final s in items) tile(s)],
                _grid(context)),
          },
      ];
    }
    final scroll = CustomScrollView(
      key: const ValueKey('libraryStageSets'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          sliver: SliverToBoxAdapter(
            child: LibraryFindBar<StageSetListing>(
              items: contents.stageSets,
              fields: fields,
              query: query,
              onQuery: setQuery,
              labels: labels,
              door: picked != null
                  ? null
                  : ActionSpec(
                      key: const ValueKey('newStageSet'),
                      label: l10n.stageSetNew,
                      icon: KIcons.add,
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => const StageSetEditorScreen()))),
              extras: [
                if (picked == null && contents.stageSets.isNotEmpty)
                  pickButton(context,
                      keyName: 'stageSetsPick',
                      onPressed: () => setState(() => _picked = [])),
              ],
            ),
          ),
        ),
        if (picked != null)
          PinnedHeaderSliver(child: _pickBar(context, picked, contents, shown)),
        ...body,
      ],
    );
    // Back leaves the picking, not the library.
    return PickBack(
        picking: picked != null,
        onLeave: () => setState(() => _picked = null),
        child: scroll);
  }

  /// The pick bar: how many, all, none, tags, delete and "Done".
  Widget _pickBar(BuildContext context, List<StageSetId> picked,
      _Contents contents, List<StageSetListing> shown) {
    final l10n = AppLocalizations.of(context);
    final none = picked.isEmpty;
    return Material(
      key: const ValueKey('stageSetsPickBar'),
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: PickBar(
          count: picked.length,
          onAll: () => setState(() => picked.addAll([
                for (final s in shown)
                  if (!picked.contains(s.set.id)) s.set.id,
              ])),
          onNone: none ? null : () => setState(picked.clear),
          onDone: () => setState(() => _picked = null),
          actions: [
            ActionSpec(
                key: const ValueKey('stageSetsPickTag'),
                label: l10n.findPickTag,
                icon: KIcons.tag,
                onPressed: none ? null : () => _tagPicked(picked, contents)),
            ActionSpec(
                key: const ValueKey('stageSetsPickDelete'),
                label: l10n.pickDelete(picked.length),
                icon: KIcons.delete,
                onPressed: none ? null : () => _deletePicked(picked)),
          ],
        ),
      ),
    );
  }

  /// Adds tags to every picked stage set (no parent gate: organising).
  Future<void> _tagPicked(List<StageSetId> picked, _Contents contents) async {
    final tags = await askTagsToAdd(context,
        count: picked.length, suggestions: contents.tags);
    if (tags == null || tags.isEmpty) return;
    final byId = {for (final s in contents.stageSets) s.set.id: s.set};
    var noRoom = 0;
    for (final id in [...picked]) {
      final next = addTags(byId[id]?.tags ?? const [], tags);
      if (!next.allFit) noRoom++;
      try {
        await _stageSets.setTags(id, next.tags);
      } on ArgumentError {
        // Deleted meanwhile: nothing to tag.
      }
    }
    if (!mounted) return;
    showTagsNoRoom(context, noRoom);
    setState(() => _picked = null);
  }

  /// Deletes every picked stage set: one question to the parent, which names the stories that
  /// play any of them once; not at all while they are unknown (review D6).
  Future<void> _deletePicked(List<StageSetId> picked) async {
    final l10n = AppLocalizations.of(context);
    final ids = [...picked];
    final List<ResourceUse> uses;
    try {
      uses = await storiesUsing(_usage,
          [for (final id in ids) ResourceRef(ResourceKind.stageSet, id.value)],
          failOnUnknown: true);
    } on UsageUnknown {
      if (mounted) showUsageUnknown(context);
      return;
    }
    if (!mounted) return;
    if (await confirmByParent(context,
        action: l10n.deleteStageSetsQuestion(ids.length),
        detail: usedInDetail(l10n, uses))) {
      for (final id in ids) {
        await _stageSets.delete(id);
      }
      if (mounted) setState(() => _picked = null);
    }
  }

  Future<void> _actions(
      BuildContext context, StageSet set, _Contents contents) async {
    final l10n = AppLocalizations.of(context);
    // Read before waiting: the tab may be gone once the sheet closes.
    final usage = _usage;
    final action = await showFullSheet<String>(
      context,
      closeKey: 'stageSetSheetClose',
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TagEditor(
                  key: const ValueKey('stageSetTags'),
                  tags: set.tags,
                  suggestions: contents.tags,
                  onChanged: (tags) async =>
                      (await _stageSets.setTags(set.id, tags)).tags,
                ),
              ),
              if (widget.onTry != null)
                libraryActionTile(
                    context, 'stageSetTry', Icons.theaters, l10n.tryOnStage),
              if (set.screens.length > 1)
                libraryActionTile(context, 'stageSetPlayThrough',
                    Icons.play_circle, l10n.stageSetPlayThrough),
              if (widget.onMakeStory != null)
                libraryActionTile(
                    context,
                    'stageSetMakeStory',
                    widget.addToStory ? Icons.playlist_add : Icons.auto_stories,
                    widget.addToStory ? l10n.tripAddToStory : l10n.makeStory),
              libraryActionTile(
                  context, 'stageSetEdit', Icons.edit, l10n.layoutEdit),
              libraryActionTile(context, 'stageSetDescribe', Icons.auto_awesome,
                  l10n.stageSetDescribe),
              libraryActionTile(context, 'stageSetDuplicate', Icons.copy,
                  l10n.layoutDuplicate),
              libraryActionTile(context, 'stageSetRename',
                  Icons.drive_file_rename_outline, l10n.layoutRename),
              libraryActionTile(
                  context, 'stageSetDelete', Icons.delete_outline, l10n.delete),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'stageSetTry':
        widget.onTry?.call(context, set.id);
      case 'stageSetMakeStory':
        widget.onMakeStory?.call(context, set.id);
      case 'stageSetPlayThrough':
        final messenger = ScaffoldMessenger.of(context);
        try {
          // Re-read: the sheet may have changed it.
          final current = await _stageSets.stageSet(set.id) ?? set;
          if (!context.mounted) return;
          await ref.read(showStageProvider).playStageSet(context, current,
              available: (f) => contents.figures.containsKey(FigureId(f.id)));
        } catch (_) {
          messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
        }
      case 'stageSetDescribe':
        // Re-read: the sheet may have changed it.
        final current = await _stageSets.stageSet(set.id) ?? set;
        if (!context.mounted) return;
        final described = await describeStageSetWithAi(context, ref, current);
        if (described == null || !described.check || !context.mounted) return;
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => StageSetEditorScreen(
                stageSet: described.set, showDescription: true)));
      case 'stageSetEdit' || 'stageSetDuplicate':
        // Re-read: the sheet may have changed its tags.
        final current = await _stageSets.stageSet(set.id) ?? set;
        if (!context.mounted) return;
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => StageSetEditorScreen(
                stageSet: current, copy: action == 'stageSetDuplicate')));
      case 'stageSetRename':
        final title = await askLibraryName(context, set.title ?? '',
            label: l10n.stageSetTitle,
            maxLength: typedStageTextLimit(
                StageSetLimits.maxTypedNameLength, set.title));
        if (title != null) {
          // Re-read: the stage set may have changed while the dialog was open.
          final current = await _stageSets.stageSet(set.id);
          if (current != null) {
            await _stageSets.save(current.withChanges(title: title));
          }
        }
      case 'stageSetDelete':
        // Its stories play paper where it was (ADR-0022, Decision 10).
        final List<ResourceUse> uses;
        try {
          uses = await storiesUsing(
              usage, [ResourceRef(ResourceKind.stageSet, set.id.value)],
              failOnUnknown: true);
        } on UsageUnknown {
          // Not deleted without knowing which stories play it (review D6).
          if (context.mounted) showUsageUnknown(context);
          return;
        }
        if (!context.mounted) return;
        if (await confirmByParent(context,
            action: l10n.deleteStageSetQuestion,
            detail: usedInDetail(l10n, uses))) {
          await _stageSets.delete(set.id);
        }
    }
  }
}

/// A stage set's tile: its first screen's live look (base and every placed figure, so live
/// figures show and a changed figure is never shown stale), with an "N screens" badge.
class _StageSetTile extends StatelessWidget {
  const _StageSetTile({
    super.key,
    required this.stageSet,
    required this.figures,
    this.analysed = false,
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.picked,
  });

  final StageSet stageSet;
  final Map<FigureId, Figure> figures;

  /// The AI described it (a small mark, as on an analysed image).
  final bool analysed;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// In pick mode: whether it is picked; null outside pick mode.
  final bool? picked;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: picked ?? false
          ? RoundedRectangleBorder(
              side: BorderSide(color: colors.primary, width: 4),
              borderRadius: BorderRadius.circular(12))
          : null,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: StageFrame.aspectRatio,
                  child: ScreenCountBadge(
                    screens: stageSet.screens.length,
                    child: StageSetCanvas(
                        screen: stageSet.screens.first, figures: figures),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  const Icon(Icons.landscape),
                  const SizedBox(width: 6),
                  Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
                  if (analysed) _AnalysedMark(stageSet.id),
                  if (picked ?? false)
                    Icon(Icons.check_circle,
                        key: ValueKey('stageSetPicked-${stageSet.id.value}'),
                        color: colors.primary,
                        size: 28),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The small "described by the AI" mark on a stage set's card.
class _AnalysedMark extends StatelessWidget {
  const _AnalysedMark(this.id);

  final StageSetId id;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = AppLocalizations.of(context).stageSetDescribed;
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        child: Container(
          key: ValueKey('stageSetAnalysedMark-${id.value}'),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: colors.secondaryContainer,
            shape: BoxShape.circle,
            border: Border.all(color: colors.onSecondaryContainer),
          ),
          child: Icon(Icons.auto_awesome,
              size: 18, color: colors.onSecondaryContainer),
        ),
      ),
    );
  }
}
