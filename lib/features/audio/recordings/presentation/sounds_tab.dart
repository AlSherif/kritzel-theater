// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/used_in.dart';
import '../../playback/playback.dart';
import '../domain/recording.dart';
import '../domain/recording_catalog.dart';
import 'recording_providers.dart';

/// The library's Sounds tab (a body without a Scaffold; the app shell hosts it; plan
/// record-in-place, the first slice of "Audio items with metadata"): the family's recordings,
/// newest first, each with its name, length, tags and the stories it is used in ("Used in …",
/// asked through [recordingUsageProvider]); play, rename, tag, and delete behind the parent gate,
/// which names the stories that use it (they speak that line with the voice again). Without
/// recordings it says where they come from.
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
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _RenameDialog(name: recording.name),
    );
    if (name == null) return;
    await _guard(() => _library.update(recording.withChanges(name: name)));
  }

  Future<void> _editTags(Recording recording) async {
    final tags = await showDialog<List<String>>(
      context: context,
      builder: (context) => _TagsDialog(tags: recording.tags),
    );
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
    return ListView.builder(
      key: const ValueKey('librarySounds'),
      padding: const EdgeInsets.all(12),
      itemCount: recordings.length,
      itemBuilder: (context, index) {
        final r = recordings[index];
        final id = r.id.value;
        final used = usedInText(l10n, _names(l10n, _uses[id] ?? const []));
        final playing = _playing == r.id;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Card(
              key: ValueKey('sound-$id'),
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
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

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
