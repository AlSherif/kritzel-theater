// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/search_field.dart';
import '../../definitions/definitions.dart' show LookEvent;
import '../domain/icon_id.dart';
import 'count_badge.dart';
import 'kritzel_theme_scope.dart';
import 'look_sounds.dart';
import 'parts.dart';
import 'specs.dart';
import 'surfaces.dart';
import 'written_text.dart';

/// The one bar of a library tab (design system section 9; usability round 5, the owner's
/// answer 6): a search field that reads several things at once, a small button at its end for
/// what it reads ([targets]), the filter button with the number of filter groups in use, the
/// sort button with the key in use, and the tab's [door]. It never overflows: the filter and
/// sort buttons fall back to their icons before the field gets narrower than 160 points, and
/// below that the buttons move under the field. Without [onFilters] it has no filter button.
class FilterBar extends StatefulWidget {
  const FilterBar({
    super.key,
    required this.text,
    required this.onText,
    required this.targets,
    required this.onTargets,
    required this.filtersInUse,
    required this.onFilters,
    required this.sortLabel,
    required this.onSort,
    this.door,
    this.doorWidth,
  });

  final String text;
  final ValueChanged<String> onText;

  /// What the search can read; the chosen ones are `selected`.
  final List<ChoiceSpec> targets;
  final ValueChanged<Set<String>> onTargets;
  final int filtersInUse;

  /// Null: no filter button (a chooser that only searches and sorts).
  final VoidCallback? onFilters;
  final String sortLabel;
  final VoidCallback onSort;
  final Widget? door;

  /// The width [door] takes, for the choice of the row's form; null: a round button's.
  final double? doorWidth;

  /// The least the search field keeps.
  static const minFieldWidth = 160.0;

  @override
  State<FilterBar> createState() => _FilterBarState();
}

class _FilterBarState extends State<FilterBar> {
  late final TextEditingController _text =
      TextEditingController(text: widget.text);

  @override
  void didUpdateWidget(FilterBar old) {
    super.didUpdateWidget(old);
    // only when the owner changed it: a rebuild for another reason never takes typed letters
    if (widget.text != old.text && widget.text != _text.text) {
      _text.value = TextEditingValue(
          text: widget.text,
          selection: TextSelection.collapsed(offset: widget.text.length));
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final shapes = look.shapes;
    final k = componentScaleOf(context);
    final l10n = AppLocalizations.of(context);
    final filterSpec = ActionSpec(
        key: const ValueKey('filterBarFilter'),
        label: l10n.lookFilter,
        // the count is part of what the button says
        semanticLabel: l10n.lookFiltersInUse(widget.filtersInUse),
        icon: KIcons.filter,
        onPressed: widget.onFilters);
    final sortSpec = ActionSpec(
        key: const ValueKey('filterBarSort'),
        label: widget.sortLabel,
        // "Sorted by name"
        semanticLabel: l10n.lookSortedBy(widget.sortLabel),
        icon: KIcons.sort,
        onPressed: widget.onSort);
    Widget filter(bool compact) => shapes.smallAction(filterSpec,
        compact: compact,
        badge:
            widget.filtersInUse > 0 ? CountBadge(widget.filtersInUse) : null);
    Widget sort(bool compact) => shapes.smallAction(sortSpec, compact: compact);
    final field = _SearchField(
      controller: _text,
      onText: widget.onText,
      targets: widget.targets,
      onTargets: widget.onTargets,
    );
    final gap = SizedBox(width: 8 * k);
    final filters = widget.onFilters != null;
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      final doorWidth = widget.door == null ? 0.0 : widget.doorWidth ?? 72 * k;
      final full =
          (filters ? shapes.actionWidth(context, filterSpec, small: true) : 0) +
              shapes.actionWidth(context, sortSpec, small: true);
      final compactWidth = (filters ? 2 : 1) * 52 * math.min(k, 1.25);
      final gaps = 8 * k * ((filters ? 2 : 1) + (widget.door == null ? 0 : 1));
      final room = width - FilterBar.minFieldWidth - gaps - doorWidth;
      List<Widget> buttons(bool compact) => [
            if (filters) ...[gap, filter(compact)],
            gap,
            sort(compact),
            if (widget.door != null) ...[gap, widget.door!],
          ];
      if (room >= full) {
        return Row(children: [Expanded(child: field), ...buttons(false)]);
      }
      if (room >= compactWidth) {
        return Row(children: [Expanded(child: field), ...buttons(true)]);
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          field,
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8 * k,
            children: [
              if (filters) filter(true),
              sort(true),
              if (widget.door != null) widget.door!,
            ],
          ),
        ],
      );
    });
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onText,
    required this.targets,
    required this.onTargets,
  });

  final TextEditingController controller;
  final ValueChanged<String> onText;
  final List<ChoiceSpec> targets;
  final ValueChanged<Set<String>> onTargets;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final k = componentScaleOf(context);
    final l10n = AppLocalizations.of(context);
    final drawn = look.shapes.drawnUnderline;
    final chosen = {
      for (final t in targets)
        if (t.selected) t.id,
    };
    final mark = 24.0 * math.min(k, 1.3);
    // the app's one search field (its X clears it), with the look's marks
    final field = SearchField(
      key: const ValueKey('filterBarSearch'),
      controller: controller,
      onChanged: onText,
      hintText: l10n.lookSearch,
      dense: true,
      // the drawn underline replaces the field's own line
      outlined: !drawn,
      prefixIcon: Padding(
          padding: const EdgeInsets.all(8),
          child: DrawnIcon(KIcons.search, size: 26 * math.min(k, 1.3))),
      clearIcon: DrawnIcon(KIcons.close, size: mark),
      trailing: targets.isEmpty
          ? null
          : PopupMenuButton<String>(
              key: const ValueKey('filterBarTargets'),
              // "Searching in: name, tags"
              tooltip: l10n.lookSearchingIn([
                for (final t in targets)
                  if (t.selected) t.label,
              ].join(', ')),
              onSelected: (id) {
                final next = {...chosen};
                if (!next.remove(id)) next.add(id);
                // at least one stays on
                if (next.isNotEmpty) onTargets(next);
              },
              itemBuilder: (context) => [
                for (final t in targets)
                  CheckedPopupMenuItem(
                      key: ValueKey('filterBarTarget-${t.id}'),
                      value: t.id,
                      checked: t.selected,
                      child: Text(t.label)),
              ],
              child: SizedBox.square(
                  dimension: 48,
                  child: Stack(alignment: Alignment.center, children: [
                    DrawnIcon(KIcons.searchTargets, size: mark),
                    // a mark when not everything is read
                    if (chosen.length < targets.length)
                      Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                              key: const ValueKey('filterBarTargetsMark'),
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                  color: Color(look.colours.accent),
                                  shape: BoxShape.circle))),
                  ])),
            ),
    );
    if (!drawn) return field;
    return Stack(children: [
      field,
      Positioned(
          left: 4,
          right: 4,
          bottom: 0,
          child: IgnorePointer(
              child: DrawnLine(
                  colour: look.preset.dark
                      ? look.colours.colour(0)
                      : look.colours.accent,
                  seed: 17,
                  height: 8))),
    ]);
  }
}

/// The sort button by itself (design system section 9): the sort mark with the key in use.
class SortButton extends StatelessWidget {
  const SortButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) =>
      KritzelThemeScope.of(context).shapes.smallAction(
          ActionSpec(label: label, icon: KIcons.sort, onPressed: onPressed),
          compact: compact);
}

/// A filter in use, removable, in the theme's form (design system section 9): a scrap of tape
/// with a drawn ×, a bookmark ribbon, an underlined neon word. The screen reader says "Remove
/// filter …".
class FilterMark extends StatelessWidget {
  const FilterMark({super.key, required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) =>
      KritzelThemeScope.of(context).shapes.filterMark(
          label: label,
          removeLabel: AppLocalizations.of(context).lookRemoveFilter(label),
          onRemove: onRemove);
}

/// The filters in use under the bar: the [marks] wrapped onto lines and, when there is more
/// than one, a way to clear them all.
class FilterMarks extends StatelessWidget {
  const FilterMarks({super.key, required this.marks, this.onClear});

  final List<FilterMark> marks;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    if (marks.isEmpty) return const SizedBox.shrink();
    final k = componentScaleOf(context);
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: 8 * k,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ...marks,
        if (onClear != null && marks.length > 1)
          KritzelThemeScope.of(context).shapes.smallAction(
              ActionSpec(
                  key: const ValueKey('filterMarksClear'),
                  label: l10n.lookClearFilters,
                  icon: KIcons.filterClear,
                  onPressed: onClear),
              compact: true),
      ],
    );
  }
}

/// The filter groups with their counts and "Group by" (design system section 9). It keeps
/// what is ticked while it is open and tells every change at once.
class FilterSheet extends StatefulWidget {
  const FilterSheet({
    super.key,
    required this.groups,
    this.groupings = const [],
    required this.onChanged,
    this.onGrouping,
    this.onClear,
    this.onDone,
  });

  final List<FilterGroupSpec> groups;

  /// What the list can be grouped by; the one in use is `selected`.
  final List<ChoiceSpec> groupings;

  /// A group's ticked values changed.
  final void Function(String groupId, Set<String> selected) onChanged;

  /// Another grouping was chosen (null: none).
  final ValueChanged<String?>? onGrouping;
  final VoidCallback? onClear;
  final VoidCallback? onDone;

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  static Set<String> _selectedOf(FilterGroupSpec group) => {
        for (final c in group.choices)
          if (c.selected) c.id,
      };

  static String? _groupingOf(List<ChoiceSpec> groupings) =>
      groupings.where((g) => g.selected).firstOrNull?.id;

  late final Map<String, Set<String>> _ticked = {
    for (final g in widget.groups) g.id: _selectedOf(g),
  };
  late String? _grouping = _groupingOf(widget.groupings);

  /// The owner's groups changed: a new group, or a selection the owner changed itself (a mark
  /// removed elsewhere), is taken over; what the family ticked here otherwise stays.
  @override
  void didUpdateWidget(FilterSheet old) {
    super.didUpdateWidget(old);
    final before = {for (final g in old.groups) g.id: _selectedOf(g)};
    final ids = <String>{};
    for (final group in widget.groups) {
      ids.add(group.id);
      final now = _selectedOf(group);
      final was = before[group.id];
      if (was == null ||
          was.length != now.length ||
          !was.containsAll(now) ||
          !_ticked.containsKey(group.id)) {
        _ticked[group.id] = now;
      }
    }
    _ticked.removeWhere((id, _) => !ids.contains(id));
    final grouping = _groupingOf(widget.groupings);
    if (grouping != _groupingOf(old.groupings)) _grouping = grouping;
  }

  @override
  Widget build(BuildContext context) {
    final k = componentScaleOf(context);
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final shapes = KritzelThemeScope.of(context).shapes;
    Widget heading(String text) => Padding(
        padding: EdgeInsets.only(top: 12 * k, bottom: 4),
        child: Semantics(
            header: true,
            child: Text(text, style: theme.textTheme.titleMedium)));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
            header: true,
            label: l10n.lookFilter,
            excludeSemantics: true,
            child: WrittenText(l10n.lookFilter, size: WrittenSize.title)),
        for (final group in widget.groups) ...[
          heading(group.label),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final choice in group.choices)
              FilterChip(
                key: ValueKey('filter-${group.id}-${choice.id}'),
                label: Text(choice.count == null
                    ? choice.label
                    : '${choice.label} (${choice.count})'),
                selected: _ticked[group.id]!.contains(choice.id),
                onSelected: (on) {
                  // setting or removing a filter mark: the theme's tape or tab sound
                  playLookSound(context, LookEvent.filterMark);
                  setState(() => on
                      ? _ticked[group.id]!.add(choice.id)
                      : _ticked[group.id]!.remove(choice.id));
                  widget.onChanged(group.id, {..._ticked[group.id]!});
                },
              ),
          ]),
        ],
        if (widget.groupings.isNotEmpty) ...[
          heading(l10n.lookGroupBy),
          Wrap(spacing: 8, runSpacing: 4, children: [
            ChoiceChip(
              key: const ValueKey('group-none'),
              label: Text(l10n.lookGroupNone),
              selected: _grouping == null,
              onSelected: (_) {
                setState(() => _grouping = null);
                widget.onGrouping?.call(null);
              },
            ),
            for (final g in widget.groupings)
              ChoiceChip(
                key: ValueKey('group-${g.id}'),
                label: Text(g.label),
                selected: _grouping == g.id,
                onSelected: (_) {
                  setState(() => _grouping = g.id);
                  widget.onGrouping?.call(g.id);
                },
              ),
          ]),
        ],
        SizedBox(height: 16 * k),
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12 * k,
          runSpacing: 6,
          children: [
            if (widget.onClear != null)
              shapes.secondaryAction(ActionSpec(
                  key: const ValueKey('filterSheetClear'),
                  label: l10n.lookClearFilters,
                  icon: KIcons.filterClear,
                  rank: ActionRank.secondary,
                  onPressed: () {
                    setState(() {
                      for (final set in _ticked.values) {
                        set.clear();
                      }
                    });
                    widget.onClear!();
                  })),
            if (widget.onDone != null)
              shapes.secondaryAction(ActionSpec(
                  key: const ValueKey('filterSheetDone'),
                  label: l10n.lookDone,
                  icon: KIcons.done,
                  rank: ActionRank.secondary,
                  onPressed: widget.onDone)),
          ],
        ),
      ],
    );
  }
}

/// Shows the [FilterSheet]: a bottom sheet in phone portrait, a side panel in phone landscape
/// and on tablets. Completes when it is closed; every change was told through the callbacks.
Future<void> showFilterSheet(
  BuildContext context, {
  required List<FilterGroupSpec> groups,
  List<ChoiceSpec> groupings = const [],
  required void Function(String groupId, Set<String> selected) onChanged,
  ValueChanged<String?>? onGrouping,
  VoidCallback? onClear,
}) =>
    showPaperSheet<void>(
      context,
      builder: (context) => FilterSheet(
        groups: groups,
        groupings: groupings,
        onChanged: onChanged,
        onGrouping: onGrouping,
        onClear: onClear,
        onDone: () => Navigator.of(context).pop(),
      ),
    );

/// What the sort dialog gives back: the key and the direction.
typedef SortChoice = ({String key, bool descending});

/// Shows the choice of sort key and direction; null when it was closed without "Done".
/// Choosing another key sets the direction it starts in ([descendingFirst]: downwards).
Future<SortChoice?> showSortDialog(
  BuildContext context, {
  required List<ChoiceSpec> keys,
  required String chosen,
  required bool descending,
  Set<String> descendingFirst = const {},
}) =>
    showPaperDialog<SortChoice>(
      context,
      builder: (context) => _SortDialog(
          keys: keys,
          chosen: chosen,
          descending: descending,
          descendingFirst: descendingFirst),
    );

class _SortDialog extends StatefulWidget {
  const _SortDialog(
      {required this.keys,
      required this.chosen,
      required this.descending,
      required this.descendingFirst});

  final List<ChoiceSpec> keys;
  final String chosen;
  final bool descending;

  /// The keys that start downwards (the newest, the longest first): choosing one sets it.
  final Set<String> descendingFirst;

  @override
  State<_SortDialog> createState() => _SortDialogState();
}

class _SortDialogState extends State<_SortDialog> {
  late String _key = widget.chosen;
  late bool _descending = widget.descending;

  @override
  Widget build(BuildContext context) {
    final k = componentScaleOf(context);
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    Widget choice(String label, bool on, VoidCallback onTap, Key key) =>
        Semantics(
          inMutuallyExclusiveGroup: true,
          child: Pressable(
            key: key,
            label: label,
            selected: on,
            onPressed: onTap,
            child: Row(children: [
              DrawnIcon(on ? KIcons.doneCircle : KIcons.radio, size: 30 * k),
              SizedBox(width: 10 * k),
              Expanded(child: Text(label, style: theme.textTheme.titleMedium)),
            ]),
          ),
        );
    return PaperDialog(
      title: l10n.lookSortBy,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final key in widget.keys)
            choice(
                key.label,
                key.id == _key,
                () => setState(() {
                      if (_key != key.id) {
                        _descending = widget.descendingFirst.contains(key.id);
                      }
                      _key = key.id;
                    }),
                ValueKey('sort-${key.id}')),
          const Divider(),
          choice(
              l10n.lookSortAscending,
              !_descending,
              () => setState(() => _descending = false),
              const ValueKey('sort-ascending')),
          choice(
              l10n.lookSortDescending,
              _descending,
              () => setState(() => _descending = true),
              const ValueKey('sort-descending')),
        ],
      ),
      actions: [
        ActionSpec(
            key: const ValueKey('sortDone'),
            label: l10n.lookDone,
            icon: KIcons.done,
            rank: ActionRank.secondary,
            onPressed: () => Navigator.of(context)
                .pop<SortChoice>((key: _key, descending: _descending))),
        ActionSpec(
            key: const ValueKey('sortCancel'),
            label: l10n.cancel,
            rank: ActionRank.secondary,
            onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// The one bar of pick mode (design system section 9): how many are picked, "All", "None", the
/// [actions] handed in and "Done". Where one line has no room for every label, first "All",
/// "None" and "Done" and then the [actions] too show as their icons alone (each still says its
/// label); it wraps onto lines only where even those don't fit.
class PickBar extends StatelessWidget {
  const PickBar({
    super.key,
    required this.count,
    required this.actions,
    this.onAll,
    this.onNone,
    required this.onDone,
  });

  final int count;
  final List<ActionSpec> actions;
  final VoidCallback? onAll, onNone;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final shapes = look.shapes;
    final k = componentScaleOf(context);
    final l10n = AppLocalizations.of(context);
    final countStyle = Theme.of(context).textTheme.titleMedium;
    final own = [
      if (onAll != null)
        ActionSpec(
            key: const ValueKey('pickBarAll'),
            label: l10n.lookPickAll,
            icon: KIcons.selectAll,
            onPressed: onAll),
      if (onNone != null)
        ActionSpec(
            key: const ValueKey('pickBarNone'),
            label: l10n.lookPickNone,
            icon: KIcons.deselect,
            onPressed: onNone),
    ];
    final done = ActionSpec(
        key: const ValueKey('pickBarDone'),
        label: l10n.lookDone,
        icon: KIcons.done,
        onPressed: onDone);
    return LayoutBuilder(builder: (context, box) {
      final counted = TextPainter(
          text: TextSpan(text: l10n.lookPicked(count), style: countStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1)
        ..layout();
      final countWidth = counted.width + 8;
      counted.dispose();
      final gap = 8 * k;
      final icon = 52 * math.min(k, 1.25);
      double widthOf(Iterable<ActionSpec> specs, bool compact) => specs.fold(
          0,
          (sum, a) =>
              sum +
              gap +
              (compact ? icon : shapes.actionWidth(context, a, small: true)));
      // the card's own padding, kept free
      final room = box.maxWidth - 32 * k - countWidth;
      final ownCompact = widthOf([...own, ...actions, done], false) > room;
      final allCompact = ownCompact &&
          widthOf([...own, done], true) + widthOf(actions, false) > room;
      return shapes.surface(
        SurfaceKind.card,
        Wrap(
          spacing: gap,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Semantics(
              liveRegion: true,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                child: Text(l10n.lookPicked(count), style: countStyle),
              ),
            ),
            for (final a in own) shapes.smallAction(a, compact: ownCompact),
            for (final a in actions) shapes.smallAction(a, compact: allCompact),
            shapes.smallAction(done, compact: ownCompact),
          ],
        ),
      );
    });
  }
}
