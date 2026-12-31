// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'stage_dress.dart';

/// The veil over a held show (plan player-pause): it dims the stage under the captions, so
/// the picture and the line on screen stay readable. It shows and hides with a short fade,
/// at once with reduce motion; it never takes a touch.
class PausedVeil extends StatelessWidget {
  const PausedVeil({super.key, required this.shown});

  final bool shown;

  /// How dark the veil is.
  static const shade = Color(0x59000000);

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          child: const ColoredBox(color: shade),
        ),
      );
}

/// What a held show offers over the stage: the big "Go on" in its middle, drawn by the
/// stage's dress, and a touch anywhere on the stage that goes on too.
class PausedGoOn extends StatelessWidget {
  const PausedGoOn(
      {super.key,
      required this.dress,
      required this.label,
      required this.onGoOn});

  final StageDress dress;
  final String label;
  final VoidCallback onGoOn;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const ValueKey('pausedVeil'),
        behavior: HitTestBehavior.opaque,
        onTap: onGoOn,
        // The veil's tap is the button's twin: a screen reader finds the button.
        excludeFromSemantics: true,
        child: Center(
          child: KeyedSubtree(
            key: const ValueKey('goOn'),
            child: dress.endAction(context,
                label: label,
                icon: Icons.play_arrow,
                mark: StageMark.play,
                primary: true,
                onPressed: onGoOn),
          ),
        ),
      );
}

/// The keys that hold the show and let it go on: the space bar and the media play/pause key
/// (a tablet's keyboard, the web stage).
class PauseKeys extends StatelessWidget {
  const PauseKeys({super.key, required this.onToggle, required this.child});

  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.space): onToggle,
          const SingleActivator(LogicalKeyboardKey.mediaPlayPause): onToggle,
        },
        child: Focus(autofocus: true, child: child),
      );
}
