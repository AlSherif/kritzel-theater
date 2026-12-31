// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

/// The small marks the shared widgets of `lib/core/widgets` show (a sheet's close mark, a
/// chip's X, a field's undo and redo, a row's arrow).
enum GlyphId {
  close,
  undo,
  redo,
  search,
  chevron,
  backspace,
  picture,
  madeTogether,
  speaker,
  speakerOff,

  /// Looked at by the AI.
  ai,
}

/// How the app's look draws the shared widgets' marks (plan design-home-library, Decision 3):
/// `lib/core` imports no module, so it takes the look through Material's theme only. The
/// module `themes` puts this into the `ThemeData` it builds from the preset; a theme without
/// it (a plain test app) shows Material's own glyphs.
@immutable
class GlyphLook extends ThemeExtension<GlyphLook> {
  const GlyphLook(this.build);

  /// The mark [id] at [size] points; [colour] where the caller sets one.
  final Widget Function(
      BuildContext context, GlyphId id, double size, Color? colour) build;

  @override
  GlyphLook copyWith() => this;

  @override
  GlyphLook lerp(GlyphLook? other, double t) => t < 0.5 ? this : other ?? this;
}

/// One of the shared widgets' marks, as the theme draws it ([GlyphLook]); without a look, the
/// plain Material glyph registered here as its fallback.
class Glyph extends StatelessWidget {
  const Glyph(this.id, {super.key, this.size = 24, this.colour});

  final GlyphId id;
  final double size;
  final Color? colour;

  static const _fallback = <GlyphId, IconData>{
    GlyphId.close: Icons.close,
    GlyphId.undo: Icons.undo,
    GlyphId.redo: Icons.redo,
    GlyphId.search: Icons.search,
    GlyphId.chevron: Icons.chevron_right,
    GlyphId.backspace: Icons.backspace_outlined,
    GlyphId.picture: Icons.image_outlined,
    GlyphId.madeTogether: Icons.account_tree_outlined,
    GlyphId.speaker: Icons.volume_up_rounded,
    GlyphId.speakerOff: Icons.volume_off_rounded,
    GlyphId.ai: Icons.auto_awesome,
  };

  @override
  Widget build(BuildContext context) {
    final look = Theme.of(context).extension<GlyphLook>();
    if (look != null) return look.build(context, id, size, colour);
    return Icon(_fallback[id], size: size, color: colour);
  }
}
