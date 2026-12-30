// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import 'scan_screen.dart';

/// "What next?": where a scan ends (plan item-pages-and-links: a flow ends on what it made).
/// It shows the figures cut out of the scanned [drawings] and the pictures themselves, each
/// opening its page through `drawings`' door (ADR-0033), and offers what a family does next:
/// "Story in one tap" from the pictures (when the app wired [storyInOneTapProvider]; plan
/// one-tap-from-anywhere: the run skips the look and the cut the scan just did), "Make a stage
/// set" from the pictures (when the app wired [onMakeStageSet]), "Scan more"
/// (another scan in this screen's place) and "Done". A picture or figure deleted meanwhile
/// drops out when the screen is seen again.
class ScanWhatNextScreen extends ConsumerStatefulWidget {
  const ScanWhatNextScreen(
      {super.key, required this.drawings, this.onMakeStageSet});

  /// The pictures of the scan, in order.
  final List<DrawingId> drawings;

  /// Makes stage set drafts from the pictures (wired by the app).
  final MakeStageSetDrafts? onMakeStageSet;

  @override
  ConsumerState<ScanWhatNextScreen> createState() => _ScanWhatNextState();
}

typedef _Made = ({List<Drawing> pictures, List<Figure> figures});

/// How many pictures one tap takes (one screen each; the stage set's limit, which `stories`
/// checks again).
const maxOneTapPictures = 6;

class _ScanWhatNextState extends ConsumerState<ScanWhatNextScreen> {
  _Made? _made;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final library = ref.read(drawingLibraryProvider);
    final pictures = <Drawing>[];
    final figures = <Figure>[];
    for (final id in widget.drawings) {
      try {
        final drawing = await library.drawing(id);
        if (drawing == null) continue;
        pictures.add(drawing);
        figures.addAll(await library.figures(drawing: id));
      } on Object {
        // Unreadable: it shows in its tab, which says so.
      }
    }
    if (mounted) setState(() => _made = (pictures: pictures, figures: figures));
  }

  /// Opens [item]'s page and reads again afterwards (renamed, put back or deleted there).
  Future<void> _open(ResourceRef item) async {
    final open = ref.read(drawingsItemLinksProvider).open;
    if (open == null) return;
    await open(context, item);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final made = _made;
    final wired = ref.watch(drawingsItemLinksProvider).open != null;
    final make = widget.onMakeStageSet;
    final oneTap = ref.watch(storyInOneTapProvider);
    final showOneTap = oneTap != null &&
        made != null &&
        made.pictures.isNotEmpty &&
        made.pictures.length <= maxOneTapPictures;
    const big = Size(0, 56);
    return Scaffold(
      key: const ValueKey('scanWhatNext'),
      appBar: AppBar(title: Text(l10n.whatNextTitle)),
      body: SafeArea(
        child: made == null
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      Text(l10n.whatNextFigures(made.figures.length),
                          key: const ValueKey('whatNextFigures'),
                          style: theme.textTheme.titleMedium),
                      const SizedBox(height: 12),
                      Wrap(spacing: 12, runSpacing: 12, children: [
                        for (final figure in made.figures)
                          SizedBox(
                            width: 104,
                            height: 128,
                            child: LinkTile(
                              key:
                                  ValueKey('whatNextFigure-${figure.id.value}'),
                              title: figure.name ?? l10n.whatNextFigureUnnamed,
                              picture: FigureSprite(figure: figure.id),
                              onOpen: wired
                                  ? () => _open(ResourceRef(
                                      ResourceKind.figure, figure.id.value))
                                  : null,
                            ),
                          ),
                      ]),
                      if (made.pictures.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(l10n.whatNextPictures(made.pictures.length),
                            style: theme.textTheme.titleMedium),
                        const SizedBox(height: 12),
                        Wrap(spacing: 12, runSpacing: 12, children: [
                          for (final picture in made.pictures)
                            SizedBox(
                              width: 104,
                              height: 128,
                              child: LinkTile(
                                key: ValueKey(
                                    'whatNextPicture-${picture.id.value}'),
                                title: l10n.pictureOfDay(
                                    MaterialLocalizations.of(context)
                                        .formatMediumDate(
                                            picture.createdAt.toLocal())),
                                picture: DrawingThumbnail(drawing: picture),
                                onOpen: wired
                                    ? () => _open(ResourceRef(
                                        ResourceKind.drawing, picture.id.value))
                                    : null,
                              ),
                            ),
                        ]),
                      ],
                      const SizedBox(height: 32),
                      if (oneTap != null && showOneTap) ...[
                        FilledButton.icon(
                          key: const ValueKey('whatNextStoryInOneTap'),
                          style: FilledButton.styleFrom(minimumSize: big),
                          // In this screen's place: the scan is done, the story's review
                          // (or the run's rows) is where the family goes on.
                          onPressed: () => oneTap(
                              context, [for (final p in made.pictures) p.id]),
                          icon: const Icon(Icons.auto_stories),
                          label: Text(l10n.storyInOneTap),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (make != null && made.pictures.isNotEmpty) ...[
                        () {
                          void onPressed() => make(
                              context, [for (final p in made.pictures) p.id],
                              onePerPhoto: false);
                          const key = ValueKey('whatNextMakeStageSet');
                          const icon = Icon(Icons.theaters);
                          final label = Text(l10n.whatNextMakeStageSet);
                          // One filled button leads the screen.
                          return showOneTap
                              ? OutlinedButton.icon(
                                  key: key,
                                  style: OutlinedButton.styleFrom(
                                      minimumSize: big),
                                  onPressed: onPressed,
                                  icon: icon,
                                  label: label)
                              : FilledButton.icon(
                                  key: key,
                                  style:
                                      FilledButton.styleFrom(minimumSize: big),
                                  onPressed: onPressed,
                                  icon: icon,
                                  label: label);
                        }(),
                        const SizedBox(height: 12),
                      ],
                      OutlinedButton.icon(
                        key: const ValueKey('whatNextScanMore'),
                        style: OutlinedButton.styleFrom(minimumSize: big),
                        onPressed: () => Navigator.of(context).pushReplacement(
                            MaterialPageRoute<void>(
                                builder: (_) => ScanScreen(
                                    onMakeStageSet: widget.onMakeStageSet))),
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: Text(l10n.whatNextScanMore),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const ValueKey('whatNextDone'),
                        style: OutlinedButton.styleFrom(minimumSize: big),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.check),
                        label: Text(l10n.scanDone),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
