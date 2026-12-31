// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../captions/captions.dart' show StageDress, StageMark;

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
/// (a tablet's keyboard, the web stage), only while a show plays or is held ([enabled]). The
/// space bar only when no control inside has the focus: there it presses that control.
class PauseKeys extends StatefulWidget {
  const PauseKeys(
      {super.key,
      required this.enabled,
      required this.onToggle,
      required this.child});

  final bool enabled;
  final VoidCallback onToggle;
  final Widget child;

  @override
  State<PauseKeys> createState() => _PauseKeysState();
}

class _PauseKeysState extends State<PauseKeys> {
  final _node = FocusNode(debugLabel: 'pauseKeys');

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (!widget.enabled || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.mediaPlayPause ||
        (key == LogicalKeyboardKey.space && node.hasPrimaryFocus)) {
      widget.onToggle();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Focus(
      focusNode: _node, autofocus: true, onKeyEvent: _key, child: widget.child);
}
