// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/balance_figures.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_changes.dart' show sameScreen;
import '../domain/stage_set_from_pictures_use_case.dart';

/// [screen]'s placed figures balanced ([balancePlacedFigures], plan figure-balancing): the
/// picture is its plate's rectangle (`drawings`' one contain rule; the whole stage for paper or a
/// gone plate), a figure's aspect its library figure's box (a gone one stays as it stands), and
/// a `huge` size class (read through [catalog]) may stand taller.
Future<List<PlacedFigure>> balanceScreen(StageScreen screen,
    Map<FigureId, Figure> figures, FigureCatalog catalog) async {
  final plate = switch (screen.base) {
    PlateScreenBase(:final plate) => figures[FigureId(plate.id)],
    PaperScreenBase() => null,
  };
  final huge = await StageSetFromPictures.hugeFigures(catalog, [
    for (final f in screen.figures)
      if (f.role == StageRole.actor) f
  ]);
  return balancePlacedFigures(
    screen.figures,
    plate == null
        ? (left: 0.0, top: 0.0, right: 1.0, bottom: 1.0)
        : containedInFlat(plate.box.width, plate.box.height),
    aspectOf: (p) => switch (figures[FigureId(p.figure.id)]) {
      final Figure f when f.box.width > 0 && f.box.height > 0 =>
        f.box.width / f.box.height,
      _ => null,
    },
    hugeOf: (p) => huge.contains(FigureId(p.figure.id)),
  );
}

/// "Balance sizes" in the stage set editor (plan figure-balancing): balances the open screen's
/// figures ([balanceScreen]) and hands them to [onBalanced] with the screen they were balanced
/// from; it applies them only while that screen is still the open one and unchanged and returns
/// their undo (null: not applied); a snack bar then offers "Undo". A screen that changed while
/// it worked (another scene opened, a figure moved) is left as it is. Disabled while it works
/// and for a screen without an actor whose library figure is there. Restyled with the editor by "Themes &
/// design" (plan 12).
class BalanceSizesButton extends StatefulWidget {
  const BalanceSizesButton(
      {super.key,
      required this.screen,
      required this.figures,
      required this.catalog,
      required this.onBalanced});

  final StageScreen screen;

  /// The library figures by id (boxes, the plate).
  final Map<FigureId, Figure> figures;

  /// Reads the figures' size classes.
  final FigureCatalog catalog;

  final VoidCallback? Function(StageScreen from, List<PlacedFigure> balanced)
      onBalanced;

  @override
  State<BalanceSizesButton> createState() => _BalanceSizesButtonState();
}

class _BalanceSizesButtonState extends State<BalanceSizesButton> {
  bool _busy = false;

  bool get _hasActor => widget.screen.figures.any((f) =>
      f.role == StageRole.actor &&
      widget.figures.containsKey(FigureId(f.figure.id)));

  Future<void> _balance() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final screen = widget.screen;
    setState(() => _busy = true);
    final List<PlacedFigure> balanced;
    try {
      balanced = await balanceScreen(screen, widget.figures, widget.catalog);
    } on Object {
      if (mounted) setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    // Changed while it worked: the balanced figures belong to a screen no longer open.
    if (!sameScreen(widget.screen, screen)) return;
    final same = [
      for (final (i, f) in screen.figures.indexed) identical(f, balanced[i])
    ].every((same) => same);
    messenger.hideCurrentSnackBar();
    if (same) {
      messenger.showSnackBar(SnackBar(
          key: const ValueKey('stageSetBalancedAlready'),
          content: Text(l10n.stageSetBalancedAlready)));
      return;
    }
    final undo = widget.onBalanced(screen, balanced);
    if (undo == null) return;
    messenger.showSnackBar(SnackBar(
      key: const ValueKey('stageSetBalanced'),
      content: Text(l10n.stageSetBalanced),
      action: SnackBarAction(
          key: const ValueKey('stageSetBalanceUndo'),
          label: l10n.editorUndo,
          onPressed: undo),
    ));
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        key: const ValueKey('stageSetBalance'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
        onPressed: _busy || !_hasActor ? null : _balance,
        icon: _busy
            ? const SizedBox.square(
                dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.balance),
        label: Text(AppLocalizations.of(context).stageSetBalance),
      );
}
