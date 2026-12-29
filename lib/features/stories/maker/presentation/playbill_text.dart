// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/themes/themes.dart'
    show
        DrawIn,
        KritzelLook,
        KritzelThemeScope,
        LookScope,
        PictureCacheScope,
        WritingAlign,
        WrittenSize,
        WrittenText;
import 'package:material_ui/material_ui.dart';

/// How a line of the playbill looks.
enum PlaybillStyle {
  /// The story's title: the look's written heading.
  heading,

  /// Everything else: the reading text.
  body,
}

/// Whether texts appear whole here: the device's reduced motion, the family's "less motion" or
/// a device too slow to draw in (the same rule the theme's drawn things follow).
bool playbillIsStill(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    (PictureCacheScope.maybeOf(context)?.finishedOnly ?? false);

/// One line of the playbill (plan playbill, Decision 2): the one place that knows how a line
/// looks and how it is written out.
///
/// A [PlaybillStyle.heading] is the look's written heading ([WrittenText], with the pen while
/// it is written), drawn in by the theme at its own writing pace; a [PlaybillStyle.body] line
/// is the reading text, its characters revealed over [writing] (the layout is the whole
/// text's from the start, so nothing jumps). Without [writeOut], and with reduced motion
/// ([playbillIsStill]), the text is whole and fades in. Where no look is above it (a test
/// without the theme's scope) the heading is the Material heading style, revealed like a body
/// line.
///
/// Silent for the screen reader: the playbill announces each text once, when it is complete.
class PlaybillLine extends StatefulWidget {
  const PlaybillLine(
    this.text, {
    super.key,
    this.style = PlaybillStyle.body,
    this.writeOut = false,
    this.writing = Duration.zero,
    this.lead,
  });

  final String text;
  final PlaybillStyle style;

  /// Written out (the title, the first line) or simply there.
  final bool writeOut;

  /// How long writing a body line out takes (the playbill's timing says).
  final Duration writing;

  /// What stands before the text in a stronger weight (the first line's speaker), there from
  /// the start.
  final String? lead;

  /// How long a text that is simply there takes to fade in.
  static const fade = Duration(milliseconds: 350);

  @override
  State<PlaybillLine> createState() => _PlaybillLineState();
}

class _PlaybillLineState extends State<PlaybillLine>
    with SingleTickerProviderStateMixin {
  // The fade keeps its time whatever the device's animation scale: it is the reduced form.
  late final AnimationController _shown = AnimationController(
      vsync: this, animationBehavior: AnimationBehavior.preserve);
  bool? _revealing;
  KritzelLook? _base, _look;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final revealing = widget.writeOut &&
        !playbillIsStill(context) &&
        widget.writing > Duration.zero;
    if (revealing == _revealing) return;
    final first = _revealing == null;
    _revealing = revealing;
    if (!first && !revealing) {
      // Motion was switched off while writing: the text is whole at once.
      _shown.value = 1;
      return;
    }
    if (!first) return;
    _shown
      ..duration = revealing ? widget.writing : PlaybillLine.fade
      ..forward();
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  /// The look that writes this line's heading in once (this state is its visit) or shows it
  /// finished; the same look as long as the scope's is the same.
  KritzelLook _lookOf(KritzelLook base) {
    if (!identical(base, _base)) {
      _base = base;
      _look = base.copyWith(
          drawIn: widget.writeOut ? DrawIn.first : DrawIn.finished,
          visit: this);
    }
    return _look!;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = widget.style == PlaybillStyle.heading;
    final look = heading && PictureCacheScope.maybeOf(context) != null
        ? KritzelThemeScope.maybeOf(context)
        : null;
    final Widget line;
    if (look != null) {
      line = LookScope(
        look: _lookOf(look),
        child: WrittenText(widget.text,
            size: WrittenSize.heading,
            maxLines: 3,
            align: WritingAlign.centre,
            showPenTip: widget.writeOut),
      );
    } else {
      final style = (heading
              ? theme.textTheme.headlineMedium
              : theme.textTheme.bodyLarge) ??
          const TextStyle();
      line = AnimatedBuilder(
        animation: _shown,
        builder: (context, _) {
          final revealing = _revealing ?? false;
          final runes = widget.text.runes.toList();
          final count = revealing
              ? (runes.length * _shown.value).floor().clamp(0, runes.length)
              : runes.length;
          final text = Text.rich(
            TextSpan(children: [
              if (widget.lead case final lead?)
                TextSpan(
                    text: lead,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: String.fromCharCodes(runes.take(count))),
              if (count < runes.length)
                TextSpan(
                    text: String.fromCharCodes(runes.skip(count)),
                    style: const TextStyle(color: Color(0x00000000))),
            ]),
            textAlign: TextAlign.center,
            style: style,
          );
          return revealing ? text : Opacity(opacity: _shown.value, child: text);
        },
      );
    }
    return ExcludeSemantics(child: line);
  }
}
