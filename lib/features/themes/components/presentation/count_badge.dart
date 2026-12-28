// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../definitions/definitions.dart';
import '../../media/media.dart';
import 'kritzel_theme_scope.dart';

/// A small number on a button, a tab or a row (design system section 9): a dot of finger
/// paint with the number in it, or a disc of the ground with a drawn ring in pencil, graphite
/// or (Nachtmarker's second colour) neon, so the number stands in ink on paper and what lies
/// under the badge doesn't show through. Above 99 it says "99+".
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final c = look.colours;
    final k = componentScaleOf(context);
    final filled = look.medium.renderer == MediumRenderer.fingerPaint;
    final colour = look.preset.palette.length > 1
        ? c.colour(look.preset.dark ? 1 : 0)
        : c.ink;
    final text = count > 99 ? '99+' : '$count';
    final side = (text.length > 2 ? 30.0 : 24.0) * k;
    return SizedBox(
      width: side,
      height: 24 * k,
      child: Stack(alignment: Alignment.center, children: [
        if (!filled)
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.all(2 * k),
              child: DecoratedBox(
                  decoration: ShapeDecoration(
                      color: Color(c.ground), shape: const StadiumBorder())),
            ),
          ),
        Positioned.fill(
          child: DrawnBox(
            drawable: DrawablePath([
              PathPart(
                  'M24 3 C36 3 45 12 45 24 C45 36 36 45 24 45 '
                  'C12 45 3 36 3 24 C3 12 12 3 24 3 Z',
                  fill: filled ? 0 : -1,
                  line: 0,
                  keepLine: !filled)
            ], stretch: true),
            style: look.drawing(count, palette: [colour]),
            drawIn: DrawIn.finished,
          ),
        ),
        Text(
          text,
          textScaler: TextScaler.noScaling,
          style: Theme.of(context).textTheme.labelSmall!.copyWith(
              fontSize: 12 * k,
              height: 1,
              fontWeight: FontWeight.w700,
              color: Color(filled
                  ? c.on(colour, colour: c.ground, ratio: 4.5)
                  : (look.preset.dark
                      ? c.on(c.ground, colour: colour, ratio: 4.5)
                      : c.ink))),
        ),
      ]),
    );
  }
}
