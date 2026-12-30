// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/used_in.dart';
import '../../../../core/widgets/close_route.dart';
import '../../playback/playback.dart';
import '../domain/recording.dart';
import '../domain/recording_catalog.dart';
import 'item_links.dart';
import 'new_marks.dart';
import 'recording_providers.dart';
import 'sounds_tab.dart' show askSoundName, askSoundTags;

/// Opens the page of the sound [id] (ADR-0033: the one opener of a sound's page).
Future<void> openSound(BuildContext context, RecordingId id) {
  ProviderScope.containerOf(context, listen: false)
      .read(openedSoundsProvider.notifier)
      .opened(id);
  return Navigator.of(context).push(MaterialPageRoute<void>(
      settings:
          ItemLinks.routeOf(ResourceRef(ResourceKind.recording, id.value)),
      builder: (_) => SoundPage(sound: id)));
}

/// A sound's page (plan item-pages-and-links), built on [ItemPage]. What it is: its name, its
/// length and its tags. What it belongs to: "Used in", the stories a line of which it speaks
/// (read through `ResourceUsage`), each opened through `audio`'s door (ADR-0033). What you can
/// do: "Listen" first, then rename and tags; under "more" delete behind the parent gate.
class SoundPage extends ConsumerStatefulWidget {
  const SoundPage({super.key, required this.sound});

  final RecordingId sound;

  @override
  ConsumerState<SoundPage> createState() => _SoundPageState();
}

class _SoundPageState extends ConsumerState<SoundPage> {
  late final RecordingLibrary _library = ref.read(recordingLibraryProvider);
  late final ResourceUsage _usage = ref.read(recordingUsageProvider);
  final _subscriptions = <StreamSubscription<void>>[];
  AudioPlayback? _playback;
  ({Recording recording, List<ResourceUse> uses})? _loaded;
  var _generation = 0;
  var _gone = false;
  var _playing = false;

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
      final recording = (await _library.recordings())
          .where((r) => r.id == widget.sound)
          .firstOrNull;
      // Unknown users read as none here.
      final uses = recording == null
          ? const <ResourceUse>[]
          : await usesOfAll(_usage,
              [ResourceRef(ResourceKind.recording, recording.id.value)]);
      if (!mounted || generation != _generation) return;
      if (recording == null) {
        // Deleted (here or elsewhere): the page has nothing to show.
        if (!_gone) {
          _gone = true;
          closeOwnRoute(context);
        }
        return;
      }
      setState(() => _loaded = (recording: recording, uses: uses));
    } on Object {
      // Kept as it was; the next change reads again.
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _play(Recording recording) async {
    final l10n = AppLocalizations.of(context);
    final playback = _playback ??= ref.read(recordingPlaybackProvider)();
    if (_playing) {
      await playback.stop();
      return;
    }
    final clip = await _library.clipOf(recording.id);
    if (!mounted) return;
    if (clip == null) return _say(l10n.recordCannotPlay);
    await playback.stop();
    setState(() => _playing = true);
    try {
      await playback.play(clip);
    } catch (_) {
      if (mounted) _say(l10n.recordCannotPlay);
    } finally {
      if (mounted) setState(() => _playing = false);
    }
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) _say(AppLocalizations.of(context).actionFailed);
    }
  }

  Future<void> _delete(Recording recording, List<ResourceUse> uses) async {
    final l10n = AppLocalizations.of(context);
    final used =
        usedInText(l10n, [for (final u in uses) u.title ?? l10n.storyUnnamed]);
    if (!await confirmByParent(context,
        action: l10n.deleteSoundQuestion,
        detail: used == null ? null : '$used ${l10n.deleteSoundSpeaksAgain}')) {
      return;
    }
    if (_playing) await _playback?.stop();
    // The reload finds it gone and closes the page.
    await _guard(() => _library.delete(recording.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final loaded = _loaded;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.soundPageTitle)),
      body: SafeArea(
        child: loaded == null
            ? const Center(child: CircularProgressIndicator())
            : _page(context, loaded.recording, loaded.uses),
      ),
    );
  }

  Widget _page(BuildContext context, Recording r, List<ResourceUse> uses) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final links = ref.watch(soundItemLinksProvider);
    return ItemPage(
      key: const ValueKey('soundPage'),
      picture: Center(
        child: Icon(_playing ? Icons.graphic_eq : Icons.mic,
            size: 96, color: theme.colorScheme.primary),
      ),
      about: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.name.isEmpty ? l10n.soundUnnamed : r.name,
              key: const ValueKey('soundPageName'),
              style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(l10n.recordLength(r.playedLength.inMilliseconds / 1000),
              style: theme.textTheme.bodyMedium),
          if (r.tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final tag in r.tags)
                Chip(label: Text(tag), visualDensity: VisualDensity.compact),
            ]),
          ],
        ],
      ),
      belongsTo: [
        if (uses.isEmpty)
          Text(l10n.soundUsedNowhere,
              key: const ValueKey('soundUsedNowhere'),
              style: theme.textTheme.bodyLarge)
        else
          RelationRow(
            key: const ValueKey('soundUsedInRow'),
            label: l10n.figureUsedIn,
            items: [
              for (final use in uses)
                LinkTile(
                  key:
                      ValueKey('soundUse-${use.user.kind.name}-${use.user.id}'),
                  title: use.title ?? l10n.storyUnnamed,
                  picture: links.preview?.call(use.user),
                  placeholder: const DrawnIcon(KIcons.stories, size: 36),
                  onOpen: switch (links.open) {
                    final open? => () => open(context, use.user),
                    null => null,
                  },
                ),
            ],
          ),
      ],
      primary: ActionSpec(
          key: const ValueKey('soundPagePlay'),
          label: _playing ? l10n.recordStop : l10n.recordListen,
          icon: _playing ? KIcons.stop : KIcons.play,
          onPressed: () => _play(r)),
      actions: [
        ActionSpec(
            key: const ValueKey('soundPageRename'),
            label: l10n.soundRename,
            icon: KIcons.rename,
            rank: ActionRank.secondary,
            onPressed: () async {
              final name = await askSoundName(context, r.name);
              if (name == null) return;
              await _guard(() => _library.update(r.withChanges(name: name)));
            }),
        ActionSpec(
            key: const ValueKey('soundPageTags'),
            label: l10n.soundTags,
            icon: KIcons.tag,
            rank: ActionRank.secondary,
            onPressed: () async {
              final tags = await askSoundTags(context, r.tags);
              if (tags == null) return;
              await _guard(() => _library.update(r.withChanges(tags: tags)));
            }),
      ],
      more: [
        ActionSpec(
            key: const ValueKey('soundPageDelete'),
            label: l10n.delete,
            icon: KIcons.delete,
            onPressed: () => _delete(r, uses)),
      ],
    );
  }
}
