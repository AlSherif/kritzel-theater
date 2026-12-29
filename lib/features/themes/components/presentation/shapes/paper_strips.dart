// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../definitions/definitions.dart' show LookEvent;
import '../../../media/media.dart';
import '../../domain/icon_id.dart';
import '../kritzel_theme_scope.dart';
import '../parts.dart';
import '../specs.dart';
import '../theme_data.dart';
import '../written_text.dart';
import 'action_box.dart';
import 'shape_language.dart';
import 'tab_box.dart';

/// Zeichenblock's shapes (design system section 3): torn paper strips lie on the sheet. The
/// primary action is a torn strip in the preset's main colour with its icon on a cut scrap,
/// the secondary a smaller white strip; sheets and dialogs are paper laid on top; tabs are
/// paper tabs; a filter in use is a scrap of tape with a drawn ×.
final class PaperStrips implements ShapeLanguage {
  const PaperStrips();

  static const _primary = ActionMetrics(
      minHeight: 64,
      cap: 344,
      padding: EdgeInsets.fromLTRB(20, 13, 20, 13),
      iconSize: 46,
      gap: 10);
  static const _secondary = ActionMetrics(
      minHeight: 48,
      cap: 300,
      padding: EdgeInsets.fromLTRB(16, 9, 18, 9),
      iconSize: 32,
      gap: 6);
  static const _small = ActionMetrics(
      minHeight: 48,
      cap: 180,
      padding: EdgeInsets.fromLTRB(12, 8, 14, 8),
      iconSize: 26,
      gap: 4);

  @override
  bool get drawnUnderline => true;

  @override
  Widget primaryAction(ActionSpec spec) => Builder(builder: (context) {
        final look = KritzelThemeScope.of(context);
        final c = look.colours;
        final coloured = look.preset.palette.length > 1;
        final paper = coloured ? c.main : paperWhite;
        final seed = hashText(spec.label);
        return ActionBox(
          spec: spec,
          metrics: _primary,
          label: ActionLabel.written(
              WrittenSize.label, c.on(paper, colour: paperWhite)),
          tilt: tiltOf(spec.label, 1.4),
          background: PaperPiece(
              paper: DrawablePaper(colour: paper, shadow: 0.32), seed: seed),
          icon: spec.icon == null
              ? null
              : (size) => SizedBox.square(
                    dimension: size,
                    child: Stack(children: [
                      // the icon sits on a cut scrap, so its colours stay its own
                      if (coloured)
                        Positioned.fill(
                            child: PaperPiece(
                                paper: const DrawablePaper(
                                    cut: PaperCut.scissors,
                                    colour: paperWhite,
                                    shadow: 0.28,
                                    inset: 3),
                                seed: seed + 1)),
                      Center(child: DrawnIcon(spec.icon!, size: size * 0.74)),
                    ]),
                  ),
        );
      });

  @override
  Widget secondaryAction(ActionSpec spec) => Builder(builder: (context) {
        final c = KritzelThemeScope.of(context).colours;
        return ActionBox(
          spec: spec,
          metrics: _secondary,
          label: ActionLabel.written(
              WrittenSize.small, c.on(paperWhite, colour: c.accent)),
          tilt: tiltOf(spec.label, 0.8),
          background: PaperPiece(
              paper: const DrawablePaper(
                  tornSides: {PaperSide.end},
                  colour: paperWhite,
                  shadow: 0.26,
                  inset: 4),
              seed: hashText(spec.label)),
          icon: plainIcon(spec),
        );
      });

  @override
  Widget smallAction(ActionSpec spec, {bool compact = false, Widget? badge}) =>
      Builder(builder: (context) {
        final theme = Theme.of(context);
        return ActionBox(
          spec: spec,
          metrics: _small,
          label: ActionLabel.reading(theme.textTheme.labelLarge!
              .copyWith(color: theme.colorScheme.onSurface)),
          compactLabel: compact ? spec.label : null,
          badge: badge,
          background: PaperPiece(
              paper: const DrawablePaper(
                  tornSides: {PaperSide.end},
                  colour: paperWhite,
                  shadow: 0.22,
                  roughness: 2.2,
                  inset: 3),
              seed: hashText(spec.label)),
          icon: plainIcon(spec),
        );
      });

  @override
  double actionWidth(BuildContext context, ActionSpec spec,
      {bool small = false}) {
    final c = KritzelThemeScope.of(context).colours;
    if (small) {
      return ActionBox.naturalWidth(context, spec, _small,
          ActionLabel.reading(Theme.of(context).textTheme.labelLarge!));
    }
    return spec.rank == ActionRank.primary
        ? ActionBox.naturalWidth(context, spec, _primary,
            ActionLabel.written(WrittenSize.label, c.ink))
        : ActionBox.naturalWidth(context, spec, _secondary,
            ActionLabel.written(WrittenSize.small, c.ink));
  }

  @override
  Widget surface(SurfaceKind kind, Widget child) => Builder(builder: (context) {
        final k = componentScaleOf(context);
        final ink = Color(KritzelThemeScope.of(context).colours.ink);
        final text =
            DefaultTextStyle.merge(style: TextStyle(color: ink), child: child);
        switch (kind) {
          case SurfaceKind.sheet:
            // a sheet is large: its torn top edge is a drawn piece, the rest plain paper
            return Stack(children: [
              Positioned.fill(
                  top: 16,
                  left: 5,
                  right: 5,
                  child: CustomPaint(
                      painter: GroundPainter(
                          const Color(paperWhite),
                          PictureCacheScope.maybeOf(context)?.resources?.tooth,
                          false))),
              const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 30,
                  child: PaperPiece(
                      paper: DrawablePaper(
                          tornSides: {PaperSide.top},
                          colour: paperWhite,
                          shadow: 0.3,
                          roughness: 4,
                          inset: 5),
                      seed: 31)),
              Padding(
                  padding: EdgeInsets.fromLTRB(18 * k, 30, 18 * k, 14 * k),
                  child: text),
            ]);
          case SurfaceKind.dialog:
          case SurfaceKind.card:
          case SurfaceKind.note:
            final pad = switch (kind) {
              SurfaceKind.dialog => 24.0,
              SurfaceKind.card => 13.0,
              _ => 14.0,
            };
            return Stack(children: [
              Positioned.fill(
                  child: PaperPiece(
                      paper: DrawablePaper(
                          cut: kind == SurfaceKind.note
                              ? PaperCut.torn
                              : PaperCut.scissors,
                          tornSides: const {PaperSide.bottom},
                          colour: kind == SurfaceKind.note
                              ? 0xFFFFF4BF
                              : paperWhite,
                          shadow: kind == SurfaceKind.dialog ? 0.4 : 0.26,
                          inset: kind == SurfaceKind.dialog ? 7 : 4),
                      seed: 41 + kind.index)),
              Padding(padding: EdgeInsets.all(pad * k), child: text),
            ]);
        }
      });

  @override
  Widget tab(TabSpec spec,
          {required int index,
          required bool selected,
          required VoidCallback onTap,
          Axis axis = Axis.horizontal}) =>
      Builder(builder: (context) {
        final look = KritzelThemeScope.of(context);
        final c = look.colours;
        final ground = look.preset.dark ? c.surface : paperWhite;
        return TabBox(
          spec: spec,
          selected: selected,
          onTap: onTap,
          axis: axis,
          tilt: selected ? -1.6 : 0,
          labelColour: c.ink,
          background: PaperPiece(
              paper: DrawablePaper(
                  cut: PaperCut.scissors,
                  colour: selected
                      ? ground
                      : (look.preset.dark ? c.quiet : 0xFFF1ECDD),
                  shadow: selected ? 0.34 : 0.14,
                  inset: 4),
              seed: 60 + index),
        );
      });

  @override
  Widget filterMark(
          {required String label,
          required String removeLabel,
          required VoidCallback onRemove}) =>
      Builder(builder: (context) {
        final k = componentScaleOf(context);
        final theme = Theme.of(context);
        return Pressable(
          label: removeLabel,
          sound: LookEvent.filterMark,
          onPressed: onRemove,
          child: tilted(
            tiltOf(label, 2),
            Stack(children: [
              Positioned.fill(
                  top: 6,
                  bottom: 6,
                  child: PaperPiece(
                      // masking tape: see-through, torn at both ends
                      paper: const DrawablePaper(
                          colour: 0xE6F3E2A2,
                          shadow: 0.16,
                          roughness: 2.4,
                          inset: 2),
                      seed: hashText(label))),
              Padding(
                padding: EdgeInsets.fromLTRB(14 * k, 13, 10 * k, 13),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge!
                              .copyWith(color: const Color(0xFF2B2433)))),
                  SizedBox(width: 6 * k),
                  DrawnIcon(KIcons.close,
                      size: 18 * k, colour: const Color(0xFF2B2433).toARGB32()),
                ]),
              ),
            ]),
          ),
        );
      });
}
