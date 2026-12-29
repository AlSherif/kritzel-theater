// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../definitions/definitions.dart';

/// Decides which of the look's sounds is heard (plan motion-and-sound, T3; design system
/// section 7): it finds an event's sound for the theme and the medium, plays nothing when the
/// family switched "Sounds" off, and never more than one sound within [gap]. A plain tap
/// waits [tapDelay] and gives way to whatever its tap set off (a page turned, a tab), so a
/// button that opens a screen is heard as the screen's change. Kept by `KritzelThemeScope`.
final class LookSounds {
  /// The shortest time between two sounds.
  static const gap = Duration(milliseconds: 80);

  /// How long a plain tap waits for a sound that says more.
  static const tapDelay = Duration(milliseconds: 40);

  InterfaceSounds port = const SilentSounds();
  SoundMap map = SoundMap.empty;
  bool enabled = true;
  String theme = '', medium = '';

  Timer? _quiet, _tap;

  /// The sounds of the nearest `KritzelThemeScope` (no dependency: for callbacks).
  static LookSounds? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LookSoundsScope>()?.sounds;

  /// [event] happened.
  void play(LookEvent event) {
    // nobody listens (no wiring: tests, the gallery): no timers either
    if (!enabled || port is SilentSounds) return;
    final id = map.soundFor(event, theme: theme, medium: medium);
    if (id == null) return;
    if (event == LookEvent.tap) {
      _tap ??= Timer(tapDelay, () {
        _tap = null;
        _send(id);
      });
      return;
    }
    _tap?.cancel();
    _tap = null;
    _send(id);
  }

  void _send(SoundId id) {
    if (_quiet != null || !enabled) return;
    _quiet = Timer(gap, () => _quiet = null);
    try {
      port.play(id);
    } on Object {
      // the port never throws; a broken one is silent
    }
  }

  void dispose() {
    _quiet?.cancel();
    _tap?.cancel();
    _quiet = _tap = null;
  }
}

/// Carries the [LookSounds] to the components.
class LookSoundsScope extends InheritedWidget {
  const LookSoundsScope(
      {super.key, required this.sounds, required super.child});

  final LookSounds sounds;

  @override
  bool updateShouldNotify(LookSoundsScope old) =>
      !identical(old.sounds, sounds);
}

/// Plays the look's sound of [event], if the look has sounds here.
void playLookSound(BuildContext context, LookEvent event) =>
    LookSounds.maybeOf(context)?.play(event);
