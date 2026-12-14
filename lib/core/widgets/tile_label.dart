// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

/// A short label under a tile's icon. A single word never breaks mid-word ("Scheinw-erfer",
/// usability review U6/U14): it shrinks to fit one line instead. Several words wrap at spaces
/// onto up to [maxLines] lines, and a word too long for its line shrinks the label as well.
class TileLabel extends StatelessWidget {
  const TileLabel(this.text,
      {super.key,
      this.style,
      this.maxLines = 2,
      this.textAlign = TextAlign.center});

  final String text;
  final TextStyle? style;
  final int maxLines;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context);
      final base = DefaultTextStyle.of(context).style.merge(style);
      // The widest word at the tile's text scale; if it can't fit a line, shrink it all.
      final words = text.split(RegExp(r'\s+'));
      var widest = 0.0;
      for (final word in words) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: base),
          textDirection: Directionality.of(context),
          textScaler: scale,
          maxLines: 1,
        )..layout();
        if (painter.width > widest) widest = painter.width;
        painter.dispose();
      }
      final room = constraints.maxWidth;
      final label = Text(
        text,
        textAlign: textAlign,
        maxLines: words.length == 1 ? 1 : maxLines,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
      if (!room.isFinite || widest <= room) return label;
      return SizedBox(
        width: room,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: textAlign == TextAlign.center
              ? Alignment.center
              : AlignmentDirectional.centerStart,
          child: SizedBox(width: widest + 1, child: label),
        ),
      );
    });
  }
}
