// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../media/media.dart';

/// A wrapping grid of equal tiles that is not lazy (every tile ends up in the tree, reachable
/// for the screen reader and for a scroll to what lies below) and still opens without a long
/// frame: the first [atOnce] tiles are there in the first frame, then [perFrame] more in each
/// frame ([whileDrawing] while the page draws in) until all are. Every tile has its place from the start ([tileSize]), so nothing moves
/// while they fill in.
///
/// For choosers with a tile per figure of the library: 270 drawn tiles in one frame took about
/// 100 ms, and with too many tiles a frame the slowest tenth of the frames passed 8 ms on a
/// tablet emulator (plan design-speed-check, `docs/evaluations/design-speed.md`).
class TileWrap extends StatefulWidget {
  const TileWrap({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.tileSize,
    this.spacing = 8,
  });

  /// How many tiles are there in the first frame, and how many each later frame adds: fewer
  /// while something on the page draws in, which has its own work in every frame.
  static const atOnce = 16, perFrame = 4, whileDrawing = 1;

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// The size every tile has.
  final Size tileSize;

  /// The room between the tiles, in both directions.
  final double spacing;

  @override
  State<TileWrap> createState() => _TileWrapState();
}

class _TileWrapState extends State<TileWrap> {
  int _shown = TileWrap.atOnce;
  bool _waiting = false;

  /// The tiles built since the parent last built: a frame that fills in more leaves them as
  /// they are (Flutter skips an identical widget), or it would build all of them again.
  final List<Widget> _tiles = [];
  late Widget _empty = SizedBox.fromSize(size: widget.tileSize);

  MediaHost? _media;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _media = PictureCacheScope.maybeOf(context);
    // the builder may read the look through this widget's context
    _tiles.clear();
  }

  @override
  void didUpdateWidget(TileWrap old) {
    super.didUpdateWidget(old);
    _tiles.clear();
    if (widget.tileSize != old.tileSize) {
      _empty = SizedBox.fromSize(size: widget.tileSize);
    }
    // more tiles than before (a filter taken away): the new ones fill in the same way
    _shown = math.max(TileWrap.atOnce, math.min(_shown, old.itemCount));
  }

  void _fillIn() {
    if (_waiting || _shown >= widget.itemCount) return;
    _waiting = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _waiting = false;
      if (!mounted) return;
      final drawing = _media?.drawing ?? false;
      setState(
          () => _shown += drawing ? TileWrap.whileDrawing : TileWrap.perFrame);
    });
  }

  @override
  Widget build(BuildContext context) {
    _fillIn();
    for (var i = _tiles.length; i < math.min(_shown, widget.itemCount); i++) {
      // a layer of its own: a tile whose picture arrives, or a new one, repaints no other
      final tile = widget.itemBuilder(context, i);
      final key = tile.key;
      _tiles.add(RepaintBoundary(
          key: key == null ? null : ValueKey<Key>(key), child: tile));
    }
    return Wrap(
      spacing: widget.spacing,
      runSpacing: widget.spacing,
      children: [
        ..._tiles,
        for (var i = _tiles.length; i < widget.itemCount; i++) _empty,
      ],
    );
  }
}
