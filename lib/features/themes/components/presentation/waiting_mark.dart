// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../media/media.dart';
import '../domain/icon_id.dart';
import 'kritzel_look.dart';
import 'kritzel_theme_scope.dart';
import 'surfaces.dart' show lookIsStill;
import 'written_text.dart';

/// The look's mark for a wait (design system section 6: "written, not rendered"): the drawn
/// [icon], drawn again slowly every [every] for as long as it is shown, in the place of a
/// spinner. With reduced motion (the device's setting, the family's "less motion" or a slow
/// device) it is simply there and still. Silent for the screen reader unless it is given a
/// [semanticLabel]; the wait's own text says what is waited for.
class WaitingMark extends StatelessWidget {
  const WaitingMark({
    super.key,
    this.icon = KIcons.edit,
    this.size = 40,
    this.semanticLabel,
    this.every = Redrawing.pace,
  });

  final IconId icon;

  /// In points at component scale 1.
  final double size;
  final String? semanticLabel;

  /// The time from one drawing's start to the next one's.
  final Duration every;

  @override
  Widget build(BuildContext context) => Redrawing(
        every: every,
        child: DrawnIcon(icon,
            key: const ValueKey('waitingMark'),
            size: size * componentScaleOf(context),
            semanticLabel: semanticLabel),
      );
}

/// Draws its [child] again slowly every [every] for as long as it is shown: what a wait looks
/// like in the look (a [WaitingMark], a busy button). With reduced motion the child is simply
/// there and still.
class Redrawing extends StatefulWidget {
  const Redrawing({super.key, required this.child, this.every = pace});

  /// The usual time from one drawing's start to the next one's.
  static const pace = Duration(milliseconds: 2800);

  final Widget child;
  final Duration every;

  @override
  State<Redrawing> createState() => _RedrawingState();
}

class _RedrawingState extends State<Redrawing> {
  Timer? _again;
  Object _round = Object();
  KritzelLook? _base, _look;
  Object? _lookRound;
  bool? _lookStill;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (lookIsStill(context)) {
      _again?.cancel();
      _again = null;
    } else {
      _again ??= Timer.periodic(widget.every, (_) {
        if (mounted) setState(() => _round = Object());
      });
    }
  }

  @override
  void dispose() {
    _again?.cancel();
    super.dispose();
  }

  /// The look that draws the child in for this round; the same one until the round, the
  /// scope's look or the motion setting changes.
  KritzelLook _lookOf(KritzelLook base, bool still) {
    if (!identical(base, _base) ||
        !identical(_round, _lookRound) ||
        still != _lookStill) {
      _base = base;
      _lookRound = _round;
      _lookStill = still;
      _look = base.copyWith(
          drawIn: still ? DrawIn.finished : DrawIn.first, visit: _round);
    }
    return _look!;
  }

  @override
  Widget build(BuildContext context) => LookScope(
        look: _lookOf(KritzelThemeScope.of(context), lookIsStill(context)),
        child: widget.child,
      );
}
