// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceQuery, applyQuery;
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/full_sheet.dart';
import '../domain/screen_refs.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_fields.dart';
import 'stage_set_canvas.dart';
import 'stage_sets_providers.dart';
import 'stage_sets_tab.dart' show stageSetFindLabels, stageSetListingsOf;

/// "Swap backdrop" (plan manual-adjustment, Decision 3): a sheet with plain paper and every
/// screen of the family's stage sets, each as the stage set canvas shows it, grouped by stage
/// set, with the library's search field and sort button over the stage sets (plan
/// library-filter-sort). Returns the chosen backdrop: a [ScreenBackdrop] naming the screen ([screenRefOf]; the
/// story plays the screen as it is then) or paper; null if closed. [current] is marked.
Future<Backdrop?> showScreenChooser(BuildContext context,
        {Backdrop? current}) =>
    showFullSheet<Backdrop>(
      context,
      closeKey: 'screenChooserClose',
      builder: (_) => _ScreenChooser(current: current),
    );

class _ScreenChooser extends ConsumerStatefulWidget {
  const _ScreenChooser({this.current});

  final Backdrop? current;

  @override
  ConsumerState<_ScreenChooser> createState() => _ScreenChooserState();
}

typedef _Data = ({List<StageSet> sets, Map<FigureId, Figure> figures});

class _ScreenChooserState extends ConsumerState<_ScreenChooser> {
  static final _fields = stageSetFields().searchAndSort();
  late final Future<_Data> _data = _load();
  var _query = const ResourceQuery();

  Future<_Data> _load() async {
    final sets = await ref.read(stageSetLibraryProvider).stageSets();
    final figures =
        await ref.read(figureCatalogProvider).figures(withPlates: true);
    return (sets: sets, figures: {for (final f in figures) f.id: f});
  }

  bool _isCurrent(Backdrop backdrop) => switch ((widget.current, backdrop)) {
        (ScreenBackdrop(screen: final a), ScreenBackdrop(screen: final b)) =>
          a == b,
        (CanvasBackdrop(items: final items), CanvasBackdrop()) => items.isEmpty,
        _ => false,
      };

  Widget _tile(BuildContext context,
      {required String key,
      required String label,
      required Backdrop backdrop,
      required Widget child}) {
    final colors = Theme.of(context).colorScheme;
    final chosen = _isCurrent(backdrop);
    return Semantics(
      button: true,
      selected: chosen,
      label: label,
      child: SizedBox(
        width: 168,
        child: Card(
          key: ValueKey(key),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
                color: chosen ? colors.primary : colors.outlineVariant,
                width: chosen ? 4 : 1),
          ),
          child: InkWell(
            onTap: () => Navigator.of(context).pop(backdrop),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AspectRatio(
                  aspectRatio: StageFrame.aspectRatio,
                  child: IgnorePointer(child: child)),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// The search and sort bar (when there is a stage set) and what it leaves of [data]'s stage
  /// sets, each with its screens.
  List<Widget> _sets(BuildContext context, _Data data) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final rows = stageSetListingsOf(data.sets, data.figures, const {});
    final labels = stageSetFindLabels(l10n);
    final sets = [
      for (final group in applyQuery(rows, _fields, _query))
        for (final row in group.items) row.set,
    ];
    return [
      if (data.sets.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: LibraryFindBar<StageSetListing>(
              items: rows,
              fields: _fields,
              query: _query,
              onQuery: (q) => setState(() => _query = q),
              labels: labels),
        ),
      if (data.sets.isNotEmpty && sets.isEmpty)
        nothingFoundOf(context, rows, _fields, _query, labels,
            onQuery: (q) => setState(() => _query = q)),
      for (final set in sets)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(set.title ?? l10n.stageSetUnnamed,
                  style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (i, screen) in set.screens.indexed)
                  _tile(context,
                      key: 'screenChoice-${set.id.value}-${screen.id.value}',
                      label: l10n.stageSetScreenLabel(i + 1),
                      backdrop: ScreenBackdrop(screenRefOf(set.id, screen.id)),
                      child: StageSetCanvas(
                          screen: screen, figures: data.figures)),
              ]),
            ],
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return FutureBuilder<_Data>(
      future: _data,
      builder: (context, snapshot) {
        final data = snapshot.data;
        return SingleChildScrollView(
          key: const ValueKey('screenChooser'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.screenChooserTitle, style: textTheme.titleLarge),
              const SizedBox(height: 12),
              _tile(context,
                  key: 'screenChoicePaper',
                  label: l10n.tryPaper,
                  backdrop: Backdrop.paper,
                  child: ColoredBox(color: Color(Fill.paper.argb))),
              if (snapshot.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(l10n.actionFailed),
                )
              else if (data == null)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                ..._sets(context, data),
            ],
          ),
        );
      },
    );
  }
}
