// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../features/drawings/drawings.dart'
    show DefaultRole, Figure, FigureCatalog, figureCatalogProvider;
import '../features/themes/themes.dart' show CutOutFrame;

/// Where home reads the family's figures for its decoration: the library's read port. Tests
/// that pump the start screen without the family's libraries override it.
final homeFiguresProvider =
    Provider<FigureCatalog>((ref) => ref.watch(figureCatalogProvider));

/// The most figures home shows.
const homeFiguresShown = 3;

/// Home's decoration (plan design-home-library, Decision 2): up to three of the family's
/// latest figures as cut-outs (on a new install the sample pack's), standing in a row. A
/// tapped figure waves once (a small rotation, no sound; still with reduced motion). Nothing
/// is shown while the library has no figure or can't be read.
class HomeFigures extends ConsumerStatefulWidget {
  const HomeFigures({super.key, required this.height});

  /// A figure's height in points.
  final double height;

  @override
  ConsumerState<HomeFigures> createState() => _HomeFiguresState();
}

class _HomeFiguresState extends ConsumerState<HomeFigures> {
  late final FigureCatalog _catalog = ref.read(homeFiguresProvider);
  StreamSubscription<void>? _changes;
  List<({Figure figure, Uint8List sprite})> _shown = const [];
  var _reading = false;
  var _again = false;

  @override
  void initState() {
    super.initState();
    _changes = _catalog.changes.listen((_) => _read());
    _read();
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    if (_reading) {
      _again = true;
      return;
    }
    _reading = true;
    try {
      do {
        _again = false;
        var shown = <({Figure figure, Uint8List sprite})>[];
        try {
          final figures = [
            for (final figure in await _catalog.figures())
              if (figure.defaultRole == DefaultRole.actor) figure,
          ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          for (final figure in figures) {
            if (shown.length == homeFiguresShown) break;
            final sprite = await _catalog.spriteBytes(figure.id);
            if (sprite != null) shown.add((figure: figure, sprite: sprite));
          }
        } on Object {
          // The library can't be read: no decoration.
          shown = const [];
        }
        if (!mounted) return;
        final same = shown.length == _shown.length &&
            [
              for (var i = 0; i < shown.length; i++)
                shown[i].figure.id == _shown[i].figure.id &&
                    shown[i].sprite.length == _shown[i].sprite.length,
            ].every((same) => same);
        if (!same) setState(() => _shown = shown);
      } while (_again);
    } finally {
      _reading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // The row keeps its room without figures too: nothing on home moves when they come.
    if (_shown.isEmpty) return SizedBox(height: widget.height);
    // Smaller on a screen too narrow for three figures side by side.
    return SizedBox(
      height: widget.height,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          height: widget.height,
          child: Row(
            key: const ValueKey('homeFigures'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, shown) in _shown.indexed)
                Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: widget.height * 0.06),
                  child: _WavingFigure(
                    key: ValueKey('homeFigure-${shown.figure.id.value}'),
                    name: shown.figure.name,
                    // the middle one stands a little higher than its neighbours
                    height: widget.height * (i == 1 ? 1 : 0.86),
                    lean: const [-4.0, 0.0, 4.0][i % 3],
                    image: MemoryImage(shown.sprite),
                    cacheKey:
                        'home-${shown.figure.id.value}-${shown.sprite.length}',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One figure of home's decoration: it leans a little and waves once when tapped.
class _WavingFigure extends StatefulWidget {
  const _WavingFigure({
    super.key,
    required this.name,
    required this.height,
    required this.lean,
    required this.image,
    required this.cacheKey,
  });

  final String? name;
  final double height, lean;
  final ImageProvider image;
  final Object cacheKey;

  @override
  State<_WavingFigure> createState() => _WavingFigureState();
}

class _WavingFigureState extends State<_WavingFigure>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  void _tapped() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _wave.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      image: true,
      label: widget.name ?? l10n.homeFigure,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tapped,
        excludeFromSemantics: true,
        child: AnimatedBuilder(
          animation: _wave,
          builder: (context, child) => Transform.rotate(
            // two swings that die away, around the figure's feet
            angle: (widget.lean +
                    12 *
                        math.sin(_wave.value * 4 * math.pi) *
                        (1 - _wave.value)) *
                math.pi /
                180,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: widget.height * 1.1),
            child: CutOutFrame(
                image: widget.image,
                cacheKey: widget.cacheKey,
                height: widget.height),
          ),
        ),
      ),
    );
  }
}
