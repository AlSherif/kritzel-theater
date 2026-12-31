// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/paper_corners.dart';
import 'corner_editor.dart';

/// The scan's crop step for one photo whose paper wasn't found (plan one-tap-story): the
/// photo with the guessed corners as handles ([CornerEditor]), "Reset", "Turn", "Skip" and
/// "Save", as in the scan flow. Completes with the family's corners, or null when skipped or
/// left. [progress] ("Picture 2 of 3") is the title when given.
Future<PaperCorners?> askPaperCorners(
        BuildContext context, PaperDetection detection, {String? progress}) =>
    Navigator.of(context).push<PaperCorners>(themedRoute(
        (_) => _PaperCropScreen(detection: detection, progress: progress)));

class _PaperCropScreen extends StatefulWidget {
  const _PaperCropScreen({required this.detection, this.progress});

  final PaperDetection detection;
  final String? progress;

  @override
  State<_PaperCropScreen> createState() => _PaperCropScreenState();
}

class _PaperCropScreenState extends State<_PaperCropScreen> {
  late PaperCorners _corners = widget.detection.corners;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final detection = widget.detection;
    final editor = CornerEditor(
      key: const ValueKey('cropCornerEditor'),
      preview: detection.preview,
      photoWidth: detection.width,
      photoHeight: detection.height,
      corners: _corners,
      onChanged: (c) => setState(() => _corners = c),
    );
    return PaperScreen(
      // The step's own title, never the flow's (usability U7).
      title: widget.progress ?? l10n.scanAdjustTitle,
      screenId: 'paperCrop',
      pictures: true,
      note: l10n.scanAdjustHint,
      actions: [ScreenHint(id: 'scan.adjust', text: l10n.hintScanAdjust)],
      body: CropStepLayout(
        editor: editor,
        buttons: cropStepButtons(l10n,
            onReset: () => setState(() => _corners = detection.corners),
            onTurn: () =>
                setState(() => _corners = _corners.rotatedCounterClockwise()),
            onSkip: () => Navigator.of(context).pop(),
            onSave: () => Navigator.of(context).pop(_corners)),
      ),
    );
  }
}

/// The crop step's four actions, the same in the scan and for one photo: "Reset", "Turn" and
/// "Skip" as secondary actions, "Save" as the step's primary one.
List<Widget> cropStepButtons(AppLocalizations l10n,
        {required VoidCallback onReset,
        required VoidCallback onTurn,
        required VoidCallback onSkip,
        required VoidCallback onSave}) =>
    [
      KritzelButton(
        key: const ValueKey('scanReset'),
        onPressed: onReset,
        icon: KIcons.startOver,
        label: l10n.scanReset,
        rank: ActionRank.secondary,
      ),
      KritzelButton(
        key: const ValueKey('scanRotate'),
        onPressed: onTurn,
        icon: KIcons.scanTurn,
        label: l10n.scanRotate,
        rank: ActionRank.secondary,
      ),
      KritzelButton(
        key: const ValueKey('scanSkip'),
        onPressed: onSkip,
        icon: KIcons.skip,
        label: l10n.scanSkip,
        rank: ActionRank.secondary,
      ),
      KritzelButton(
        key: const ValueKey('scanSave'),
        onPressed: onSave,
        icon: KIcons.done,
        label: l10n.scanSave,
      ),
    ];

/// The crop step's layout, the same in the scan and for one photo: the corner editor, with
/// the buttons beside it in landscape and below it in portrait. The step's instruction is the
/// screen's paper note, above this layout, so nothing of the editor ever lies under it.
class CropStepLayout extends StatelessWidget {
  const CropStepLayout(
      {super.key, required this.editor, required this.buttons});

  final Widget editor;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final k = componentScaleOf(context);
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth > constraints.maxHeight * 1.2) {
        return Row(children: [
          Expanded(child: editor),
          SizedBox(
            width: math.min(240 * k, constraints.maxWidth * 0.36),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final button in buttons.reversed) ...[
                    button,
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        ]);
      }
      return Column(children: [
        Expanded(child: editor),
        // The picture keeps most of the height: with very large text the actions scroll.
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.42),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: buttons,
            ),
          ),
        ),
      ]);
    });
  }
}
