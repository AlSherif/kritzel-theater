// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/paper_corners.dart';

/// Diameter of a corner handle's touch target (at least 48 dp, kids' fingers).
const cornerHandleSize = 56.0;

/// Shows a photo with the paper's four corners as large draggable handles. A drag that would
/// make the quadrilateral non-convex is refused with a short shake; while dragging, a magnifier
/// above the finger shows the corner. An arrow on the top side marks the drawing's up.
class CornerEditor extends StatefulWidget {
  const CornerEditor({
    super.key,
    required this.preview,
    required this.photoWidth,
    required this.photoHeight,
    required this.corners,
    required this.onChanged,
  });

  /// The photo as shown (any size with the photo's aspect ratio).
  final Uint8List preview;

  /// Size of the photo the [corners] refer to.
  final int photoWidth;
  final int photoHeight;
  final PaperCorners corners;
  final ValueChanged<PaperCorners> onChanged;

  @override
  State<CornerEditor> createState() => _CornerEditorState();
}

class _CornerEditorState extends State<CornerEditor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 360));
  int? _dragging;
  bool _refusedThisDrag = false;

  /// Where the finger has taken the dragged corner, in shown pixels, unclamped. Accumulated
  /// here (not from `widget.corners`, which only updates after the parent rebuilds), so the
  /// handle stays under the finger even with several moves per frame or refused moves.
  Offset _dragTarget = Offset.zero;

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _startDrag(int index, double scale) {
    final corner = widget.corners.asList[index];
    setState(() {
      _dragging = index;
      _refusedThisDrag = false;
      _dragTarget = Offset(corner.x * scale, corner.y * scale);
    });
  }

  void _drag(int index, Offset delta, double scale, Size shown) {
    _dragTarget += delta;
    final x = _dragTarget.dx.clamp(0.0, shown.width) / scale;
    final y = _dragTarget.dy.clamp(0.0, shown.height) / scale;
    final moved = widget.corners.withCorner(index, PaperPoint(x, y));
    if (moved.isConvex) {
      _refusedThisDrag = false;
      widget.onChanged(moved);
    } else if (!_refusedThisDrag) {
      _refusedThisDrag = true;
      _shake.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, constraints) {
      final scale = math.min(constraints.maxWidth / widget.photoWidth,
          constraints.maxHeight / widget.photoHeight);
      final shown = Size(widget.photoWidth * scale, widget.photoHeight * scale);
      final points = [
        for (final p in widget.corners.asList) Offset(p.x * scale, p.y * scale)
      ];
      final dragging = _dragging;
      return Center(
        child: AnimatedBuilder(
          animation: _shake,
          builder: (context, child) {
            final t = _shake.value;
            return Transform.translate(
              offset: Offset(math.sin(t * math.pi * 6) * 10 * (1 - t), 0),
              child: child,
            );
          },
          child: SizedBox.fromSize(
            size: shown,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Image.memory(widget.preview,
                      fit: BoxFit.fill, gaplessPlayback: true),
                ),
                Positioned.fill(
                  child: CustomPaint(
                      painter: _QuadPainter(points, colors.primary)),
                ),
                _TopMarker(from: points[0], to: points[1]),
                for (var i = 0; i < 4; i++)
                  Positioned(
                    left: points[i].dx - cornerHandleSize / 2,
                    top: points[i].dy - cornerHandleSize / 2,
                    width: cornerHandleSize,
                    height: cornerHandleSize,
                    child: GestureDetector(
                      key: ValueKey('scanCorner$i'),
                      behavior: HitTestBehavior.opaque,
                      dragStartBehavior: DragStartBehavior.down,
                      onPanStart: (_) => _startDrag(i, scale),
                      onPanUpdate: (details) =>
                          _drag(i, details.delta, scale, shown),
                      onPanEnd: (_) => setState(() => _dragging = null),
                      onPanCancel: () => setState(() => _dragging = null),
                      child: _Handle(active: dragging == i),
                    ),
                  ),
                if (dragging != null)
                  Positioned(
                    left: points[dragging].dx - 55,
                    top: points[dragging].dy -
                        55 +
                        _magnifierShift(points[dragging]),
                    child: IgnorePointer(
                      child: RawMagnifier(
                        size: const Size(110, 110),
                        magnificationScale: 2,
                        focalPointOffset:
                            Offset(0, -_magnifierShift(points[dragging])),
                        decoration: MagnifierDecoration(
                          shape: CircleBorder(
                              side:
                                  BorderSide(color: colors.primary, width: 3)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// The magnifier sits 100 px above the finger, or below it near the top, where above would be
/// off screen.
double _magnifierShift(Offset finger) => finger.dy < 170 ? 100 : -100;

class _Handle extends StatelessWidget {
  const _Handle({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: active ? 40 : 32,
        height: active ? 40 : 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.primary.withValues(alpha: active ? 0.5 : 0.3),
          border: Border.all(color: colors.primary, width: 4),
        ),
      ),
    );
  }
}

/// An arrow just outside the middle of the top side, pointing away from the sheet.
class _TopMarker extends StatelessWidget {
  const _TopMarker({required this.from, required this.to});

  final Offset from;
  final Offset to;

  @override
  Widget build(BuildContext context) {
    final edge = to - from;
    final angle = math.atan2(edge.dy, edge.dx);
    final mid = (from + to) / 2;
    final length = edge.distance == 0 ? 1.0 : edge.distance;
    // Normal pointing away from the sheet (up for a level top side; y points down).
    final normal = Offset(edge.dy, -edge.dx) / length;
    final at = mid + normal * 26;
    final colors = Theme.of(context).colorScheme;
    return Positioned(
      left: at.dx - 22,
      top: at.dy - 22,
      width: 44,
      height: 44,
      child: IgnorePointer(
        child: Transform.rotate(
          angle: angle,
          child: DecoratedBox(
            decoration:
                BoxDecoration(color: colors.primary, shape: BoxShape.circle),
            child: Icon(Icons.arrow_upward,
                color: colors.onPrimary,
                semanticLabel: AppLocalizations.of(context).scanTop),
          ),
        ),
      ),
    );
  }
}

class _QuadPainter extends CustomPainter {
  _QuadPainter(this.points, this.color);

  final List<Offset> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final quad = Path()..addPolygon(points, true);
    final outside = Path.combine(
        PathOperation.difference, Path()..addRect(Offset.zero & size), quad);
    canvas.drawPath(outside, Paint()..color = const Color(0x66000000));
    canvas.drawPath(
        quad,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(_QuadPainter old) =>
      old.color != color || !_samePoints(old.points, points);

  static bool _samePoints(List<Offset> a, List<Offset> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return a.length == b.length;
  }
}
