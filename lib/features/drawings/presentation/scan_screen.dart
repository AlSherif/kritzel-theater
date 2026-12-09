// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/drawing.dart';
import '../domain/paper_corners.dart';
import '../domain/scan_ports.dart';
import 'corner_editor.dart';
import 'drawings_providers.dart';
import 'drawing_thumbnail.dart';
import 'review_screen.dart';

enum _Phase { choose, working, adjust, summary }

/// The scan flow: take a photo or pick several, then one crop step per photo (drag the corners,
/// turn, skip or save), and at the end the drawings saved in this session. Only the cropped,
/// straightened drawing is stored; every picked photo is discarded once its step is done (also
/// when the screen closes early).
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  _Phase _phase = _Phase.choose;
  String? _working;
  List<PickedPhoto> _queue = const [];
  int _index = 0;
  Uint8List? _photo;
  PaperDetection? _detection;
  PaperCorners? _corners;
  final List<Drawing> _saved = [];
  bool _unreadable = false;

  @override
  void dispose() {
    for (final photo in _queue.skip(_index)) {
      photo.discard();
    }
    super.dispose();
  }

  Future<void> _takePhoto() async {
    final photo = await ref.read(photoSourceProvider).takePhoto();
    if (photo != null) await _start([photo]);
  }

  Future<void> _pickPhotos() async {
    final photos = await ref.read(photoSourceProvider).pickPhotos();
    if (photos.isNotEmpty) await _start(photos);
  }

  Future<void> _start(List<PickedPhoto> photos) async {
    if (!mounted) {
      for (final photo in photos) {
        await photo.discard();
      }
      return;
    }
    _queue = photos;
    _index = 0;
    _unreadable = false;
    await _load();
  }

  /// Reads the current photo and finds its paper, or ends the session after the last one. A
  /// photo that can't be read or analysed is discarded and noted; the next one follows.
  Future<void> _load() async {
    if (!mounted) return;
    if (_index >= _queue.length) {
      setState(() {
        _phase = _Phase.summary;
        _photo = null;
        _detection = null;
      });
      return;
    }
    setState(() {
      _phase = _Phase.working;
      _working = AppLocalizations.of(context).scanFinding;
    });
    final photo = _queue[_index];
    try {
      final bytes = await photo.readBytes();
      final detection = await ref.read(paperScannerProvider).findPaper(bytes);
      if (!mounted) return;
      setState(() {
        _photo = bytes;
        _detection = detection;
        _corners = detection.corners;
        _phase = _Phase.adjust;
      });
    } on Object {
      // Unreadable or undecodable (also when the screen closed and the file is gone). No
      // details are logged: they could describe the family's photo.
      await photo.discard();
      _unreadable = true;
      _index++;
      await _load();
    }
  }

  /// Leaves the crop step at once (so a second tap does nothing), discards the photo and goes on.
  Future<void> _next() async {
    final photo = _queue[_index];
    _unreadable = false;
    _index++;
    await photo.discard();
    await _load();
  }

  Future<void> _skip() async {
    if (_phase != _Phase.adjust) return;
    setState(() => _phase = _Phase.working);
    await _next();
  }

  Future<void> _save() async {
    final photo = _photo, corners = _corners;
    if (_phase != _Phase.adjust || photo == null || corners == null) return;
    setState(() {
      _phase = _Phase.working;
      _working = AppLocalizations.of(context).scanSaving;
    });
    try {
      final jpeg =
          await ref.read(paperScannerProvider).straighten(photo, corners);
      // Closed meanwhile: the family left the flow, so nothing is saved.
      if (!mounted) return;
      final drawing = await ref.read(drawingLibraryProvider).addDrawing(jpeg);
      _saved.add(drawing);
    } on Object {
      // Back to the crop step; the family can try again or skip. Nothing is logged (no images).
      if (mounted) setState(() => _phase = _Phase.adjust);
      return;
    }
    await _next();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = _phase == _Phase.adjust && _queue.length > 1
        ? l10n.scanStep(_index + 1, _queue.length)
        : l10n.scanDrawing;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: switch (_phase) {
          _Phase.choose => _choose(l10n),
          _Phase.working => _workingView(),
          _Phase.adjust => _adjust(l10n),
          _Phase.summary => _summary(l10n),
        },
      ),
    );
  }

  Widget _choose(AppLocalizations l10n) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.scanIntro,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 32),
              _BigButton(
                key: const ValueKey('scanTakePhoto'),
                icon: Icons.photo_camera,
                label: l10n.scanTakePhoto,
                onPressed: _takePhoto,
              ),
              const SizedBox(height: 16),
              _BigButton(
                key: const ValueKey('scanPickPhotos'),
                icon: Icons.photo_library,
                label: l10n.scanPickPhotos,
                onPressed: _pickPhotos,
                tonal: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _workingView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(_working ?? ''),
        ],
      ),
    );
  }

  Widget _adjust(AppLocalizations l10n) {
    final detection = _detection!;
    final editor = Padding(
      padding: const EdgeInsets.all(cornerHandleSize / 2),
      child: CornerEditor(
        key: ValueKey('cornerEditor$_index'),
        preview: detection.preview,
        photoWidth: detection.width,
        photoHeight: detection.height,
        corners: _corners!,
        onChanged: (corners) => setState(() => _corners = corners),
      ),
    );
    final buttons = <Widget>[
      OutlinedButton.icon(
        key: const ValueKey('scanReset'),
        onPressed: () => setState(() => _corners = detection.corners),
        icon: const Icon(Icons.restart_alt),
        label: Text(l10n.scanReset),
        style: _buttonStyle,
      ),
      OutlinedButton.icon(
        key: const ValueKey('scanRotate'),
        onPressed: () =>
            setState(() => _corners = _corners!.rotatedCounterClockwise()),
        icon: const Icon(Icons.rotate_90_degrees_cw),
        label: Text(l10n.scanRotate),
        style: _buttonStyle,
      ),
      OutlinedButton.icon(
        key: const ValueKey('scanSkip'),
        onPressed: _skip,
        icon: const Icon(Icons.skip_next),
        label: Text(l10n.scanSkip),
        style: _buttonStyle,
      ),
      FilledButton.icon(
        key: const ValueKey('scanSave'),
        onPressed: _save,
        icon: const Icon(Icons.check),
        label: Text(l10n.scanSave),
        style: _buttonStyle,
      ),
    ];
    final hint = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(
        _unreadable
            ? '${l10n.scanUnreadable} ${l10n.scanAdjustHint}'
            : l10n.scanAdjustHint,
        textAlign: TextAlign.center,
      ),
    );
    return LayoutBuilder(builder: (context, constraints) {
      final landscape = constraints.maxWidth > constraints.maxHeight * 1.2;
      if (landscape) {
        return Row(
          children: [
            Expanded(
              child: Column(children: [hint, Expanded(child: editor)]),
            ),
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
          ],
        );
      }
      return Column(
        children: [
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
        ],
      );
    });
  }

  Widget _summary(AppLocalizations l10n) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.scanSaved(_saved.length),
                key: const ValueKey('scanSummary'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall),
            if (_unreadable) ...[
              const SizedBox(height: 8),
              Text(l10n.scanUnreadable, textAlign: TextAlign.center),
            ],
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                for (final drawing in _saved)
                  SizedBox.square(
                      dimension: 120,
                      child: DrawingThumbnail(drawing: drawing)),
              ],
            ),
            const SizedBox(height: 32),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('scanMore'),
                  onPressed: () => setState(() {
                    _phase = _Phase.choose;
                    _unreadable = false;
                  }),
                  icon: const Icon(Icons.add_a_photo),
                  label: Text(l10n.scanMore),
                  style: _buttonStyle,
                ),
                if (_saved.isEmpty)
                  FilledButton.icon(
                    key: const ValueKey('scanDone'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.check),
                    label: Text(l10n.scanDone),
                    style: _buttonStyle,
                  )
                else ...[
                  OutlinedButton.icon(
                    key: const ValueKey('scanDone'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.check),
                    label: Text(l10n.scanDone),
                    style: _buttonStyle,
                  ),
                  // The scan session goes on into the figure review, one drawing after another.
                  FilledButton.icon(
                    key: const ValueKey('scanReviewFigures'),
                    onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                            builder: (_) =>
                                FigureReviewScreen(drawings: List.of(_saved)))),
                    icon: const Icon(Icons.auto_fix_high),
                    label: Text(l10n.scanReviewFigures),
                    style: _buttonStyle,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

final _buttonStyle = ButtonStyle(
  minimumSize: WidgetStateProperty.all(const Size(120, 56)),
  padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 20)),
);

class _BigButton extends StatelessWidget {
  const _BigButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tonal = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool tonal;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      minimumSize: const Size(280, 72),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      textStyle: Theme.of(context).textTheme.titleLarge,
    );
    final iconWidget = Icon(icon, size: 36);
    return tonal
        ? FilledButton.tonalIcon(
            onPressed: onPressed,
            icon: iconWidget,
            label: Text(label),
            style: style)
        : FilledButton.icon(
            onPressed: onPressed,
            icon: iconWidget,
            label: Text(label),
            style: style);
  }
}
