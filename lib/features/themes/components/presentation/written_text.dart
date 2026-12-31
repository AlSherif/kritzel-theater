// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../definitions/definitions.dart';
import '../../media/media.dart';
import '../domain/icon_id.dart';
import 'kritzel_theme_scope.dart';
import 'material_glyphs.dart';
import 'parts.dart';
import 'specs.dart';

/// A short text written by hand in the look's medium (design system section 5): a heading, a
/// button's label, the app's name. It takes up to [maxLines] lines at full size and shrinks
/// only then, never cutting a word; it grows with the text scale to what its place allows.
/// The screen reader hears [text] once; the strokes are hidden.
class WrittenText extends StatelessWidget {
  const WrittenText(
    this.text, {
    super.key,
    this.size = WrittenSize.label,
    this.maxLines = 2,
    this.colour,
    this.align = WritingAlign.start,
    this.variant,
    this.showPenTip = false,
  });

  /// Show the pen while the text is written (only where drawing is the event: the first
  /// heading after the first start, design system section 6).
  final bool showPenTip;

  final String text;
  final WrittenSize size;
  final int maxLines;

  /// One colour for the whole text (ARGB); null: the preset's colours, word by word.
  final int? colour;
  final WritingAlign align;

  /// The graphite variant for a preset that has two; null: the look's.
  final GraphiteVariant? variant;

  /// The widest a written text gets when its place sets no limit, at scale 1.
  static const unboundedWidth = 344.0;

  @override
  Widget build(BuildContext context) {
    final s = ShapeContext(context);
    final style = s.look.writing(text, colour: colour, variant: variant);
    final drawable = DrawableText(text,
        penFont: s.look.preset.penFont,
        size: size.points * s.scale,
        align: align,
        colourBy: colour == null ? ColourBy.word : ColourBy.all);
    return Semantics(
      label: text,
      child: LayoutBuilder(builder: (context, box) {
        final bounded = box.maxWidth.isFinite;
        final width = bounded ? box.maxWidth : unboundedWidth * s.scale;
        final fit = fitWritten(drawable, style, s.fonts,
            width: width, maxLines: maxLines, textScale: s.textScale);
        return SizedBox(
          width:
              bounded && align != WritingAlign.start ? width : fit.size.width,
          height: fit.size.height,
          child: DrawnBox(
              drawable: fit.text,
              style: style,
              drawIn: s.look.drawIn,
              visit: s.look.visit,
              showPenTip: showPenTip,
              textScale: s.textScale),
        );
      }),
    );
  }
}

/// An icon by its id in the preset's form and medium (design system section 9). An id the
/// preset's form doesn't draw shows the common form; an id nothing draws shows a plain
/// Material glyph in the preset's ink. Silent for the screen reader unless it is given a
/// [semanticLabel].
class DrawnIcon extends StatelessWidget {
  const DrawnIcon(
    this.id, {
    super.key,
    this.size = 32,
    this.semanticLabel,
    this.colour,
  });

  final IconId id;
  final double size;
  final String? semanticLabel;

  /// One colour for the whole icon (ARGB): a mark beside a neon word. Null: the form's own.
  final int? colour;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final found = look.icon(id, colour: colour);
    final Widget picture;
    if (found != null) {
      picture = DrawnBox(
          drawable: found.drawable,
          style: found.style,
          drawIn: look.drawIn,
          visit: look.visit);
    } else if (!look.iconsLoaded) {
      picture = const SizedBox.shrink();
    } else {
      picture = Icon(materialGlyphFor(id),
          size: size * 0.86, color: Color(colour ?? look.preset.ink));
    }
    // The icon says its size itself, without asking its picture: the picture is laid out by
    // a layout builder, which can't answer the intrinsic and dry layout questions of a
    // dialog, a menu or a list tile it may stand in.
    // And it keeps its size in the middle of a place that is larger (a field's mark, a
    // tile's placeholder).
    final box = Center(
        widthFactor: 1,
        heightFactor: 1,
        child: SizedOverflowBox(
            size: Size.square(size),
            child: SizedBox.square(
                dimension: size,
                child: found == null ? Center(child: picture) : picture)));
    return semanticLabel == null
        ? ExcludeSemantics(child: box)
        : Semantics(
            label: semanticLabel,
            image: true,
            child: ExcludeSemantics(child: box));
  }
}

/// The preset's logo (design system section 2), drawn in within the logo's time limits.
class DrawnLogo extends StatelessWidget {
  const DrawnLogo({super.key, this.size = 96, this.semanticLabel});

  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final logo = look.logo;
    final box = SizedBox.square(
      dimension: size,
      child: logo == null
          ? (look.iconsLoaded
              ? DrawnIcon(KIcons.stage, size: size)
              : const SizedBox.shrink())
          : DrawnBox(
              drawable: logo.drawable,
              style: logo.style,
              drawIn: look.drawIn,
              visit: look.visit),
    );
    return semanticLabel == null
        ? ExcludeSemantics(child: box)
        : Semantics(
            label: semanticLabel,
            image: true,
            child: ExcludeSemantics(child: box));
  }
}
