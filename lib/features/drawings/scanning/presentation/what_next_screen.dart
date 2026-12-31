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
    final k = componentScaleOf(context);
    final tile = Size(104 * k, 128 * k);
    // What a family does next: tiles with the look's drawn icons (plan design-scan), one grid
    // of equal tiles, the story first.
    final next = <Widget>[
      if (oneTap != null && showOneTap)
        DrawnTile(
          key: const ValueKey('whatNextStoryInOneTap'),
          icon: KIcons.storyCreate,
          label: l10n.storyInOneTap,
          // In this screen's place: the scan is done, the story's review (or the run's
          // rows) is where the family goes on.
          onTap: () => oneTap(context, [for (final p in made.pictures) p.id]),
        ),
      if (make != null && made != null && made.pictures.isNotEmpty)
        DrawnTile(
          key: const ValueKey('whatNextMakeStageSet'),
          icon: KIcons.stageSets,
          label: l10n.whatNextMakeStageSet,
          onTap: () => make(context, [for (final p in made.pictures) p.id],
              onePerPhoto: false),
        ),
      DrawnTile(
        key: const ValueKey('whatNextScanMore'),
        icon: KIcons.scanMore,
        label: l10n.whatNextScanMore,
        onTap: () => Navigator.of(context).pushReplacement(themedRoute<void>(
            (_) => ScanScreen(onMakeStageSet: widget.onMakeStageSet))),
      ),
      DrawnTile(
        key: const ValueKey('whatNextDone'),
        icon: KIcons.done,
        label: l10n.scanDone,
        onTap: () => Navigator.of(context).pop(),
      ),
    ];
    return PaperScreen(
      key: const ValueKey('scanWhatNext'),
      title: l10n.whatNextTitle,
      screenId: 'scanWhatNext',
      pictures: true,
      body: made == null
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 720 * k),
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text(l10n.whatNextFigures(made.figures.length),
                        key: const ValueKey('whatNextFigures'),
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      for (final figure in made.figures)
                        SizedBox.fromSize(
                          size: tile,
                          child: LinkTile(
                            key: ValueKey('whatNextFigure-${figure.id.value}'),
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
                          SizedBox.fromSize(
                            size: tile,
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
                    Wrap(
                      key: const ValueKey('whatNextActions'),
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final action in next)
                          SizedBox(
                              width: 148 * k, height: 132 * k, child: action),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
