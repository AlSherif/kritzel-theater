// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:ui' as ui show Clip;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/pick_back.dart';
import '../../../../core/widgets/used_in.dart';
import '../../playback/playback.dart';
import '../domain/recording.dart';
import '../domain/recording_catalog.dart';
import '../domain/sound_fields.dart';
import 'new_marks.dart';
import 'recording_providers.dart';
import 'sound_page.dart';

/// What a family typed and chose on the Sounds tab, kept for the app run (ADR-0032, Decision
/// 4): never disposed while the app runs, nothing on disk.
class SoundsFindNotifier extends Notifier<ResourceQuery> {
  @override
  ResourceQuery build() => const ResourceQuery();

  void set(ResourceQuery query) => state = query;
}

/// The Sounds tab's query. Scoped again for a trip into the library (`dependencies`).
final soundsFindProvider = NotifierProvider<SoundsFindNotifier, ResourceQuery>(
    SoundsFindNotifier.new,
    dependencies: const []);

String _targetLabel(AppLocalizations l10n, String id) => switch (id) {
      SoundFind.name => l10n.findName,
      SoundFind.description => l10n.findSummary,
      SoundFind.words => l10n.findWordsSpoken,
      SoundFind.tags => l10n.findTags,
      _ => id,
    };

String _groupLabel(AppLocalizations l10n, String id) => switch (id) {
      SoundFind.kind => l10n.findKind,
      SoundFind.tags => l10n.findTags,
      SoundFind.used => l10n.findUsed,
      SoundFind.length => l10n.findLength,
      SoundFind.origin => l10n.findOrigin,
      _ => id,
    };

String _kindLabel(AppLocalizations l10n, String id) =>
    id == RecordingKind.sound.name ? l10n.findKindSound : l10n.findKindLine;

List<ChoiceSpec> _byLabelIf(bool open, List<ChoiceSpec> choices) =>
    open ? (choices..sort((a, b) => compareTags(a.label, b.label))) : choices;

/// The plain values of the look's [FindBar] for the Sounds tab (ADR-0032, Decision 3: `audio`'s
/// adapter from its fields and labels): what [fields] offer over [items] with what [query]
/// chose. [tags] spells a tag by its key.
FindValues soundFindValues(AppLocalizations l10n, List<SoundListing> items,
    ResourceFields<SoundListing> fields, ResourceQuery query,
    {Map<String, String> tags = const {}}) {
  final choices = choicesOf(items, fields, query);
  // An open group's options are ids (a tag's key): read in the order of their labels.
  final open = {
    for (final g in fields.filters)
      if (g.options == null) g.id,
  };
  String choice(String group, String id) => switch (group) {
        SoundFind.kind => _kindLabel(l10n, id),
        SoundFind.tags => tags[id] ?? id,
        SoundFind.used =>
          id == SoundFind.yes ? l10n.findUsedYes : l10n.findUsedNo,
        SoundFind.length => switch (id) {
            SoundFind.short => l10n.findLengthShort,
            SoundFind.long => l10n.findLengthLong,
            _ => l10n.findLengthMedium,
          },
        SoundFind.origin =>
          id == SoundFind.own ? l10n.findOriginOwn : l10n.findOriginOther,
        _ => id,
      };
  return FindValues(
    text: query.text,
    targets: [
      for (final t in choices.targets)
        ChoiceSpec(id: t.id, label: _targetLabel(l10n, t.id), selected: t.on),
    ],
    groups: [
      for (final MapEntry(key: group, value: options) in choices.groups.entries)
        if (options.isNotEmpty)
          FilterGroupSpec(
              id: group,
              label: _groupLabel(l10n, group),
              choices: _byLabelIf(open.contains(group), [
                for (final o in options)
                  ChoiceSpec(
                      id: o.id,
                      label: choice(group, o.id),
                      selected: o.on,
                      count: o.count),
              ])),
    ],
    groupings: [
      for (final g in choices.groupings)
        ChoiceSpec(
            id: g.id,
            label:
                g.id == SoundFind.byStory ? l10n.findHasStory : l10n.findKind,
            selected: g.on),
    ],
    sorts: [
      for (final s in choices.sorts)
        ChoiceSpec(
            id: s.id,
            label: switch (s.id) {
              SoundFind.newest => l10n.findSortDate,
              SoundFind.name => l10n.findName,
              SoundFind.longest => l10n.findLength,
              SoundFind.mostUsed => l10n.findSortUsed,
              _ => s.id,
            },
            selected: s.on),
    ],
    descending: choices.descending,
    descendingFirst: choices.descendingFirst,
    namedInMarks: const {SoundFind.tags},
    quick: (group: SoundFind.used, choice: SoundFind.no),
  );
}

/// The library's Sounds tab (a body without a Scaffold; the app shell hosts it; plan
/// record-in-place, the first slice of "Audio items with metadata"): the family's recordings,
/// each with its name, length, tags and the stories it is used in ("Used in …", asked through
/// [recordingUsageProvider]); play, rename, tag, and delete behind the parent gate, which
/// names the stories that use it (they speak that line with the voice again). Found the way
/// every tab is (plan library-filter-sort, ADR-0032): one bar with the search field, its
/// targets, the filters and the sort, the filters in use as marks, and the groupings "by
/// story" and "by kind". Pick mode (a long press or "Pick"): taps pick, and the one pick bar
/// adds tags to the picked recordings or deletes them all behind one gate. Without recordings
/// it says where they come from.
class SoundsTab extends ConsumerStatefulWidget {
  const SoundsTab({super.key});

  @override
  ConsumerState<SoundsTab> createState() => _SoundsTabState();
}

class _SoundsTabState extends ConsumerState<SoundsTab>
    with AutomaticKeepAliveClientMixin {
  late final RecordingLibrary _library = ref.read(recordingLibraryProvider);
  late final ResourceUsage _usage = ref.read(recordingUsageProvider);
  AudioPlayback? _playback;
  final _subscriptions = <StreamSubscription<void>>[];
  var _generation = 0;
  List<Recording>? _recordings;
  Map<String, List<ResourceUse>> _uses = const {};
  var _failed = false;
  RecordingId? _playing;

  /// Null: not picking; else the picked recordings.
  List<RecordingId>? _picked;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _subscriptions
      ..add(_library.changes.listen((_) => _reload()))
      ..add(_usage.changes.listen((_) => _reload()));
    _reload();
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    final playback = _playback;
    if (playback != null) {
      playback.stop().ignore();
      if (playback is DevicePlayback) playback.dispose().ignore();
    }
    super.dispose();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    try {
      final recordings = await _library.recordings();
      Map<ResourceRef, List<ResourceUse>> uses;
      try {
        uses = await _usage.allUses(ResourceKind.recording);
      } catch (_) {
        uses = const {}; // Unknown users: none shown.
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _recordings = recordings;
        _uses = {for (final e in uses.entries) e.key.id: e.value};
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() => _failed = true);
    }
  }

  List<String> _names(AppLocalizations l10n, List<ResourceUse> uses) =>
      [for (final u in uses) u.title ?? l10n.storyUnnamed];

  Future<void> _play(Recording recording) async {
    final playback = _playback ??= ref.read(recordingPlaybackProvider)();
    if (_playing == recording.id) {
      await playback.stop();
      return;
    }
    final clip = await _library.clipOf(recording.id);
    if (!mounted) return;
    if (clip == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(AppLocalizations.of(context).recordCannotPlay)));
      return;
    }
    await playback.stop();
    setState(() => _playing = recording.id);
    try {
      await playback.play(clip);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context).recordCannotPlay)));
      }
    } finally {
      if (mounted && _playing == recording.id) setState(() => _playing = null);
    }
  }

  Future<void> _rename(Recording recording) async {
    final name = await askSoundName(context, recording.name);
    if (name == null) return;
    await _guard(() => _library.update(recording.withChanges(name: name)));
  }

  Future<void> _editTags(Recording recording) async {
    final tags = await askSoundTags(context, recording.tags);
    if (tags == null) return;
    await _guard(() => _library.update(recording.withChanges(tags: tags)));
  }

  Future<void> _delete(Recording recording) async {
    final l10n = AppLocalizations.of(context);
    List<ResourceUse> uses;
    try {
      uses = await usesOfAll(
          _usage, [ResourceRef(ResourceKind.recording, recording.id.value)]);
    } catch (_) {
      uses = const [];
    }
    if (!mounted) return;
    final used = usedInText(l10n, _names(l10n, uses));
    if (!await confirmByParent(context,
        action: l10n.deleteSoundQuestion,
        detail: used == null ? null : '$used ${l10n.deleteSoundSpeaksAgain}')) {
      return;
    }
    if (_playing == recording.id) await _playback?.stop();
    await _guard(() => _library.delete(recording.id));
  }

  /// Adds tags to every picked recording (no parent gate: organising).
  Future<void> _tagPicked(List<Recording> recordings) async {
    final picked = [
      for (final r in recordings)
        if (_picked?.contains(r.id) ?? false) r,
    ];
    final tags = await showDialog<List<String>>(
      context: context,
      builder: (context) => const _TagsDialog(tags: []),
    );
    if (tags == null || tags.isEmpty) return;
    var noRoom = 0;
    await _guard(() async {
      for (final r in picked) {
        final next = addTags(r.tags, tags);
        if (!next.allFit) noRoom++;
        await _library.update(r.withChanges(tags: next.tags));
      }
    });
    if (!mounted) return;
    if (noRoom > 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          key: const ValueKey('tagsNoRoom'),
          content: Text(AppLocalizations.of(context)
              .findTagsNoRoom(noRoom, TagLimits.maxPerItem))));
    }
    setState(() => _picked = null);
  }

  /// Deletes every picked recording: one question to the parent, which names the stories that
  /// use any of them once; not at all while their users are unknown (review D6).
  Future<void> _deletePicked() async {
    final l10n = AppLocalizations.of(context);
    final picked = [...?_picked];
    final List<ResourceUse> uses;
    try {
      uses = await usesOfAll(
          _usage,
          [
            for (final id in picked)
              ResourceRef(ResourceKind.recording, id.value),
          ],
          failOnUnknown: true);
    } on UsageUnknown {
      // Several at once: not while nobody can say which stories speak with them.
      if (mounted) {
        showNote(context, AppLocalizations.of(context).usageUnknown,
            key: const ValueKey('usageUnknown'));
      }
      return;
    }
    if (!mounted) return;
    final used = usedInText(l10n, _names(l10n, uses));
    if (!await confirmByParent(context,
        action: l10n.deleteSoundsQuestion(picked.length),
        detail: used == null ? null : '$used ${l10n.deleteSoundSpeaksAgain}')) {
      return;
    }
    if (picked.contains(_playing)) await _playback?.stop();
    await _guard(() async {
      for (final id in picked) {
        await _library.delete(id);
      }
    });
    if (mounted) setState(() => _picked = null);
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final recordings = _recordings;
    if (recordings == null) {
      return _failed
          ? const SizedBox.shrink()
          : const Center(child: CircularProgressIndicator());
    }
    if (recordings.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.music_note, size: 96, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(l10n.soundsEmpty,
                key: const ValueKey('soundsEmpty'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge),
          ]),
        ),
      );
    }
    final query = ref.watch(soundsFindProvider);
    void setQuery(ResourceQuery q) =>
        ref.read(soundsFindProvider.notifier).set(q);
    final rows = [
      for (final r in recordings)
        SoundListing(r, uses: _uses[r.id.value] ?? const []),
    ];
    final stories = <String, ResourceUse>{
      for (final row in rows)
        for (final use in row.uses) use.user.id: use,
    };
    final fields = soundFields(
        storyTitles: {for (final u in stories.values) u.user.id: u.title});
    final spelling = {
      for (final t in countTags([for (final r in recordings) r.tags]))
        tagKey(t.tag): t.tag,
    };
    // Recordings deleted meanwhile drop out of the picking.
    _picked?.removeWhere((id) => !recordings.any((r) => r.id == id));
    final picked = _picked;
    final groups = applyQuery(rows, fields, query);
    final shown = [for (final g in groups) ...g.items];
    final grouping = fields.groupingOf(query)?.id;
    // Made in this app run and not opened yet: the "New" mark (Decision 8).
    Widget card(SoundListing row) =>
        NewSoundMark(sound: row.recording, child: _card(context, row, picked));
    final scroll = CustomScrollView(
      key: const ValueKey('librarySounds'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          sliver: SliverToBoxAdapter(
            child: FindBar(
              values:
                  soundFindValues(l10n, rows, fields, query, tags: spelling),
              onText: (text) => setQuery(query.withText(text)),
              onTargets: (targets) => setQuery(query.withTargets(targets,
                  all: [for (final t in fields.targets) t.id])),
              onChosen: (group, chosen) =>
                  setQuery(query.withChosen(group, chosen)),
              onGrouping: (group) => setQuery(query.withGroup(group)),
              onSort: (sort) => setQuery(
                  query.withSort(sort.key, descending: sort.descending)),
              onClear: () => setQuery(ResourceQuery(
                  text: query.text,
                  targets: query.targets,
                  sort: query.sort,
                  descending: query.descending,
                  group: query.group)),
              extras: [
                if (picked == null)
                  KritzelThemeScope.of(context).shapes.smallAction(ActionSpec(
                      key: const ValueKey('soundsPick'),
                      label: l10n.lookPick,
                      icon: KIcons.select,
                      onPressed: () => setState(() => _picked = []))),
              ],
            ),
          ),
        ),
        if (picked != null)
          PinnedHeaderSliver(
              child: _pickBar(context, picked, recordings, shown)),
        if (shown.isEmpty)
          SliverToBoxAdapter(
            child: NothingFound(
              drops: [
                for (final drop in dropsThatHelp(rows, fields, query))
                  switch (drop) {
                    DropText() => l10n.lookSearchWord(query.text.trim()),
                    DropGroup(:final group) =>
                      l10n.lookFilterNamed(_groupLabel(l10n, group)),
                  },
              ],
              onClear: () => setQuery(query.cleared()),
            ),
          )
        else
          for (final (:key, :items) in groups) ...[
            if (grouping != null)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                            switch (grouping) {
                              SoundFind.byKind => _kindLabel(l10n, key ?? ''),
                              _ => key == null
                                  ? l10n.libraryNotInStory
                                  : stories[key]?.title ?? l10n.storyUnnamed,
                            },
                            key: ValueKey('soundSection-${key ?? 'none'}'),
                            style: theme.textTheme.titleMedium),
                      ),
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverList.builder(
                itemCount: items.length,
                itemBuilder: (context, index) => card(items[index]),
              ),
            ),
          ],
      ],
    );
    // Back leaves the picking, not the library.
    return PickBack(
        picking: picked != null,
        onLeave: () => setState(() => _picked = null),
        child: scroll);
  }

  /// The pick bar: how many, all, none, tags, delete and "Done".
  Widget _pickBar(BuildContext context, List<RecordingId> picked,
      List<Recording> recordings, List<SoundListing> shown) {
    final l10n = AppLocalizations.of(context);
    final none = picked.isEmpty;
    return Material(
      key: const ValueKey('soundsPickBar'),
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: PickBar(
          count: picked.length,
          onAll: () => setState(() => picked.addAll([
                for (final row in shown)
                  if (!picked.contains(row.recording.id)) row.recording.id,
              ])),
          onNone: none ? null : () => setState(picked.clear),
          onDone: () => setState(() => _picked = null),
          actions: [
            ActionSpec(
                key: const ValueKey('soundsPickTag'),
                label: l10n.findPickTag,
                icon: KIcons.tag,
                onPressed: none ? null : () => _tagPicked(recordings)),
            ActionSpec(
                key: const ValueKey('soundsPickDelete'),
                label: l10n.pickDelete(picked.length),
                icon: KIcons.delete,
                onPressed: none ? null : _deletePicked),
          ],
        ),
      ),
    );
  }

  Widget _card(
      BuildContext context, SoundListing row, List<RecordingId>? picked) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final r = row.recording;
    final id = r.id.value;
    final used = usedInText(l10n, _names(l10n, row.uses));
    final playing = _playing == r.id;
    final on = picked?.contains(r.id) ?? false;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Card(
          key: ValueKey('sound-$id'),
          clipBehavior: ui.Clip.antiAlias,
          shape: on
              ? RoundedRectangleBorder(
                  side: BorderSide(color: theme.colorScheme.primary, width: 4),
                  borderRadius: BorderRadius.circular(12))
              : null,
          child: InkWell(
            // A tap opens the sound's page (plan item-pages-and-links); in pick mode it picks.
            onTap: picked == null
                ? () => openSound(context, r.id)
                : () =>
                    setState(() => on ? picked.remove(r.id) : picked.add(r.id)),
            // A long press starts picking, with this recording.
            onLongPress:
                picked != null ? null : () => setState(() => _picked = [r.id]),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                SizedBox.square(
                  dimension: 64,
                  child: IconButton.filled(
                    key: ValueKey('soundPlay-$id'),
                    iconSize: 36,
                    tooltip: playing ? l10n.recordStop : l10n.recordListen,
                    onPressed: () => _play(r),
                    icon: Icon(playing ? Icons.stop : Icons.play_arrow),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.name.isEmpty ? l10n.soundUnnamed : r.name,
                          key: ValueKey('soundName-$id'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium),
                      Text(
                          l10n.recordLength(
                              r.playedLength.inMilliseconds / 1000),
                          style: theme.textTheme.bodySmall),
                      if (used != null)
                        Text(used,
                            key: ValueKey('soundUsedIn-$id'),
                            style: theme.textTheme.bodySmall),
                      if (r.tags.isNotEmpty)
                        Wrap(spacing: 6, runSpacing: 4, children: [
                          for (final tag in r.tags)
                            Chip(
                                label: Text(tag),
                                visualDensity: VisualDensity.compact),
                        ]),
                    ],
                  ),
                ),
                if (on)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(Icons.check_circle,
                        key: ValueKey('soundPicked-$id'),
                        color: theme.colorScheme.primary,
                        size: 32),
                  ),
                if (picked == null) ...[
                  IconButton(
                    key: ValueKey('soundRename-$id'),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    tooltip: l10n.soundRename,
                    onPressed: () => _rename(r),
                    icon: const Icon(Icons.edit),
                  ),
                  IconButton(
                    key: ValueKey('soundTags-$id'),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    tooltip: l10n.soundTags,
                    onPressed: () => _editTags(r),
                    icon: const Icon(Icons.sell_outlined),
                  ),
                  IconButton(
                    key: ValueKey('soundDelete-$id'),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    tooltip: l10n.delete,
                    onPressed: () => _delete(r),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks for a sound's name, starting from [name]; null when the dialog is closed.
Future<String?> askSoundName(BuildContext context, String name) =>
    showDialog<String>(
        context: context, builder: (context) => _RenameDialog(name: name));

/// Asks for a sound's tags, starting from [tags]; null when the dialog is closed.
Future<List<String>?> askSoundTags(BuildContext context, List<String> tags) =>
    showDialog<List<String>>(
        context: context, builder: (context) => _TagsDialog(tags: tags));

/// Edits a recording's tags: the current ones as removable chips and a field to add one.
class _TagsDialog extends StatefulWidget {
  const _TagsDialog({required this.tags});

  final List<String> tags;

  @override
  State<_TagsDialog> createState() => _TagsDialogState();
}

class _TagsDialogState extends State<_TagsDialog> {
  late List<String> _tags = [...widget.tags];
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _add() {
    final text = _field.text;
    if (text.trim().isEmpty) return;
    setState(() {
      _tags = normalizeTags([..._tags, text]);
      _field.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const ValueKey('soundTagsDialog'),
      title: Text(l10n.soundTags),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final tag in _tags)
            InputChip(
              key: ValueKey('soundTag-$tag'),
              label: Text(tag),
              onDeleted: () => setState(() => _tags.remove(tag)),
            ),
        ]),
        TextField(
          key: const ValueKey('soundTagField'),
          controller: _field,
          maxLength: TagLimits.maxLength,
          decoration: InputDecoration(labelText: l10n.soundTagAdd),
          onSubmitted: (_) => _add(),
        ),
      ]),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('soundTagsSave'),
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () {
            _add();
            Navigator.of(context).pop(_tags);
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// The name of a recording to change; closes with the name typed (the dialog owns its text
/// controller, so the closing animation never uses a disposed one).
class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.name});

  final String name;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _controller = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const ValueKey('soundRenameDialog'),
      title: Text(l10n.soundRename),
      content: TextField(
        key: const ValueKey('soundRenameField'),
        controller: _controller,
        autofocus: true,
        maxLength: RecordingLimits.maxNameLength,
        onSubmitted: (text) => Navigator.of(context).pop(text),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('soundRenameSave'),
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
