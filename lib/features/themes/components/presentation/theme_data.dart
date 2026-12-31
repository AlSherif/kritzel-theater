// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/glyph.dart';
import '../../definitions/definitions.dart';
import '../domain/contrast.dart';
import '../domain/icon_id.dart';
import 'parent_gate_look.dart';
import 'themed_route.dart';
import 'written_text.dart';

/// The paper white of strips, sheets and notes (the look check's `#FFFDF6`).
const paperWhite = 0xFFFFFDF6;

/// The dark panel of Nachtmarker's sheets and dialogs.
const nightPanel = 0xFF17171D;

/// The colours the components and the Material theme derive from a preset (design system
/// sections 2 and 8). All opaque ARGB.
final class LookColours {
  LookColours._(this.preset, this.shapes);

  factory LookColours.of(LookPreset preset,
          {ThemeShapes shapes = ThemeShapes.paperStrips}) =>
      LookColours._(preset, shapes);

  final LookPreset preset;
  final ThemeShapes shapes;

  int get ground => preset.ground;
  int get ink => preset.ink;

  /// The preset's main drawing colour: the blue of the light presets with several colours, the
  /// first neon colour on the dark ground, the graphite of the grown-ups.
  late final int main = preset.dark || preset.palette.length < 3
      ? preset.palette.first
      : preset.palette[2];

  /// The colour for reading text that stands out (links, the cursor, a chosen switch): the
  /// main colour moved toward the ink until it has 4.5 : 1 on the ground.
  late final int accent = withContrast(main, ground, 4.5, toward: ink);

  /// What is written on a filled accent (a Material filled button).
  late final int onAccent =
      mostContrasting([preset.dark ? 0xFF0D0D11 : paperWhite, ink], accent);

  /// The paper (or panel) that sheets, dialogs, cards and notes are made of.
  late final int surface = switch (shapes) {
    ThemeShapes.neonMarks =>
      preset.dark ? nightPanel : mixArgb(ground, ink, .06),
    ThemeShapes.bookPages => mixArgb(ground, 0xFFFFFFFF, .55),
    ThemeShapes.paperStrips =>
      preset.dark ? mixArgb(ground, ink, .08) : paperWhite,
  };

  /// A quiet tone on the ground: field fills, the secondary Material button, dividers' base.
  late final int quiet = mixArgb(ground, ink, preset.dark ? .14 : .07);

  /// A line that only parts things (never a button's outline).
  late final int divider = mixArgb(ground, ink, .22);

  /// The colour for "careful, this failed": the preset's red where it has one, with 4.5 : 1.
  late final int error = withContrast(
      preset.dark ? 0xFFFF6B6B : 0xFFC0392B, ground, 4.5,
      toward: ink);

  /// The [index]-th drawing colour (it wraps).
  int colour(int index) => preset.palette[index % preset.palette.length];

  /// A pastel of the [index]-th drawing colour: paper for the picture book's tabs and flaps.
  int tint(int index) =>
      mixArgb(ground, colour(index), preset.dark ? .30 : .34);

  /// The colour to write or draw with on [paper] so it has at least [ratio]: the wanted
  /// [colour] if it has, else the most contrasting of ink and paper white.
  int on(int paper, {int? colour, double ratio = 3}) {
    if (colour != null && contrastRatio(colour, paper) >= ratio) return colour;
    return mostContrasting([ink, paperWhite, 0xFF1B1B22], paper);
  }
}

final _themes = <Object, ThemeData>{};

/// The Material theme of a preset (plan theme-components, T1 and Decision 1): the colour
/// scheme from ground, ink and palette, the reading font, and the themes of fields, chips,
/// switches, sliders, list tiles, sheets, dialogs and snack bars. No button has an outline
/// rule (Decision 3): the outlined button is the quiet secondary action. Text sizes stay
/// Material's. Screens change the way the theme says ([screenChange], the theme definition's
/// word; null: the usual one of [shapes]), on every platform (plan motion-and-sound, T2). The
/// same preset values give the same (identical) theme.
ThemeData themeDataFor(LookPreset preset,
    {ThemeShapes shapes = ThemeShapes.paperStrips, String? screenChange}) {
  final change = screenChange ?? ScreenChanges.usualOf(shapes);
  final key = (
    preset.id,
    preset.ground,
    preset.ink,
    Object.hashAll(preset.palette),
    preset.readingFont,
    Object.hashAll(preset.readingFontFallbacks),
    preset.dark,
    shapes,
    change,
  );
  return _themes[key] ??= _build(preset, shapes, change);
}

ThemeData _build(LookPreset preset, ThemeShapes shapes, String change) {
  final c = LookColours.of(preset, shapes: shapes);
  final ground = Color(c.ground), ink = Color(c.ink);
  final accent = Color(c.accent), onAccent = Color(c.onAccent);
  final surface = Color(c.surface), quiet = Color(c.quiet);
  final soft = Color(mixArgb(c.ink, c.ground, .32));
  final brightness = preset.dark ? Brightness.dark : Brightness.light;
  final second = Color(withContrast(
      preset.palette.length > 1 ? preset.palette[1] : c.main, c.ground, 4.5,
      toward: c.ink));
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
  ).copyWith(
    primary: accent,
    onPrimary: onAccent,
    primaryContainer: Color(mixArgb(c.ground, c.accent, .22)),
    onPrimaryContainer: ink,
    secondary: second,
    onSecondary: Color(mostContrasting([c.ground, c.ink], second.toARGB32())),
    secondaryContainer: quiet,
    onSecondaryContainer: ink,
    tertiary: second,
    tertiaryContainer: Color(mixArgb(c.ground, second.toARGB32(), .22)),
    onTertiaryContainer: ink,
    error: Color(c.error),
    onError: Color(mostContrasting([c.ground, c.ink], c.error)),
    errorContainer: Color(mixArgb(c.ground, c.error, .2)),
    onErrorContainer: ink,
    surface: ground,
    onSurface: ink,
    onSurfaceVariant: soft,
    surfaceDim: Color(mixArgb(c.ground, c.ink, .10)),
    surfaceBright: surface,
    surfaceContainerLowest: surface,
    surfaceContainerLow: Color(mixArgb(c.surface, c.ink, .03)),
    surfaceContainer: Color(mixArgb(c.ground, c.ink, .05)),
    surfaceContainerHigh: quiet,
    surfaceContainerHighest: Color(mixArgb(c.ground, c.ink, .11)),
    outline: soft,
    outlineVariant: Color(c.divider),
    inverseSurface: ink,
    onInverseSurface: ground,
    inversePrimary: Color(mixArgb(c.accent, c.ground, .55)),
    surfaceTint: Colors.transparent,
    shadow: const Color(0xFF281E14),
    scrim: const Color(0xFF000000),
  );
  final radius = switch (shapes) {
    ThemeShapes.bookPages => 22.0,
    ThemeShapes.paperStrips => 6.0,
    ThemeShapes.neonMarks => 4.0,
  };
  final shape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
  final base = ThemeData(
    colorScheme: scheme,
    brightness: brightness,
    fontFamily: preset.readingFont,
    fontFamilyFallback: preset.readingFontFallbacks,
    scaffoldBackgroundColor: ground,
    canvasColor: ground,
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      for (final platform in TargetPlatform.values)
        platform: LookPageTransitionsBuilder(change),
    }),
    dividerColor: Color(c.divider),
    splashFactory: InkSparkle.splashFactory,
  );
  // Only `border` is themed, as one border that knows the field's state: a field that names
  // its own `border` (an outline) keeps it in every state.
  final field = switch (shapes) {
    // the picture book's rounded field
    ThemeShapes.bookPages => InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border:
            WidgetStateInputBorder.resolveWith((states) => OutlineInputBorder(
                borderRadius: BorderRadius.circular(radius),
                borderSide: states.contains(WidgetState.error)
                    ? BorderSide(color: scheme.error, width: 2)
                    : states.contains(WidgetState.focused)
                        ? BorderSide(color: accent, width: 2)
                        : BorderSide.none)),
      ),
    // a line to write on: an underline, no box
    _ => InputDecorationTheme(
        filled: false,
        border: _StateUnderline((states) => UnderlineInputBorder(
            borderSide: states.contains(WidgetState.error)
                ? BorderSide(color: scheme.error, width: 2)
                : states.contains(WidgetState.focused)
                    ? BorderSide(color: accent, width: 2)
                    : BorderSide(color: soft))),
      ),
  };
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: field,
    filledButtonTheme:
        FilledButtonThemeData(style: FilledButton.styleFrom(shape: shape)),
    elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
            shape: shape,
            elevation: 0,
            backgroundColor: quiet,
            foregroundColor: ink)),
    // Decision 3: no outline rule; the outlined button is the quiet secondary action
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            shape: shape,
            side: BorderSide.none,
            backgroundColor: quiet,
            foregroundColor: ink)),
    textButtonTheme:
        TextButtonThemeData(style: TextButton.styleFrom(shape: shape)),
    segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
            side: BorderSide(color: Color(c.divider)),
            selectedBackgroundColor: Color(mixArgb(c.ground, c.accent, .22)),
            selectedForegroundColor: ink)),
    chipTheme: ChipThemeData(
      backgroundColor: quiet,
      selectedColor: Color(mixArgb(c.ground, c.accent, .26)),
      side: BorderSide.none,
      shape: shape,
      labelStyle: TextStyle(color: ink, fontFamily: preset.readingFont),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? onAccent : soft),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent : quiet),
      trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.transparent : soft),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: accent,
      inactiveTrackColor: Color(c.divider),
      thumbColor: accent,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: ink,
      textColor: ink,
      shape: shape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      modalBackgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radius))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: shape,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      contentTextStyle:
          TextStyle(color: ground, fontFamily: preset.readingFont),
      actionTextColor: Color(mixArgb(c.main, c.ground, .35)),
      // Fixed, Material's default: the scaffold makes room for a fixed snack bar, a floating
      // one lies over the screen's last button (the scan's "Not a figure" on a phone).
      behavior: SnackBarBehavior.fixed,
    ),
    popupMenuTheme: PopupMenuThemeData(
        color: surface, surfaceTintColor: Colors.transparent, shape: shape),
    cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        shape: shape),
    dividerTheme: DividerThemeData(color: Color(c.divider)),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),
    iconTheme: IconThemeData(color: ink),
    // the shared widgets of lib/core draw their marks as the look does
    // … and the parent gate sits on the look's dialog paper
    extensions: const [GlyphLook(_drawnGlyph), parentGateLook],
  );
}

/// A shared widget's mark as the look's drawn icon (`lib/core/widgets/glyph.dart`).
Widget _drawnGlyph(
        BuildContext context, GlyphId id, double size, Color? colour) =>
    DrawnIcon(
        switch (id) {
          GlyphId.close => KIcons.close,
          GlyphId.undo => KIcons.undo,
          GlyphId.redo => KIcons.redo,
          GlyphId.search => KIcons.search,
          GlyphId.chevron => KIcons.chevron,
          GlyphId.backspace => KIcons.eraseText,
          GlyphId.picture => KIcons.pictures,
          GlyphId.madeTogether => KIcons.madeTogether,
          GlyphId.speaker => KIcons.hints,
          GlyphId.speakerOff => KIcons.mute,
          GlyphId.ai => KIcons.ai,
        },
        size: size,
        colour: colour?.toARGB32());

/// An underline that knows the field's state (Material's own state border is an outline, and
/// a field with it would be laid out as an outlined one).
class _StateUnderline extends UnderlineInputBorder
    implements WidgetStateInputBorder {
  const _StateUnderline(this._resolve);

  final WidgetPropertyResolver<InputBorder> _resolve;

  @override
  InputBorder resolve(Set<WidgetState> states) => _resolve(states);
}
