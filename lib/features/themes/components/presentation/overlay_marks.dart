// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../definitions/definitions.dart';
import '../../media/media.dart';
import '../domain/contrast.dart';
import '../domain/icon_id.dart';
import 'kritzel_theme_scope.dart';

// What is drawn over a family's picture (plan design-scan, Decisions 1 and 2): a mark, a
// handle, an outline. A child's drawing can have any colour, so every such stroke is one of
// the preset's two strongest colours over an under-stroke, light under a dark colour and dark
// under a light one. The picture itself is never tinted, textured or framed.

/// The two colours of marks and outlines over a picture, each with its under-stroke.
@immutable
final class OverlayColours {
  const OverlayColours._(this.first, this.second);

  /// The colours of [preset]: its strongest colour (the most chroma), and the strong colour
  /// whose hue is farthest from it; a preset with one colour gives its ink as the second.
  factory OverlayColours.of(LookPreset preset) {
    final seen = <int>{};
    final candidates = [
      for (final c in [...preset.palette, preset.ink])
        if (seen.add(c)) c
    ];
    int chroma(int c) {
      final r = (c >> 16) & 0xFF, g = (c >> 8) & 0xFF, b = c & 0xFF;
      return math.max(r, math.max(g, b)) - math.min(r, math.min(g, b));
    }

    final first = candidates.reduce((a, b) => chroma(b) > chroma(a) ? b : a);
    final others = [
      for (final c in candidates)
        if (c != first) c
    ];
    if (others.isEmpty) return OverlayColours._(first, first);
    final strong = [
      for (final c in others)
        if (chroma(c) * 2 >= chroma(first)) c
    ];
    double hue(int c) => HSVColor.fromColor(Color(c)).hue;
    double apart(int c) {
      final d = (hue(c) - hue(first)).abs();
      return math.min(d, 360 - d);
    }

    final second = strong.isEmpty
        ? others.reduce((a, b) => chroma(b) > chroma(a) ? b : a)
        : strong.reduce((a, b) => apart(b) > apart(a) ? b : a);
    return OverlayColours._(first, second);
  }

  /// The two colours, ARGB.
  final int first, second;

  /// The [index]-th colour (even: the first, odd: the second).
  int colour(int index) => index.isEven ? first : second;

  /// The stroke under [colour]: white, which parts the line from a coloured place of the
  /// picture and lets the colour itself carry on white paper; near-black under a light colour
  /// (a neon green, a yellow), which white paper would swallow.
  static int underOf(int colour) =>
      relativeLuminance(colour) > 0.36 ? 0xFF16161C : 0xFFFFFFFF;
}

/// The overlay colours of the look around [context].
OverlayColours overlayColoursOf(BuildContext context) =>
    OverlayColours.of(KritzelThemeScope.of(context).preset);

/// A mark drawn over a picture in the look's medium (plan design-scan, Decision 1): an icon
/// of the look ([OverlayMark.icon]) or a path in a box of 48 units ([OverlayMark.path]), in
/// one of the overlay colours over its under-stroke. It has no paper piece and takes no taps
/// (usability U8: an indicator is no button); the picture is made once and kept in the look's
/// picture cache, so showing it costs a frame nothing. Silent for the screen reader unless it
/// is given a [semanticLabel].
class OverlayMark extends StatelessWidget {
  const OverlayMark.icon(
    IconId this.icon, {
    super.key,
    this.size = 32,
    this.second = false,
    this.semanticLabel,
  }) : path = null;

  const OverlayMark.path(
    String this.path, {
    super.key,
    this.size = 32,
    this.second = false,
    this.semanticLabel,
  }) : icon = null;

  /// A ring: a handle that leaves what it marks visible in its middle.
  static const ring = 'M24 7 C33.4 7 41 14.6 41 24 C41 33.4 33.4 41 24 41 '
      'C14.6 41 7 33.4 7 24 C7 14.6 14.6 7 24 7 Z';

  final IconId? icon;
  final String? path;
  final double size;

  /// Drawn in the second overlay colour.
  final bool second;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final colours = OverlayColours.of(look.preset);
    final colour = second ? colours.second : colours.first;
    final under = OverlayColours.underOf(colour);
    final List<PathPart> own;
    var boxWidth = 48.0, boxHeight = 48.0;
    if (icon case final id?) {
      final found = look.icon(id);
      if (found == null) {
        // nothing draws it yet (the icons still load): no mark, never a glyph on a picture
        return SizedBox.square(dimension: size);
      }
      own = found.drawable.parts;
      boxWidth = found.drawable.boxWidth;
      boxHeight = found.drawable.boxHeight;
    } else {
      own = [PathPart(path!, line: 0)];
    }
    final drawable = DrawablePath([
      // the under-stroke: every outline once, wide
      for (final part in own)
        PathPart(part.path, line: 0, weight: part.weight * 2.6, keepLine: true),
      for (final part in own)
        PathPart(part.path,
            fill: part.fill >= 0 ? 1 : -1,
            line: 1,
            weight: part.weight,
            keepLine: true),
    ], boxWidth: boxWidth, boxHeight: boxHeight);
    Widget box = SizedBox.square(
      dimension: size,
      child: DrawnBox(
        drawable: drawable,
        style: DrawStyle.of(look.preset, look.mediumFor(),
            seed: hashText(icon?.id ?? path!), palette: [under, colour]),
        drawIn: DrawIn.finished,
      ),
    );
    if (look.mediumFor().renderer == MediumRenderer.neon) {
      // A neon line's glow reaches past the mark's box, where it would end in a straight
      // edge: it fades out toward the box's edge instead.
      box = ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => const RadialGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
          stops: [0, 0.8, 1],
        ).createShader(bounds),
        child: box,
      );
    }
    return IgnorePointer(
      child: semanticLabel == null
          ? ExcludeSemantics(child: box)
          : Semantics(
              label: semanticLabel,
              image: true,
              child: ExcludeSemantics(child: box)),
    );
  }
}

/// A sticker (plan design-scan: the piece the "Cover the name" step will lay over a written
/// name): a piece of paper cut with scissors in a colour of the look, lying on a picture with
/// a soft shadow. It takes the size its parent gives; [child] is what is on it.
class StickerPiece extends StatelessWidget {
  const StickerPiece(
      {super.key, this.colourIndex = 1, this.seed = 7, this.child});

  /// Which of the preset's colours the sticker has (it wraps).
  final int colourIndex;
  final int seed;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final colour = mixArgb(0xFFFFFFFF, look.colours.colour(colourIndex),
        look.preset.dark ? 1 : .8);
    return Stack(fit: StackFit.passthrough, children: [
      Positioned.fill(
        child: DrawnBox(
          drawable: DrawablePaper(
              cut: PaperCut.scissors,
              tornSides: const {},
              colour: colour,
              shadow: 0.34,
              inset: 3),
          style: look.drawing(seed),
          drawIn: DrawIn.finished,
        ),
      ),
      if (child != null)
        Padding(padding: const EdgeInsets.all(8), child: child),
    ]);
  }
}
