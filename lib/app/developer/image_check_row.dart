// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_localizations.dart';
import '../../features/drawings/drawings.dart'
    show
        CheckPictures,
        PictureChecker,
        PictureFinding,
        PictureToCheck,
        ShareWay,
        figureCatalogProvider,
        pictureCheckersProvider,
        sharePicturesAfterCheck;

/// The developer screen's "Image check" (developer builds only; plan image-check, Decision 11):
/// checks every figure sprite and plate of the library with the app's own checkers and shows
/// how many were flagged and not checked and how long it took; two buttons open the export's
/// warning and the upload's block with the first picture as a stand-in. Nothing is stored,
/// logged or sent: the counts are shown and forgotten.
class ImageCheckRow extends ConsumerStatefulWidget {
  const ImageCheckRow({super.key});

  @override
  ConsumerState<ImageCheckRow> createState() => _ImageCheckRowState();
}

class _ImageCheckRowState extends ConsumerState<ImageCheckRow> {
  var _running = false;
  String? _result;

  /// The library's figure sprites and plates, read through its catalog.
  Future<List<PictureToCheck>> _pictures({int? limit}) async {
    final catalog = ref.read(figureCatalogProvider);
    final out = <PictureToCheck>[];
    for (final figure in await catalog.figures(withPlates: true)) {
      final bytes = await catalog.spriteBytes(figure.id);
      if (bytes == null) continue;
      out.add(PictureToCheck(figure.id.value, bytes));
      if (limit != null && out.length >= limit) break;
    }
    return out;
  }

  Future<void> _check() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _running = true);
    String result;
    try {
      final pictures = await _pictures();
      if (pictures.isEmpty) {
        result = l10n.developerImageCheckEmpty;
      } else {
        final watch = Stopwatch()..start();
        final (flagged, notChecked) = await _count(
            ref.read(pictureCheckersProvider),
            [for (final p in pictures) p.bytes]);
        watch.stop();
        result = l10n.developerImageCheckResult(pictures.length, flagged,
            notChecked, (watch.elapsedMilliseconds / 1000).toStringAsFixed(1));
      }
    } on Object catch (error) {
      result = '${error.runtimeType}';
    }
    if (!mounted) return;
    setState(() {
      _running = false;
      _result = result;
    });
  }

  Future<void> _show(ShareWay way) async {
    final first = await _pictures(limit: 1);
    if (!mounted) return;
    if (first.isEmpty) {
      setState(() =>
          _result = AppLocalizations.of(context).developerImageCheckEmpty);
      return;
    }
    await sharePicturesAfterCheck(context, ref,
        pictures: first,
        way: way,
        check: CheckPictures(const [_FlagsEverything()]));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.developerImageCheck, style: textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(l10n.developerImageCheckHow, style: textTheme.bodyLarge),
        const SizedBox(height: 16),
        FilledButton.tonalIcon(
          key: const ValueKey('developerImageCheckRun'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
          icon: _running
              ? const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 3))
              : const Icon(Icons.image_search),
          label: Text(l10n.developerImageCheckRun),
          onPressed: _running ? null : _check,
        ),
        if (_result case final result?) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(result,
                  key: const ValueKey('developerImageCheckResult'),
                  style: textTheme.titleMedium),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            OutlinedButton(
              key: const ValueKey('developerImageCheckExport'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 56)),
              onPressed: () => _show(ShareWay.export),
              child: Text(l10n.developerImageCheckExport),
            ),
            OutlinedButton(
              key: const ValueKey('developerImageCheckUpload'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 56)),
              onPressed: () => _show(ShareWay.upload),
              child: Text(l10n.developerImageCheckUpload),
            ),
          ],
        ),
      ],
    );
  }
}

/// The pictures flagged by any available checker and those no available checker checked.
Future<(int flagged, int notChecked)> _count(
    List<PictureChecker> checkers, List<Uint8List> pictures) async {
  final flagged = List.filled(pictures.length, false);
  final checked = List.filled(pictures.length, false);
  for (final checker in checkers) {
    if (!await checker.available()) continue;
    final findings = await checker.check(pictures);
    for (final (i, finding) in findings.indexed) {
      if (finding != PictureFinding.notChecked) checked[i] = true;
      if (finding == PictureFinding.flagged) flagged[i] = true;
    }
  }
  return (
    flagged.where((f) => f).length,
    [for (var i = 0; i < pictures.length; i++) i]
        .where((i) => !checked[i] && !flagged[i])
        .length,
  );
}

/// The stand-in that flags every picture, so the warning and the block can be seen without an
/// explicit picture.
final class _FlagsEverything implements PictureChecker {
  const _FlagsEverything();

  @override
  Future<bool> available() async => true;

  @override
  Future<List<PictureFinding>> check(List<Uint8List> pictures,
          {bool Function()? cancelled,
          void Function(int done)? onProgress}) async =>
      [for (final _ in pictures) PictureFinding.flagged];
}
