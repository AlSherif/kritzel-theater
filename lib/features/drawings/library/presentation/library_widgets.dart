// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/figure_fields.dart';
import '../domain/ids.dart';
import 'drawing_thumbnail.dart';
import 'library_find.dart';
import 'library_providers.dart';

// Shared pieces of the library's tab bodies (`FiguresTab`, `ImagesTab`, stories' `StageSetsTab`); the
// app shell hosts the tabs (`LibraryHomeScreen`).

/// Opens a show on the stage on [drawing] (wired by the app: the stories module plays it).
typedef TryOnStage = void Function(BuildContext context, DrawingId drawing);

/// Makes one stage set from [drawings], one scene each in this order (wired by the app: the
/// stories module's "stage set from an image", ADR-0015).
typedef MakeStageSet = void Function(
    BuildContext context, List<DrawingId> drawings);

/// Makes stage set drafts from [drawings] after the AI scan: one stage set with one scene each,
/// or with [onePerPhoto] one stage set per drawing (wired by the app: the stories module's
/// "stage set from an image" pre-filled from the scan, plan stage-set-drafts).
typedef MakeStageSetDrafts = void Function(
    BuildContext context, List<DrawingId> drawings,
    {required bool onePerPhoto});

/// "Make a story" with [pictures] or [figures] (wired by the app: the stories module's writer,
/// pre-filled; a picture first becomes a stage set; plan prompt-screen, Decision 1).
typedef MakeStory = void Function(BuildContext context,
    {List<DrawingId> pictures, List<FigureId> figures});

/// Shows in another library tab what was made from [drawing] (wired by the app: the Figures or
/// the Stage sets tab in its by-image view, starting at that image).
typedef ShowFromDrawing = void Function(
    BuildContext context, DrawingId drawing);

/// Narrows the Figures tab to the figures of [drawing], as the filter "From picture" (the app
/// switches the tab; plan library-filter-sort, Decision 6): whatever was searched or filtered
/// there before is dropped, so the picture's figures show.
void showFiguresOf(WidgetRef ref, DrawingId drawing) {
  final find = ref.read(figuresFindProvider.notifier);
  find.set(ref
      .read(figuresFindProvider)
      .cleared()
      .withGroup(null)
      .withChosen(FigureFind.picture, {drawing.value}));
}

/// Loads a tab's contents from the library, and again after every change of the library.
/// Shows a spinner until the first load is done (nothing if it failed); a failed reload keeps
/// the contents shown before. Kept alive while the tab is off screen, so switching tabs
/// neither loads again nor loses the scroll position.
class LibraryLoader<T> extends ConsumerStatefulWidget {
  const LibraryLoader(
      {super.key, required this.load, required this.builder, this.alsoOn});

  final Future<T> Function(DrawingLibrary library) load;

  /// Changes elsewhere that reload too (e.g. where the figures are used).
  final Stream<void>? alsoOn;
  final Widget Function(BuildContext context, T contents) builder;

  @override
  ConsumerState<LibraryLoader<T>> createState() => _LibraryLoaderState<T>();
}

class _LibraryLoaderState<T> extends ConsumerState<LibraryLoader<T>>
    with AutomaticKeepAliveClientMixin {
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);
  StreamSubscription<void>? _changes;
  StreamSubscription<void>? _alsoOn;
  // Only the newest load's result is shown.
  var _generation = 0;
  ({T contents})? _loaded;
  var _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _changes = _library.changes.listen((_) => _reload());
    _alsoOn = widget.alsoOn?.listen((_) => _reload());
    _reload();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    try {
      final contents = await widget.load(_library);
      if (!mounted || generation != _generation) return;
      setState(() => _loaded = (contents: contents));
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _changes?.cancel();
    _alsoOn?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loaded case (:final contents)) {
      return widget.builder(context, contents);
    }
    return _failed
        ? const SizedBox.shrink()
        : const Center(child: CircularProgressIndicator());
  }
}

/// The grid of drawing and figure tiles: cards at most [extent] wide at normal text size,
/// wider with larger text (up to 1.75 ×), so their labels still fit (usability review U16:
/// "Mova…" at text scale 2.0).
SliverGridDelegate libraryGridOf(BuildContext context,
    {double extent = 220, double childAspectRatio = 1}) {
  final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.75);
  return SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: extent * scale,
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    childAspectRatio: childAspectRatio,
  );
}

/// The scanned drawings, newest first (flat images and actor-free versions aren't listed).
List<Drawing> scannedDrawings(List<Drawing> drawings) => [
      for (final d in drawings)
        if (d.origin is Scanned) d
    ];

/// A tab's empty state: [text], centred, keyed [key].
Widget libraryEmpty(BuildContext context, String text, Key key) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text,
            key: key,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium),
      ),
    );

/// A big entry of an action sheet; tapping it closes the sheet with [key].
Widget libraryActionTile(
        BuildContext context, String key, IconData icon, String label) =>
    ListTile(
      key: ValueKey(key),
      minTileHeight: 64,
      leading: Icon(icon, size: 32),
      title: Text(label, style: Theme.of(context).textTheme.titleMedium),
      onTap: () => Navigator.of(context).pop(key),
    );

/// Short labels for chips that filter by drawing, as the library names them ("Picture from
/// Dec 14"); drawings from the same day are numbered in [drawings]' order (usability review
/// U11: the chips said just "1" and "2").
Map<DrawingId, String> drawingChipLabels(
    BuildContext context, List<Drawing> drawings) {
  final l10n = AppLocalizations.of(context);
  return {
    for (final MapEntry(:key, :value)
        in drawingDateLabels(context, drawings).entries)
      key: l10n.libraryDrawingFrom(value),
  };
}

/// The short date of each of [drawings] ("Dec 14"); drawings from the same day are numbered
/// in [drawings]' order ("Dec 14 (2)").
Map<DrawingId, String> drawingDateLabels(
    BuildContext context, List<Drawing> drawings) {
  final local = MaterialLocalizations.of(context);
  final dates = {
    for (final d in drawings)
      d.id: local.formatShortMonthDay(d.createdAt.toLocal()),
  };
  final total = <String, int>{};
  for (final date in dates.values) {
    total[date] = (total[date] ?? 0) + 1;
  }
  final seen = <String, int>{};
  return {
    for (final d in drawings)
      d.id: switch (dates[d.id]!) {
        final date when total[date]! > 1 =>
          '$date (${seen[date] = (seen[date] ?? 0) + 1})',
        final date => date,
      },
  };
}

/// A section's header: a drawing's thumbnail and date.
Widget libraryDrawingHeader(BuildContext context, Drawing drawing) {
  final l10n = AppLocalizations.of(context);
  final date = MaterialLocalizations.of(context)
      .formatMediumDate(drawing.createdAt.toLocal());
  return Row(
    children: [
      SizedBox.square(dimension: 56, child: DrawingThumbnail(drawing: drawing)),
      const SizedBox(width: 12),
      Expanded(
        child: Text(l10n.libraryDrawingFrom(date),
            style: Theme.of(context).textTheme.titleMedium),
      ),
    ],
  );
}

/// A section's header: an icon and a label.
Widget libraryLabelHeader(BuildContext context, IconData icon, String label) =>
    Row(
      children: [
        Icon(icon, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    );

/// A headed grid: [header] (keyed [id]) above [tiles] (keyed `<id>-items`).
List<Widget> librarySection(String id, Widget header, List<Widget> tiles,
        SliverGridDelegate grid) =>
    [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
        sliver: SliverToBoxAdapter(
            child: KeyedSubtree(key: ValueKey(id), child: header)),
      ),
      SliverPadding(
        key: ValueKey('$id-items'),
        padding: const EdgeInsets.all(12),
        sliver: SliverGrid.builder(
          gridDelegate: grid,
          itemCount: tiles.length,
          itemBuilder: (context, index) => tiles[index],
        ),
      ),
    ];

/// The limit of a field for a figure's name that starts with [current]: what the family may type
/// ([FigureLimits.maxTypedNameLength]), or the length of a longer name the AI gave, so showing
/// and editing it never cuts it (owner, 2026-12-15).
int typedNameLimit(String? current) =>
    math.max(FigureLimits.maxTypedNameLength, current?.characters.length ?? 0);

/// Asks for a new name (a field labelled [label], at most [maxLength] characters; by default
/// [typedNameLimit] of [current]), starting from [current]; null if cancelled.
Future<String?> askLibraryName(BuildContext context, String current,
        {required String label, int? maxLength}) =>
    showDialog<String>(
        context: context,
        builder: (_) => _NameDialog(
            current: current,
            label: label,
            maxLength: maxLength ?? typedNameLimit(current)));

/// Asks for a new name (owns its text controller, so it outlives the closing animation).
class _NameDialog extends StatefulWidget {
  const _NameDialog(
      {required this.current, required this.label, required this.maxLength});

  final String current;
  final String label;
  final int maxLength;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.layoutRename),
      content: TextField(
        key: const ValueKey('layoutNameField'),
        controller: _controller,
        autofocus: true,
        maxLength: widget.maxLength,
        decoration: InputDecoration(labelText: widget.label),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel)),
        FilledButton(
            key: const ValueKey('layoutNameOk'),
            onPressed: () => Navigator.of(context).pop(_controller.text),
            child: Text(l10n.ok)),
      ],
    );
  }
}
