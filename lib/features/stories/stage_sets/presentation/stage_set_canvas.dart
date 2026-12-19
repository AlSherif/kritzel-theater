// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/stage_set.dart';

/// The paper colour behind a background plate (the script's `Fill.paper`).
const _paper = Color(0xFFFFF8E7);

/// A screen of a stage set as it looks (16:9, the theater's proportions, ADR-0007): its base
/// (a paper fill, or a background plate contained and centred on paper) and its placed figures,
/// back to front; a live figure carries a small badge. With [onFigureTap] /
/// [onFigureTransform] the figures can be edited (only then do its parts carry keys, so a
/// thumbnail next to the edited canvas doesn't repeat them).
class StageSetCanvas extends StatelessWidget {
  const StageSetCanvas({
    super.key,
    required this.screen,
    required this.figures,
    this.selected,
    this.onFigureTap,
    this.onFigureTransformStart,
    this.onFigureTransform,
  });

  final StageScreen screen;

  /// The library figures by id; placed figures (and a plate) not in it are skipped.
  final Map<FigureId, Figure> figures;
  final int? selected;
  final void Function(int index)? onFigureTap;
  final void Function(int index)? onFigureTransformStart;

  /// [moved] is in stage shares (0..1), [scale] relative to the gesture's start.
  final void Function(int index, Offset moved, double scale)? onFigureTransform;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth, h = constraints.maxHeight;
      final base = screen.base;
      final plate = switch (base) {
        PlateScreenBase(:final plate) => figures[FigureId(plate.id)],
        PaperScreenBase() => null,
      };
      return ClipRect(
        child: DecoratedBox(
          decoration: switch (base) {
            PaperScreenBase(fill: SolidFill(:final argb)) =>
              BoxDecoration(color: Color(argb)),
            PaperScreenBase(
              fill: GradientFill(:final topArgb, :final bottomArgb)
            ) =>
              BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(topArgb), Color(bottomArgb)])),
            PlateScreenBase() => const BoxDecoration(color: _paper),
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (plate != null)
                Positioned.fill(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: plate.box.width / plate.box.height,
                      child: FigureSprite(
                          key: _editable
                              ? const ValueKey('stageSetPlate')
                              : null,
                          figure: plate.id,
                          fit: BoxFit.fill),
                    ),
                  ),
                ),
              for (var i = 0; i < screen.figures.length; i++)
                if (figures[FigureId(screen.figures[i].figure.id)]
                    case final figure?)
                  _placed(context, i, screen.figures[i], figure, w, h),
            ],
          ),
        ),
      );
    });
  }

  bool get _editable => onFigureTap != null || onFigureTransform != null;

  Widget _placed(BuildContext context, int index, PlacedFigure placed,
      Figure figure, double w, double h) {
    final height = h * StageFrame.figureHeightShare * placed.scale;
    final width = height * figure.box.width / figure.box.height;
    final pose = displayPose(figure.orientation,
        placed.facing == Facing.left ? StageFacing.left : StageFacing.right);
    Widget art = DecoratedBox(
      decoration: BoxDecoration(
        border: selected == index
            ? Border.all(color: const Color(0xFFFFB300), width: 3)
            : null,
      ),
      child: FigureSprite(
          figure: figure.id,
          pose: (mirrored: pose.mirrored, rotationDeg: 0),
          fit: BoxFit.fill),
    );
    // A figure drawn from above turns about its centre (as on stage); the touch area is its
    // turned bounds.
    var boxWidth = width, boxHeight = height;
    if (pose.rotationDeg != 0) {
      final angle = pose.rotationDeg * math.pi / 180;
      final cos = math.cos(angle).abs(), sin = math.sin(angle).abs();
      boxWidth = width * cos + height * sin;
      boxHeight = width * sin + height * cos;
      art = OverflowBox(
        minWidth: width,
        maxWidth: width,
        minHeight: height,
        maxHeight: height,
        child: Transform.rotate(angle: -angle, child: art),
      );
    }
    if (placed.isLive) {
      art = Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: art),
        Positioned(
          right: -6,
          top: -6,
          child: Semantics(
            label: AppLocalizations.of(context).stageSetLive,
            child: Container(
              key: _editable ? ValueKey('stageSetLive-$index') : null,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle),
              child: Icon(
                  placed.makesSounds
                      ? Icons.record_voice_over
                      : Icons.animation,
                  size: 16,
                  color: Theme.of(context).colorScheme.onPrimary),
            ),
          ),
        ),
      ]);
    }
    return Positioned(
      key: _editable ? ValueKey('stageSetFigure-$index') : null,
      left: placed.x * w - boxWidth / 2,
      top: placed.y * h - height / 2 - boxHeight / 2,
      width: boxWidth,
      height: boxHeight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onFigureTap == null ? null : () => onFigureTap!(index),
        onScaleStart: onFigureTransform == null
            ? null
            : (_) => onFigureTransformStart?.call(index),
        onScaleUpdate: onFigureTransform == null
            ? null
            : (details) => onFigureTransform!(
                index,
                Offset(details.focalPointDelta.dx / w,
                    details.focalPointDelta.dy / h),
                details.scale),
        child: art,
      ),
    );
  }
}

/// [child] (a stage set's first screen) with an "N screens" badge in the top right corner if
/// the stage set has several [screens].
class ScreenCountBadge extends StatelessWidget {
  const ScreenCountBadge(
      {super.key, required this.screens, required this.child});

  final int screens;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (screens < 2) return child;
    final colors = Theme.of(context).colorScheme;
    return Stack(children: [
      Positioned.fill(child: child),
      Positioned(
        right: 4,
        top: 4,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.view_carousel,
                  size: 16, color: colors.onPrimaryContainer),
              const SizedBox(width: 4),
              Text(AppLocalizations.of(context).stageSetScreenCount(screens),
                  key: const ValueKey('stageSetScreenCount'),
                  style: TextStyle(color: colors.onPrimaryContainer)),
            ]),
          ),
        ),
      ),
    ]);
  }
}
