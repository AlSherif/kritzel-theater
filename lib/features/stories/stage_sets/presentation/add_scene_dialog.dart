// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_from_pictures_use_case.dart' show PlateChoice;
import 'background_figures.dart';
import 'stage_set_from_image_screen.dart';
import 'stage_set_path.dart' show DirectionButton;
import 'stage_sets_providers.dart';

/// What the "Add scene" dialog chose: a new scene reached by a way [toward] a side.
sealed class NewScene {
  const NewScene(this.toward);

  final ScreenDirection toward;
}

/// On the current scene's background.
final class SameBackground extends NewScene {
  const SameBackground(super.toward);
}

/// On [figure] (a plate or any other figure).
final class FigureBackground extends NewScene {
  const FigureBackground(super.toward, this.figure);

  final Figure figure;
}

/// On the plate chosen in "stage set from an image", with its taken-out parts placed.
final class FromImage extends NewScene {
  const FromImage(super.toward, this.choice);

  final PlateChoice choice;
}

/// "Add scene" (plan add-scene-dialog, owner 2026-12-14): which way the new scene lies (left or
/// right, right first), then where its background comes from: the current scene's ("Same
/// background", added at once), a figure ([BackgroundFigures], filtered by default role) or an
/// image, which opens the same [StageSetFromImageScreen] as the image's "Make a stage set".
/// Full screen on a phone, at most 720 wide on a tablet. Null if closed.
Future<NewScene?> showAddSceneDialog(
  BuildContext context, {
  required List<Figure> figures,
  required List<Drawing> drawings,
}) =>
    showPaperDialog<NewScene>(
      context,
      builder: (context) =>
          _AddSceneDialog(figures: figures, drawings: drawings),
    );

enum _Source { figure, image }

class _AddSceneDialog extends StatefulWidget {
  const _AddSceneDialog({required this.figures, required this.drawings});

  final List<Figure> figures;
  final List<Drawing> drawings;

  @override
  State<_AddSceneDialog> createState() => _AddSceneDialogState();
}

class _AddSceneDialogState extends State<_AddSceneDialog> {
  ScreenDirection _toward = ScreenDirection.right;
  _Source? _source;
  bool _choosing = false;

  Future<void> _fromImage(Drawing drawing) async {
    if (_choosing) return;
    final navigator = Navigator.of(context);
    final tidier = ProviderScope.containerOf(context, listen: false)
        .read(plateTidierProvider);
    setState(() => _choosing = true);
    final choice = await navigator.push<PlateChoice>(
        themedRoute((_) => StageSetFromImageScreen(drawing: drawing.id)));
    if (!mounted) {
      // Nobody takes the plate any more.
      if (choice != null && choice.plate.plate is ChosenRemoved) {
        await tidier.deleteUnused([choice.plate.id.value]);
      }
      return;
    }
    setState(() => _choosing = false);
    // Back on that screen returns here.
    if (choice != null) navigator.pop<NewScene>(FromImage(_toward, choice));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final phone = MediaQuery.sizeOf(context).shortestSide < 600;
    final images = scannedDrawings(widget.drawings);

    Widget sourceTile(String key, IconId icon, String label, VoidCallback on,
            {bool selected = false}) =>
        SizedBox(
          width: 150,
          child: LookChoiceTile(
            key: ValueKey(key),
            icon: icon,
            label: label,
            selected: selected,
            compact: false,
            onPressed: on,
          ),
        );

    final content = ListView(
      padding: const EdgeInsets.all(16),
      children: [
        WrittenText(l10n.stageSetAddScreenWhere, size: WrittenSize.small),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final direction in StageSetLimits.wayDirections)
            DirectionButton(
              key: ValueKey(direction == ScreenDirection.left
                  ? 'addSceneLeft'
                  : direction == ScreenDirection.right
                      ? 'addSceneRight'
                      : 'addScene-${direction.name}'),
              direction: direction,
              selected: _toward == direction,
              onPressed: () => setState(() => _toward = direction),
            ),
        ]),
        const SizedBox(height: 16),
        WrittenText(l10n.addSceneBackground, size: WrittenSize.small),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          sourceTile(
              'addSceneSame',
              KIcons.duplicate,
              l10n.addSceneSame,
              () =>
                  Navigator.of(context).pop<NewScene>(SameBackground(_toward))),
          sourceTile('addSceneFigure', KIcons.figures, l10n.addSceneFigure,
              () => setState(() => _source = _Source.figure),
              selected: _source == _Source.figure),
          sourceTile('addSceneImage', KIcons.pictures, l10n.addSceneImage,
              () => setState(() => _source = _Source.image),
              selected: _source == _Source.image),
        ]),
        const SizedBox(height: 16),
        switch (_source) {
          null => const SizedBox.shrink(),
          _Source.figure => widget.figures.isEmpty
              ? Text(l10n.stageSetNoFigures,
                  key: const ValueKey('addSceneNoFigures'))
              : BackgroundFigures(
                  keyPrefix: 'addSceneFigure',
                  wrap: true,
                  figures: widget.figures,
                  onChoose: (figure) => Navigator.of(context)
                      .pop<NewScene>(FigureBackground(_toward, figure)),
                ),
          _Source.image => images.isEmpty
              ? Text(l10n.libraryNoImages,
                  key: const ValueKey('addSceneNoImages'))
              : Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final drawing in images)
                    SizedBox.square(
                      dimension: 120,
                      child: PaperCard(
                        key: ValueKey('addSceneImage-${drawing.id.value}'),
                        onTap: _choosing ? null : () => _fromImage(drawing),
                        child: DrawingThumbnail(drawing: drawing),
                      ),
                    ),
                ]),
        },
      ],
    );
    final body = Column(
      key: const ValueKey('addSceneDialog'),
      mainAxisSize: MainAxisSize.min,
      children: [
        ScreenHeading(
          l10n.stageSetAddScreen,
          // a dialog: closed by its own mark, no back mark
          leading: const SizedBox(width: 8),
          actions: [
            IconAction(
              key: const ValueKey('addSceneClose'),
              icon: KIcons.close,
              label: l10n.cancel,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        Flexible(child: content),
      ],
    );
    if (phone) {
      return Dialog.fullscreen(
          backgroundColor: Colors.transparent,
          child: PaperGround(child: SafeArea(child: body)));
    }
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: KritzelThemeScope.of(context).shapes.surface(SurfaceKind.dialog,
            Material(type: MaterialType.transparency, child: body)),
      ),
    );
  }
}
