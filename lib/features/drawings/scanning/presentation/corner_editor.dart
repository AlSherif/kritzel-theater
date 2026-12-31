// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart' show DrawingMat;
import '../domain/paper_corners.dart';

/// Side of a corner handle's touch target (at least 48 points, kids' fingers).
const cornerHandleSize = 56.0;

/// Shows a photo on the neutral mat with the paper's four corners as large draggable handles:
/// rings drawn in the look's medium, in an overlay colour over its under-stroke, so they read
/// on any photo (plan design-scan, Decisions 1 and 2). A drag that would make the
/// quadrilateral non-convex is refused with a short shake; while dragging, a magnifier above
/// the finger shows the corner. A drawn arrow inside the top side marks the drawing's up.
///
/// The editor keeps half a handle of room around the photo itself, so every handle's whole
/// touch target lies inside the editor's own area, whatever is above or beside it; the up
/// mark lies inside the photo, so it is whole after every "Turn" (usability U7). The photo is
/// never tinted or framed: outside the paper it is only dimmed, as before.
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
    final overlay = overlayColoursOf(context);
    final line = Color(overlay.first);
    final under = Color(OverlayColours.underOf(overlay.first));
    const room = cornerHandleSize / 2;
    // The photo lies on the mat with half a handle of room around it, and that room belongs
    // to the stack the handles are in: a handle on the photo's very corner keeps its whole
    // hit area (usability U7).
    return DrawingMat(
      child: LayoutBuilder(builder: (context, constraints) {
        final scale = math.min(
            math.max(1, constraints.maxWidth - 2 * room) / widget.photoWidth,
            math.max(1, constraints.maxHeight - 2 * room) / widget.photoHeight);
        final shown =
            Size(widget.photoWidth * scale, widget.photoHeight * scale);
        final points = [
          for (final p in widget.corners.asList)
            Offset(p.x * scale, p.y * scale)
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
            child: SizedBox(
              width: shown.width + 2 * room,
              height: shown.height + 2 * room,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: room,
                    top: room,
                    width: shown.width,
                    height: shown.height,
                    child: Stack(clipBehavior: Clip.none, children: [
                      Positioned.fill(
                        child: Image.memory(widget.preview,
                            key: const ValueKey('scanPhoto'),
                            fit: BoxFit.fill,
                            gaplessPlayback: true),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                            painter: _QuadPainter(points, line, under)),
                      ),
                      _TopMarker(from: points[0], to: points[1], within: shown),
                    ]),
                  ),
                  for (var i = 0; i < 4; i++)
                    Positioned(
                      left: points[i].dx + room - cornerHandleSize / 2,
                      top: points[i].dy + room - cornerHandleSize / 2,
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
                      left: points[dragging].dx + room - 55,
                      top: points[dragging].dy +
                          room -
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
                                side: BorderSide(color: line, width: 3)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// The magnifier sits 100 px above the finger, or below it near the top, where above would be
/// off screen.
double _magnifierShift(Offset finger) => finger.dy < 170 ? 100 : -100;

/// A corner's handle: a drawn ring that leaves the corner itself visible, a little larger
/// while it is dragged. The mark is a kept picture; dragging only moves and scales it.
class _Handle extends StatelessWidget {
  const _Handle({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedScale(
        scale: active ? 1.2 : 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 120),
        child: const OverlayMark.path(OverlayMark.ring, size: 44),
      ),
    );
  }
}

/// How far inside the top side the up mark's middle lies, and the mark's size.
const _topMarkInset = 30.0, _topMarkSize = 40.0;

/// A drawn arrow just inside the middle of the top side, pointing at it: "this side is up".
/// It lies inside the photo ([within]), so it is whole wherever the top side is.
class _TopMarker extends StatelessWidget {
  const _TopMarker(
      {required this.from, required this.to, required this.within});

  final Offset from;
  final Offset to;
  final Size within;

  @override
  Widget build(BuildContext context) {
    final edge = to - from;
    final angle = math.atan2(edge.dy, edge.dx);
    final mid = (from + to) / 2;
    final length = edge.distance == 0 ? 1.0 : edge.distance;
    // Normal pointing into the sheet (down for a level top side; y points down).
    final inward = Offset(-edge.dy, edge.dx) / length;
    const half = _topMarkSize / 2;
    final wanted = mid + inward * _topMarkInset;
    final at = Offset(
        wanted.dx.clamp(half, math.max(half, within.width - half)).toDouble(),
        wanted.dy.clamp(half, math.max(half, within.height - half)).toDouble());
    return Positioned(
      key: const ValueKey('scanTopMark'),
      left: at.dx - half,
      top: at.dy - half,
      width: _topMarkSize,
      height: _topMarkSize,
      child: Transform.rotate(
        angle: angle,
        child: OverlayMark.icon(KIcons.up,
            size: _topMarkSize,
            second: true,
            semanticLabel: AppLocalizations.of(context).scanTop),
      ),
    );
  }
}

/// The paper's outline and the dimmed rest of the photo. The line follows the finger, so it
/// is a plain stroke in the overlay colour over its under-stroke, not a picture of the
/// medium: nothing here is drawn anew by the look's painter while a corner moves.
class _QuadPainter extends CustomPainter {
  _QuadPainter(this.points, this.color, this.under);

  final List<Offset> points;
  final Color color, under;

  @override
  void paint(Canvas canvas, Size size) {
    final quad = Path()..addPolygon(points, true);
    final outside = Path.combine(
        PathOperation.difference, Path()..addRect(Offset.zero & size), quad);
    canvas.drawPath(outside, Paint()..color = const Color(0x66000000));
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
          quad,
          stroke
            ..color = under
            ..strokeWidth = 6)
      ..drawPath(
          quad,
          stroke
            ..color = color
            ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(_QuadPainter old) =>
      old.color != color ||
      old.under != under ||
      !_samePoints(old.points, points);

  static bool _samePoints(List<Offset> a, List<Offset> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return a.length == b.length;
  }
}
