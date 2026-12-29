// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../definitions/definitions.dart' show LookEvent;
import '../../../media/media.dart';
import '../../domain/contrast.dart';
import '../../domain/icon_id.dart';
import '../kritzel_theme_scope.dart';
import '../parts.dart';
import '../specs.dart';
import '../written_text.dart';
import 'action_box.dart';
import 'shape_language.dart';
import 'tab_box.dart';

/// Bilderbuch's shapes (design system section 3): a picture book of pages, flaps and tabs.
/// The primary action is a pull tab that slides out of the page edge, icon first; the
/// secondary a flap; sheets and dialogs are fold-out pages; tabs are coloured book tabs; a
/// filter in use is a bookmark ribbon. Labels are in the reading font: the little ones' pen
/// is a finger.
final class BookPages implements ShapeLanguage {
  const BookPages();

  static const _primary = ActionMetrics(
      minHeight: 72,
      cap: 320,
      padding: EdgeInsets.fromLTRB(20, 12, 44, 12),
      iconSize: 48,
      gap: 12,
      endShare: _gripShare);
  static const _secondary = ActionMetrics(
      minHeight: 52,
      cap: 280,
      padding: EdgeInsets.fromLTRB(16, 9, 18, 9),
      iconSize: 34,
      gap: 8);
  static const _small = ActionMetrics(
      minHeight: 48,
      cap: 180,
      padding: EdgeInsets.fromLTRB(12, 8, 26, 8),
      iconSize: 28,
      gap: 4,
      endShare: _gripShare);

  /// A pull tab's grip: its ridges stand half the height from the end and 0.16 of it wide to
  /// each side (the paper piece's tab cut); a label ends before them.
  static const _gripShare = 0.74;

  @override
  bool get drawnUnderline => false;

  TextStyle _label(BuildContext context, double size) {
    final theme = Theme.of(context);
    return theme.textTheme.titleMedium!.copyWith(
        fontSize: size, height: 1.12, color: theme.colorScheme.onSurface);
  }

  @override
  Widget primaryAction(ActionSpec spec) => Builder(builder: (context) {
        final c = KritzelThemeScope.of(context).colours;
        return ActionBox(
          spec: spec,
          metrics: _primary,
          label: ActionLabel.reading(_label(context, 22)),
          background: PaperPiece(
              paper: DrawablePaper(
                  cut: PaperCut.tab, colour: c.tint(1), shadow: 0.34, inset: 5),
              seed: hashText(spec.label)),
          icon: plainIcon(spec),
        );
      });

  @override
  Widget secondaryAction(ActionSpec spec) => Builder(builder: (context) {
        final c = KritzelThemeScope.of(context).colours;
        return ActionBox(
          spec: spec,
          metrics: _secondary,
          label: ActionLabel.reading(_label(context, 18)),
          tilt: tiltOf(spec.label, 0.7),
          background: PaperPiece(
              paper: DrawablePaper(
                  cut: PaperCut.scissors,
                  colour: c.tint(2),
                  shadow: 0.3,
                  inset: 4),
              seed: hashText(spec.label)),
          icon: plainIcon(spec),
        );
      });

  @override
  Widget smallAction(ActionSpec spec, {bool compact = false, Widget? badge}) =>
      Builder(builder: (context) {
        final c = KritzelThemeScope.of(context).colours;
        return ActionBox(
          spec: spec,
          metrics: _small,
          label: ActionLabel.reading(_label(context, 15)),
          compactLabel: compact ? spec.label : null,
          badge: badge,
          background: PaperPiece(
              paper: DrawablePaper(
                  cut: compact ? PaperCut.scissors : PaperCut.tab,
                  colour: c.tint(hashText(spec.label) % 5),
                  shadow: 0.26,
                  inset: 3),
              seed: hashText(spec.label)),
          icon: plainIcon(spec),
        );
      });

  @override
  double actionWidth(BuildContext context, ActionSpec spec,
          {bool small = false}) =>
      small
          ? ActionBox.naturalWidth(
              context, spec, _small, ActionLabel.reading(_label(context, 15)))
          : spec.rank == ActionRank.primary
              ? ActionBox.naturalWidth(context, spec, _primary,
                  ActionLabel.reading(_label(context, 22)))
              : ActionBox.naturalWidth(context, spec, _secondary,
                  ActionLabel.reading(_label(context, 18)));

  @override
  Widget surface(SurfaceKind kind, Widget child) => Builder(builder: (context) {
        final k = componentScaleOf(context);
        final c = KritzelThemeScope.of(context).colours;
        final pad = switch (kind) {
          SurfaceKind.sheet => EdgeInsets.fromLTRB(20 * k, 22, 18 * k, 14 * k),
          SurfaceKind.dialog => EdgeInsets.all(24 * k),
          _ => EdgeInsets.all(13 * k),
        };
        return CustomPaint(
          painter: _PagePainter(kind,
              paper: Color(kind == SurfaceKind.note ? c.tint(1) : c.surface),
              ground: Color(c.ground)),
          child: Padding(
              padding: pad,
              child: DefaultTextStyle.merge(
                  style: TextStyle(color: Color(c.ink)), child: child)),
        );
      });

  @override
  Widget tab(TabSpec spec,
          {required int index,
          required bool selected,
          required VoidCallback onTap,
          Axis axis = Axis.horizontal}) =>
      Builder(builder: (context) {
        final c = KritzelThemeScope.of(context).colours;
        return TabBox(
          spec: spec,
          selected: selected,
          onTap: onTap,
          axis: axis,
          labelColour: c.ink,
          restOpacity: 0.82,
          background: PaperPiece(
              paper: DrawablePaper(
                  cut: PaperCut.scissors,
                  colour: c.tint(index),
                  shadow: selected ? 0.36 : 0.16,
                  inset: 4),
              seed: 70 + index),
        );
      });

  @override
  Widget filterMark(
          {required String label,
          required String removeLabel,
          required VoidCallback onRemove}) =>
      Builder(builder: (context) {
        final k = componentScaleOf(context);
        final look = KritzelThemeScope.of(context);
        final c = look.colours;
        final ribbon = mixArgb(c.ground, c.colour(hashText(label) % 5), .5);
        final ink = c.on(ribbon, colour: c.ink, ratio: 4.5);
        return Pressable(
          label: removeLabel,
          sound: LookEvent.filterMark,
          onPressed: onRemove,
          child: CustomPaint(
            painter: _RibbonPainter(Color(ribbon)),
            child: Padding(
              padding: EdgeInsets.fromLTRB(12 * k, 13, 20 * k, 13),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            _label(context, 15).copyWith(color: Color(ink)))),
                SizedBox(width: 6 * k),
                DrawnIcon(KIcons.close, size: 18 * k, colour: ink),
              ]),
            ),
          ),
        );
      });
}

/// A page of the book: paper with round outer corners, the fold's shade at its inner edge and
/// the edges of the pages below.
class _PagePainter extends CustomPainter {
  _PagePainter(this.kind, {required this.paper, required this.ground});

  final SurfaceKind kind;
  final Color paper, ground;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = kind == SurfaceKind.sheet;
    final small = kind == SurfaceKind.card || kind == SurfaceKind.note;
    final r = Radius.circular(small ? 12 : 20);
    const fold = Radius.circular(4);
    final page = sheet
        ? RRect.fromRectAndCorners(Offset.zero & size, topLeft: r, topRight: r)
        : RRect.fromRectAndCorners(
            Rect.fromLTWH(0, 0, size.width - (small ? 0 : 5), size.height),
            topLeft: fold,
            bottomLeft: fold,
            topRight: r,
            bottomRight: r);
    if (!sheet && !small) {
      // the pages below show at the outer edge
      for (final (dx, tone) in [(5.0, 0.16), (2.5, 0.09)]) {
        canvas.drawRRect(page.shift(Offset(dx, 0)),
            Paint()..color = Color.lerp(paper, const Color(0xFF6B4A2B), tone)!);
      }
    }
    canvas.drawRRect(
        page.shift(const Offset(0.5, 2)),
        Paint()
          ..color = const Color(0x55281E14)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    canvas.drawRRect(page, Paint()..color = paper);
    canvas.save();
    canvas.clipRRect(page);
    // the fold: a soft shade along the inner edge (the top edge of a sheet)
    final shade = sheet
        ? Rect.fromLTWH(0, 0, size.width, 16)
        : Rect.fromLTWH(0, 0, small ? 8 : 16, size.height);
    canvas.drawRect(
        shade,
        Paint()
          ..shader = LinearGradient(
                  begin: sheet ? Alignment.topCenter : Alignment.centerLeft,
                  end: sheet ? Alignment.bottomCenter : Alignment.centerRight,
                  colors: const [Color(0x40462314), Color(0x00462314)])
              .createShader(shade));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PagePainter old) =>
      old.kind != kind || old.paper != paper || old.ground != ground;
}

/// A bookmark ribbon: a band with a notch cut into its end.
class _RibbonPainter extends CustomPainter {
  _RibbonPainter(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 7.0;
    final bottom = size.height - 7, notch = 11.0;
    final path = Path()
      ..moveTo(0, top)
      ..lineTo(size.width, top)
      ..lineTo(size.width - notch, (top + bottom) / 2)
      ..lineTo(size.width, bottom)
      ..lineTo(0, bottom)
      ..close();
    canvas.drawPath(
        path.shift(const Offset(0.5, 1.5)),
        Paint()
          ..color = const Color(0x44281E14)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    canvas.drawPath(path, Paint()..color = colour);
    // the ribbon's woven edge
    final edge = Paint()
      ..color = Color.lerp(colour, const Color(0xFF000000), 0.16)!
      ..strokeWidth = 1.2;
    canvas.drawLine(
        Offset(2, top + 2.5), Offset(size.width - 5, top + 2.5), edge);
    canvas.drawLine(
        Offset(2, bottom - 2.5), Offset(size.width - 5, bottom - 2.5), edge);
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => old.colour != colour;
}
