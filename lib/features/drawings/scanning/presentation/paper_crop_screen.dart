// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/paper_corners.dart';
import 'corner_editor.dart';
import 'find_figures_step.dart' show findFiguresButtonStyle;

/// The scan's crop step for one photo whose paper wasn't found (plan one-tap-story): the
/// photo with the guessed corners as handles ([CornerEditor]), "Reset", "Turn", "Skip" and
/// "Save", as in the scan flow. Completes with the family's corners, or null when skipped or
/// left. [progress] ("Picture 2 of 3") is the title when given.
Future<PaperCorners?> askPaperCorners(
        BuildContext context, PaperDetection detection, {String? progress}) =>
    Navigator.of(context).push<PaperCorners>(MaterialPageRoute(
        builder: (_) =>
            _PaperCropScreen(detection: detection, progress: progress)));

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
    final editor = Padding(
      padding: const EdgeInsets.all(cornerHandleSize / 2),
      child: CornerEditor(
        key: const ValueKey('cropCornerEditor'),
        preview: detection.preview,
        photoWidth: detection.width,
        photoHeight: detection.height,
        corners: _corners,
        onChanged: (c) => setState(() => _corners = c),
      ),
    );
    final buttons = <Widget>[
      OutlinedButton.icon(
        key: const ValueKey('scanReset'),
        onPressed: () => setState(() => _corners = detection.corners),
        icon: const Icon(Icons.restart_alt),
        label: Text(l10n.scanReset),
        style: findFiguresButtonStyle,
      ),
      OutlinedButton.icon(
        key: const ValueKey('scanRotate'),
        onPressed: () =>
            setState(() => _corners = _corners.rotatedCounterClockwise()),
        icon: const Icon(Icons.rotate_90_degrees_cw),
        label: Text(l10n.scanRotate),
        style: findFiguresButtonStyle,
      ),
      OutlinedButton.icon(
        key: const ValueKey('scanSkip'),
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.skip_next),
        label: Text(l10n.scanSkip),
        style: findFiguresButtonStyle,
      ),
      FilledButton.icon(
        key: const ValueKey('scanSave'),
        onPressed: () => Navigator.of(context).pop(_corners),
        icon: const Icon(Icons.check),
        label: Text(l10n.scanSave),
        style: findFiguresButtonStyle,
      ),
    ];
    final hint = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(l10n.scanAdjustHint, textAlign: TextAlign.center),
    );
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.progress ?? l10n.scanDrawing),
          actions: [ScreenHint(id: 'scan.adjust', text: l10n.hintScanAdjust)]),
      body: SafeArea(
        child: CropStepLayout(hint: hint, editor: editor, buttons: buttons),
      ),
    );
  }
}

/// The crop step's layout, the same in the scan and for one photo: the hint and the corner
/// editor, with the buttons beside them in landscape and below them in portrait.
class CropStepLayout extends StatelessWidget {
  const CropStepLayout(
      {super.key,
      required this.hint,
      required this.editor,
      required this.buttons});

  final Widget hint;
  final Widget editor;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth > constraints.maxHeight * 1.2) {
        return Row(children: [
          Expanded(child: Column(children: [hint, Expanded(child: editor)])),
          SizedBox(
            width: 220,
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
        hint,
        Expanded(child: editor),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: buttons,
          ),
        ),
      ]);
    });
  }
}
