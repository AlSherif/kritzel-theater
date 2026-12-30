// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/made_together_link.dart';
import '../../../../core/widgets/used_in.dart';
import '../../library/library.dart';
import '../../ai_scan/ai_scan.dart';
import 'picture_page.dart';

/// A figure's page in the library (plan item-pages-and-links; the sheet it was until then),
/// built on [ItemPage]. What it is: its sprite and its fields ([FigureFields], shared with the
/// AI results: name, default role with "makes sounds" — the starting values when it is placed
/// in a stage set, ADR-0015 as amended; not for background plates —, orientation, size class,
/// what it is, description, the AI's tags, measured colours, each with the undo back to the
/// value before the AI while the drawing's scan record or the figure's assessment has one;
/// "Ask the AI again" at their end, plan ask-the-ai-again). What it belongs to: "From this
/// picture" (opens the picture's page) and "Used in" (each stage set and story opens its page
/// through `drawings`' door, ADR-0033), then the family's own tags. What you can do: "Not a
/// figure" ([onNotAFigure]; never for a background plate) above "Delete" ([onDelete]).
/// Writes happen at once; what the family sets here is theirs from then on (the AI never
/// overwrites it).
class FigureSheet extends ConsumerStatefulWidget {
  const FigureSheet({
    super.key,
    required this.figure,
    required this.suggestions,
    required this.onRename,
    required this.onTags,
    required this.onDefaultRole,
    this.onOrientation,
    this.onDescription,
    this.metadata,
    this.usedIn = const [],
    this.analysis,
    this.parts,
    this.assessment,
    this.onFindParts,
    this.onAskAgain,
    this.onNotAFigure,
    this.onDelete,
  });

  final Figure figure;

  /// Tags in use in the library.
  final List<TagCount> suggestions;

  /// Writes a new name (`''` clears it).
  final Future<void> Function(String name) onRename;

  /// Writes new tags and returns them as stored.
  final Future<List<String>> Function(List<String> tags) onTags;

  /// Writes a new default role and "makes sounds".
  final Future<void> Function(DefaultRole role, bool makesSounds) onDefaultRole;

  /// Writes a new orientation (null: no orientation row).
  final Future<void> Function(FigureOrientation orientation)? onOrientation;

  /// Writes a new description and returns it as stored (null: no description rows).
  final Future<FigureDescription> Function(FigureDescription description)?
      onDescription;

  /// The figure's metadata: its description (with its rows) and measured colours are shown once
  /// it completes; a failed read shows neither.
  final Future<FigureMetadata?>? metadata;

  /// Its drawing's scan record, for the undo (a failed read: no undo).
  final Future<StoredAnalysis?>? analysis;

  /// Its parts record, for the parts' undo (a failed read: no undo).
  final Future<StoredParts?>? parts;

  /// Its assessment record (plan ask-the-ai-again): the undo follows the newer of it and the
  /// scan record ([latestApplied]; a failed read: the scan record's).
  final Future<StoredAssessment?>? assessment;

  /// The stage sets and stories that use the figure (plan story-store), shown under "Used in".
  final List<ResourceUse> usedIn;

  /// "Find parts (AI)" for this figure (null: no button), see [FigureFields.onFindParts].
  final Future<StoredParts?> Function()? onFindParts;

  /// "Ask the AI again" about this figure (null: no button), see [FigureFields.onAskAgain].
  final Future<Reassessed?> Function()? onAskAgain;

  /// "Not a figure": puts the cut-out back into its picture (null: not offered).
  final VoidCallback? onNotAFigure;

  /// "Delete", behind the parent gate (null: not offered).
  final VoidCallback? onDelete;

  @override
  ConsumerState<FigureSheet> createState() => _FigureSheetState();
}

class _FigureSheetState extends ConsumerState<FigureSheet> {
  // Read once, not at every rebuild of the sheet (the keyboard resizes it). A failed metadata
  // read means no swatches and no description rows (an edit must not replace a description
  // it couldn't read, code review); a failed record read means no undo.
  late final Future<
      ({
        FigureMetadata? metadata,
        bool read,
        StoredAnalysis? analysis,
        StoredParts? parts,
        StoredAssessment? assessment
      })> _loaded = (
    (widget.metadata ?? Future<FigureMetadata?>.value())
        .then<(FigureMetadata?, bool)>((m) => (m, true),
            onError: (Object _) => (null, false)),
    (widget.analysis ?? Future<StoredAnalysis?>.value())
        .then<StoredAnalysis?>((a) => a, onError: (Object _) => null),
    (widget.parts ?? Future<StoredParts?>.value())
        .then<StoredParts?>((p) => p, onError: (Object _) => null),
    (widget.assessment ?? Future<StoredAssessment?>.value())
        .then<StoredAssessment?>((a) => a, onError: (Object _) => null),
  ).wait.then((r) => (
        metadata: r.$1.$1,
        read: r.$1.$2,
        analysis: r.$2,
        parts: r.$3,
        assessment: r.$4
      ));

  @override
  Widget build(BuildContext context) {
    final figure = widget.figure;
    final l10n = AppLocalizations.of(context);
    return KeyedSubtree(
      key: const ValueKey('figureSheet'),
      child: ItemPage(
        picture: FigureSprite(figure: figure.id),
        about: FutureBuilder(
          future: _loaded,
          builder: (context, snapshot) {
            final loaded = snapshot.data;
            final (metadata, analysis) = (loaded?.metadata, loaded?.analysis);
            return FigureFields(
              figure: figure,
              description: metadata?.description,
              applied: latestApplied(figure.id,
                  scan: analysis, assessment: loaded?.assessment),
              partsRecord: loaded?.parts,
              // Only once the stored description is known (the parts are written into it).
              onFindParts: loaded?.read ?? false ? widget.onFindParts : null,
              colours: metadata?.measured?.colours ?? const [],
              onRename: widget.onRename,
              onDefaultRole: widget.onDefaultRole,
              onOrientation: widget.onOrientation,
              // Only once the stored description is known (an edit writes the whole of it).
              onDescription:
                  loaded?.read ?? false ? widget.onDescription : null,
              // Once the records are read (the answer's undo follows them).
              onAskAgain: loaded == null ? null : widget.onAskAgain,
            );
          },
        ),
        belongsTo: [
          _FromPicture(figure.drawing),
          _UsedIn(widget.usedIn),
          _MadeTogether(figure.drawing),
          TagEditor(
            tags: figure.tags,
            suggestions: widget.suggestions,
            onChanged: widget.onTags,
          ),
        ],
        actions: [
          if (widget.onNotAFigure case final putBack? when !figure.isPlate)
            ActionSpec(
                key: const ValueKey('figureNotAFigure'),
                label: l10n.notAFigure,
                icon: KIcons.figureNotAFigure,
                rank: ActionRank.secondary,
                onPressed: putBack),
          if (widget.onDelete case final delete?)
            ActionSpec(
                key: const ValueKey('figureDelete'),
                label: l10n.delete,
                icon: KIcons.delete,
                rank: ActionRank.secondary,
                onPressed: delete),
        ],
      ),
    );
  }
}

/// "Made together" (plan made-together): the chain of the figure's picture, when the app
/// wired the door.
class _MadeTogether extends ConsumerWidget {
  const _MadeTogether(this.picture);

  final DrawingId picture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final together = ref.watch(drawingsMadeTogetherProvider);
    if (together == null) return const SizedBox.shrink();
    return MadeTogetherLink(
        onOpen: () => together(
            context, ResourceRef(ResourceKind.drawing, picture.value)));
  }
}

/// "From this picture": the figure's picture, which opens its page (through the door, so a
/// picture's page that is open below is returned to; directly while no door is wired).
class _FromPicture extends ConsumerWidget {
  const _FromPicture(this.picture);

  final DrawingId picture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final open = ref.watch(drawingsItemLinksProvider).open;
    return RelationRow(
      key: const ValueKey('figureFromPictureRow'),
      label: l10n.figureFromPicture,
      items: [
        LinkTile(
          key: const ValueKey('figureFromPicture'),
          title: l10n.figureFromPictureOpen,
          picture: PicturePreview(picture: picture),
          onOpen: () => open == null
              ? openPicture(context, picture)
              : open(context, ResourceRef(ResourceKind.drawing, picture.value)),
        ),
      ],
    );
  }
}

/// "Used in": the stage sets and stories that use the figure, each opening its page through
/// the door ([drawingsItemLinksProvider]), or that none does.
class _UsedIn extends ConsumerWidget {
  const _UsedIn(this.uses);

  final List<ResourceUse> uses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final links = ref.watch(drawingsItemLinksProvider);
    if (uses.isEmpty) {
      return Column(
        key: const ValueKey('figureUsedIn'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.figureUsedIn, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(l10n.figureUsedNowhere,
              key: const ValueKey('figureUsedNowhere'),
              style: theme.textTheme.bodyLarge),
        ],
      );
    }
    return RelationRow(
      key: const ValueKey('figureUsedIn'),
      label: l10n.figureUsedIn,
      items: [
        for (final use in uses) useTile(context, links, use, 'figureUse')
      ],
    );
  }
}

/// A user of a figure or a picture as a tile that opens its page (key
/// `<prefix>-<kind>-<id>`): its small picture from the door, its title beneath.
Widget useTile(BuildContext context, ItemLinks links, ResourceUse use,
        String prefix) =>
    LinkTile(
      key: ValueKey('$prefix-${use.user.kind.name}-${use.user.id}'),
      title: useName(AppLocalizations.of(context), use),
      picture: links.preview?.call(use.user, size: 72),
      placeholder: DrawnIcon(
          use.user.kind == ResourceKind.story
              ? KIcons.stories
              : KIcons.stageSets,
          size: 36),
      onOpen: switch (links.open) {
        final open? => () => open(context, use.user),
        null => null,
      },
    );
