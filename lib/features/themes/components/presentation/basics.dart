// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../definitions/definitions.dart';
import '../../media/media.dart';
import '../domain/icon_id.dart';
import 'kritzel_theme_scope.dart';
import 'parts.dart';
import 'specs.dart';
import 'visit_pace.dart';
import 'written_text.dart';

/// The theme's ground behind a screen (design system section 3): the preset's ground colour
/// with the paper's tooth, none on Nachtmarker's wall.
class PaperGround extends StatelessWidget {
  const PaperGround({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final tooth = look.theme.ground == 'none'
        ? null
        : PictureCacheScope.maybeOf(context)?.resources?.tooth;
    return RepaintBoundary(
      child: CustomPaint(
        painter:
            GroundPainter(Color(look.preset.ground), tooth, look.preset.dark),
        // Material's ink (a list tile's splash) is painted on the nearest Material: one on
        // the ground, or the ground would cover it
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

/// A screen's written title with the back mark (design system sections 5 and 8): one heading
/// for the screen reader, announced once. [pictures] says the screen is one where a picture
/// is the point (home, library covers, the theater frame), for the grown-ups' graphite "by
/// content". Without a [leading] it shows the back mark when there is a screen to go back to.
///
/// It also says its screen is there (plan motion-and-sound, T1): everything on the route
/// below a `KritzelThemeScope` then draws in at the visit's pace, slowly the first time the
/// screen [screenId] is shown since the app started, twice as fast afterwards and on coming
/// back, and a preset with two graphite variants shows the visit's variant.
class ScreenHeading extends StatelessWidget {
  const ScreenHeading(
    this.title, {
    super.key,
    this.screenId,
    this.pictures = false,
    this.leading,
    this.actions = const [],
    this.penTip = false,
  });

  /// Show the pen while the title is written: only for the first heading after the first
  /// start (design system section 6).
  final bool penTip;

  final String title;

  /// What the screen is known by for its visits; null: the route's name, else the [title].
  final String? screenId;
  final bool pictures;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    // the screen's visit first: the look below is this visit's
    final route = ModalRoute.of(context);
    if (route != null) {
      VisitLog.maybeOf(context)?.declare(
          route, screenId ?? screenIdOf(route, title),
          pictures: pictures);
    }
    final look = KritzelThemeScope.of(context);
    final k = componentScaleOf(context);
    final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
    // Without a visit (no scope that counts them) a preset with two graphite variants shows
    // what the family's choice says for this kind of screen.
    final variant = look.shadedMedium == null || look.visit != null
        ? null
        : graphiteVariantFor(look.graphite,
            picturesScreen: pictures,
            visit: ScreenVisit('',
                first: false,
                shadedDraw: look.variant == GraphiteVariant.shaded));
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8 * k, vertical: 6),
      child: Row(
        children: [
          if (leading != null)
            leading!
          else if (canPop)
            Pressable(
              key: const ValueKey('screenHeadingBack'),
              label: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.maybePop(context),
              minWidth: 56,
              minHeight: 56,
              child: DrawnIcon(KIcons.back, size: 34 * k),
            ),
          Expanded(
            child: Semantics(
              header: true,
              label: title,
              excludeSemantics: true,
              child: WrittenText(title,
                  size: WrittenSize.heading,
                  variant: variant,
                  showPenTip: penTip),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// The theme's action (design system section 3): a torn strip, a tab or a written neon label
/// as the primary action, the smaller shape as the secondary one. Its label takes two lines
/// before it shrinks; it is one button for the screen reader; it can be tapped while it is
/// still being drawn. Without [onPressed] it is shown but can't be taken.
class KritzelButton extends StatelessWidget {
  const KritzelButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.rank = ActionRank.primary,
  });

  final String label;
  final IconId? icon;
  final VoidCallback? onPressed;
  final ActionRank rank;

  @override
  Widget build(BuildContext context) {
    final shapes = KritzelThemeScope.of(context).shapes;
    final spec =
        ActionSpec(label: label, icon: icon, onPressed: onPressed, rank: rank);
    return rank == ActionRank.primary
        ? shapes.primaryAction(spec)
        : shapes.secondaryAction(spec);
  }
}

/// An action shown as its drawn icon alone (design system section 9): a small action in a
/// heading, a row or a bar. The screen reader and a long press say its [label]; its target is
/// at least 48 points. Without [onPressed] it is shown but can't be taken. [selected] says it
/// is the chosen one of several, or switched on.
class IconAction extends StatelessWidget {
  const IconAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 30,
    this.target = 48,
    this.selected,
    this.colour,
  });

  final IconId icon;
  final String label;
  final VoidCallback? onPressed;

  /// The icon's size and the least side of its touch target, in points at scale 1.
  final double size, target;
  final bool? selected;

  /// One colour for the icon (ARGB); null: the form's own.
  final int? colour;

  @override
  Widget build(BuildContext context) {
    final k = math.min(componentScaleOf(context), 1.4);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Pressable(
        label: label,
        onPressed: onPressed,
        selected: selected,
        minWidth: target,
        minHeight: target,
        child: DrawnIcon(icon, size: size * k, colour: colour),
      ),
    );
  }
}

/// The action of [spec] in the theme's shape for its rank.
Widget actionOf(BuildContext context, ActionSpec spec) {
  final shapes = KritzelThemeScope.of(context).shapes;
  return spec.rank == ActionRank.primary
      ? shapes.primaryAction(spec)
      : shapes.secondaryAction(spec);
}

/// An icon or a picture with a label, for grids and choosers (design system section 9). It
/// fills the place its grid gives it; where none is set it is a square of 132 points. A
/// [caption] is a second, smaller line under the label; a chooser says which tile is
/// [selected] (the chosen one carries the look's done mark and is announced as chosen).
class DrawnTile extends StatelessWidget {
  const DrawnTile({
    super.key,
    required this.label,
    this.caption,
    this.icon,
    this.picture,
    this.onTap,
    this.selected,
  });

  final String label;
  final String? caption;

  /// For a chooser: whether this tile is the chosen one; null where nothing is chosen.
  final bool? selected;
  final IconId? icon;
  final Widget? picture;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final k = componentScaleOf(context);
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth.isFinite ? box.maxWidth : 132 * k;
      final height = box.maxHeight.isFinite ? box.maxHeight : 132 * k;
      final tile = SizedBox(
        width: width,
        height: height,
        child: look.shapes.surface(
          SurfaceKind.card,
          Column(
            children: [
              Expanded(
                child: picture ??
                    LayoutBuilder(
                        builder: (context, inner) => Center(
                            child: icon == null
                                ? null
                                : DrawnIcon(icon!,
                                    size: math.max(
                                        24,
                                        math.min(inner.maxWidth,
                                                inner.maxHeight) *
                                            0.9)))),
              ),
              const SizedBox(height: 4),
              ReadingLabel(label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall!
                      .copyWith(fontSize: 15 * math.min(k, 1.4), height: 1.1)),
              if (caption != null)
                ReadingLabel(caption!,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall!.copyWith(
                        fontSize: 12 * math.min(k, 1.4), height: 1.2)),
            ],
          ),
        ),
      );
      final said = caption == null ? label : '$label, $caption';
      final shown = selected != true
          ? tile
          : Stack(children: [
              tile,
              PositionedDirectional(
                  top: 6,
                  end: 6,
                  child: DrawnIcon(KIcons.doneCircle,
                      key: const ValueKey('tileSelected'),
                      size: 26 * math.min(k, 1.4))),
            ]);
      if (onTap == null) {
        return Semantics(
            label: said,
            selected: selected,
            child: ExcludeSemantics(child: shown));
      }
      return Pressable(
          label: said, selected: selected, onPressed: onTap, child: shown);
    });
  }
}

/// The library's tabs as paper tabs, book tabs or neon words (design system section 9). With
/// a vertical [axis] they are a side rail (phone landscape, Decision 11), which leaves the
/// top row to the filter bar.
class DrawnTabs extends StatelessWidget {
  const DrawnTabs({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
    this.axis = Axis.horizontal,
  });

  final List<TabSpec> tabs;
  final int index;
  final ValueChanged<int> onChanged;
  final Axis axis;

  /// The side rail's width at scale 1.
  static const railWidth = 96.0;

  @override
  Widget build(BuildContext context) {
    final shapes = KritzelThemeScope.of(context).shapes;
    final k = componentScaleOf(context);
    final children = [
      for (var i = 0; i < tabs.length; i++)
        shapes.tab(tabs[i],
            index: i,
            selected: i == index,
            onTap: () => onChanged(i),
            axis: axis),
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: axis == Axis.horizontal
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final tab in children)
                  Expanded(
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: tab)),
              ],
            )
          : SizedBox(
              width: railWidth * math.min(k, 1.4),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final tab in children)
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: tab),
                  ],
                ),
              ),
            ),
    );
  }
}
