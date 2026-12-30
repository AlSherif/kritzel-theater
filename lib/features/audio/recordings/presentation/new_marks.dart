// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/new_pill.dart';
import '../domain/recording.dart';

/// Since when a sound counts as made in this app run (the first read, which the app shell does
/// at start, or the last [NewSoundsSince.restart]); nothing is stored (plan
/// item-pages-and-links, Decision 8). `audio`'s own: it knows no other module's marks.
final newSoundsSinceProvider =
    NotifierProvider<NewSoundsSince, DateTime>(NewSoundsSince.new);

class NewSoundsSince extends Notifier<DateTime> {
  @override
  DateTime build() => DateTime.now();

  /// Sounds made until now are not new.
  void restart() => state = DateTime.now();
}

/// The sounds opened in this app run: they have lost their "New" mark.
final openedSoundsProvider =
    NotifierProvider<OpenedSounds, Set<RecordingId>>(OpenedSounds.new);

class OpenedSounds extends Notifier<Set<RecordingId>> {
  @override
  Set<RecordingId> build() => const {};

  void opened(RecordingId sound) {
    if (!state.contains(sound)) state = {...state, sound};
  }
}

/// A sound's card ([child]) with the "New" mark while it was made in this app run and not
/// opened yet.
class NewSoundMark extends ConsumerWidget {
  const NewSoundMark({super.key, required this.sound, required this.child});

  final Recording sound;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => NewPill(
      show: !sound.createdAt.isBefore(ref.watch(newSoundsSinceProvider)) &&
          !ref.watch(openedSoundsProvider).contains(sound.id),
      child: child);
}
