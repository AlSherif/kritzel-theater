// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import '../../ai_scan/ai_scan.dart';

/// A figure's sheet in the library: its sprite, its fields ([FigureFields], shared with the AI
/// results: name, default role with "makes sounds" — the starting values when it is placed in a
/// stage set, ADR-0015 as amended; not for background plates —, orientation, size class, what
/// it is, description, the AI's tags, measured colours, each with the undo back to the value
/// before the AI while the drawing's scan record or the figure's assessment has one; "Ask the AI
/// again" at their end, plan ask-the-ai-again), where it is used (stage sets and stories), then
/// the family's own tags. Writes
/// happen at once; what the family sets here is theirs from then on (the AI never overwrites
/// it).
class FigureSheet extends StatefulWidget {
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

  @override
  State<FigureSheet> createState() => _FigureSheetState();
}

class _FigureSheetState extends State<FigureSheet> {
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
    return SingleChildScrollView(
      key: const ValueKey('figureSheet'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 160, child: FigureSprite(figure: figure.id)),
          const SizedBox(height: 4),
          FutureBuilder(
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
          const SizedBox(height: 16),
          _UsedIn(widget.usedIn),
          const SizedBox(height: 16),
          TagEditor(
            tags: figure.tags,
            suggestions: widget.suggestions,
            onChanged: widget.onTags,
          ),
        ],
      ),
    );
  }
}

/// "Used in": the stage sets and stories that use the figure, or that none does.
class _UsedIn extends StatelessWidget {
  const _UsedIn(this.uses);

  final List<ResourceUse> uses;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      key: const ValueKey('figureUsedIn'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.figureUsedIn, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (uses.isEmpty)
          Text(l10n.figureUsedNowhere,
              key: const ValueKey('figureUsedNowhere'),
              style: theme.textTheme.bodyLarge)
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final use in uses)
                Chip(
                  key: ValueKey(
                      'figureUse-${use.user.kind.name}-${use.user.id}'),
                  avatar: Icon(use.user.kind == ResourceKind.story
                      ? Icons.auto_stories
                      : Icons.landscape),
                  label: Text(useName(l10n, use)),
                ),
            ],
          ),
      ],
    );
  }
}
