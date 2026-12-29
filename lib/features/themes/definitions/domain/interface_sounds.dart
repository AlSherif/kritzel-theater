// SPDX-License-Identifier: AGPL-3.0-or-later

import 'look_definitions.dart';

// The look's sounds (design system section 7, plan motion-and-sound): the port they are played
// through, the kinds of events that sound, and the map from an event to a sound per theme and
// medium. The module plays nothing itself: the app shell wires the port to `audio`.

/// A sound of the look, an open id (`pencil`, `rip`, `pageTurn`, `tabSlide`, `marker`, `dab`,
/// `tap`): a newer sounds file may name one this version has no word for.
extension type const SoundId(String id) {
  static const pencil = SoundId('pencil');
  static const rip = SoundId('rip');
  static const pageTurn = SoundId('pageTurn');
  static const tabSlide = SoundId('tabSlide');
  static const marker = SoundId('marker');
  static const dab = SoundId('dab');
  static const tap = SoundId('tap');
}

/// Plays the look's sounds (ADR-0031): the port of `themes`, wired by the app shell to
/// `audio`'s quiet playback under the one sound focus. [play] never throws and never waits; a
/// sound that can't be played is simply not heard.
abstract interface class InterfaceSounds {
  void play(SoundId id);
}

/// No sounds: the port without the shell's wiring (tests, the developer gallery).
final class SilentSounds implements InterfaceSounds {
  const SilentSounds();

  @override
  void play(SoundId id) {}
}

/// A kind of event that sounds, an open id.
extension type const LookEvent(String id) {
  /// A heading or a label starts being written.
  static const writing = LookEvent('writing');

  /// One screen changes to the next (a strip torn, a page turned).
  static const screenChange = LookEvent('screenChange');

  /// A tab is chosen.
  static const tab = LookEvent('tab');

  /// A filter mark is set or removed (usability round 5).
  static const filterMark = LookEvent('filterMark');

  /// Anything else is tapped.
  static const tap = LookEvent('tap');
}

/// Which sound an event makes: by the medium's id first, then by the theme's, then the
/// event's own.
final class EventSounds {
  const EventSounds(
      {this.byMedium = const {}, this.byTheme = const {}, this.any});

  final Map<String, SoundId> byMedium;
  final Map<String, SoundId> byTheme;
  final SoundId? any;

  SoundId? soundFor({required String theme, required String medium}) =>
      byMedium[medium] ?? byTheme[theme] ?? any;
}

/// The look's sounds as `assets/themes/sounds.json` names them: the sound files by id and what
/// each kind of event plays. An event or a sound this map lacks is silent.
final class SoundMap {
  const SoundMap({
    this.files = const {},
    this.events = const {},
    this.problems = const [],
  });

  /// No sounds at all (the file is missing or broken).
  static const empty = SoundMap();

  /// The folder of the sound files in the app's bundle.
  static const assetDir = 'assets/themes/sounds';

  /// File names in [assetDir] by sound id.
  final Map<SoundId, String> files;
  final Map<LookEvent, EventSounds> events;

  /// What the reader skipped, for tests and labs; nothing is logged.
  final List<DefinitionProblem> problems;

  /// The sound of [event] in the theme [theme] and the medium [medium], or null: no sound.
  SoundId? soundFor(LookEvent event,
      {required String theme, required String medium}) {
    final id = events[event]?.soundFor(theme: theme, medium: medium);
    return id != null && files.containsKey(id) ? id : null;
  }

  /// The asset key of [id]'s file, or null for a sound without one.
  String? assetOf(SoundId id) {
    final file = files[id];
    return file == null ? null : '$assetDir/$file';
  }
}
