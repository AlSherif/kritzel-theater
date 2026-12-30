// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../definitions/definitions.dart' show LookEvent;
import '../domain/icon_id.dart';
import 'finding.dart';
import 'kritzel_theme_scope.dart';
import 'look_sounds.dart';
import 'specs.dart';
import 'surfaces.dart';

/// What a library tab offers for finding things and what is chosen of it, as plain values
/// (ADR-0032: the components know no module; each owner maps its fields and labels to this).
@immutable
final class FindValues {
  const FindValues({
    this.text = '',
    this.targets = const [],
    this.groups = const [],
    this.groupings = const [],
    this.sorts = const [],
    this.descending = false,
    this.descendingFirst = const {},
    this.namedInMarks = const {},
    this.quick,
  });

  final String text;

  /// What the search can read; those switched on are `selected`.
  final List<ChoiceSpec> targets;

  /// The filter groups; each choice with its count, the chosen ones `selected`.
  final List<FilterGroupSpec> groups;

  /// What the list can be grouped by; the one in use is `selected`.
  final List<ChoiceSpec> groupings;

  /// The sort keys; the one in use is `selected`.
  final List<ChoiceSpec> sorts;
  final bool descending;

  /// The sort keys that start downwards.
  final Set<String> descendingFirst;

  /// The groups whose marks say the group too ("From picture: Forest"); the others' choices
  /// speak for themselves ("Not used yet").
  final Set<String> namedInMarks;

  /// The choice that is always offered under the bar (a tab's quick mark).
  final ({String group, String choice})? quick;

  int get groupsInUse =>
      groups.where((g) => g.choices.any((c) => c.selected)).length;
}

/// The bar of a library tab with everything behind it (design system section 9; ADR-0032):
/// the [FilterBar], under it the tab's quick mark, the filters in use as removable marks with
/// "Clear", and [extras] (the tab's "Pick"). It opens the filter sheet (which follows the
/// values while it is open: the counts move with every tick) and the sort dialog.
class FindBar extends StatefulWidget {
  const FindBar({
    super.key,
    required this.values,
    required this.onText,
    required this.onTargets,
    required this.onChosen,
    required this.onGrouping,
    required this.onSort,
    required this.onClear,
    this.door,
    this.extras = const [],
  });

  final FindValues values;
  final ValueChanged<String> onText;
  final ValueChanged<Set<String>> onTargets;

  /// The choices of a filter group changed.
  final void Function(String group, Set<String> chosen) onChosen;
  final ValueChanged<String?> onGrouping;
  final ValueChanged<SortChoice> onSort;

  /// Removes every filter choice (the search text stays).
  final VoidCallback onClear;

  /// The tab's primary door, last in the bar: its label where there is room, else its icon.
  final ActionSpec? door;

  /// More small things in the line under the bar.
  final List<Widget> extras;

  @override
  State<FindBar> createState() => _FindBarState();
}

class _FindBarState extends State<FindBar> {
  late final ValueNotifier<FindValues> _live = ValueNotifier(widget.values);

  @override
  void didUpdateWidget(FindBar old) {
    super.didUpdateWidget(old);
    // After this frame: an open sheet is not below this widget and can't be marked now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _live.value = widget.values;
    });
  }

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  Set<String> _chosenIn(FilterGroupSpec group) => {
        for (final c in group.choices)
          if (c.selected) c.id,
      };

  Future<void> _openFilters() => showPaperSheet<void>(
        context,
        builder: (context) => ValueListenableBuilder<FindValues>(
          valueListenable: _live,
          builder: (context, values, _) => FilterSheet(
            groups: values.groups,
            groupings: values.groupings,
            onChanged: widget.onChosen,
            onGrouping: widget.onGrouping,
            onClear: widget.onClear,
            onDone: () => Navigator.of(context).pop(),
          ),
        ),
      );

  Future<void> _openSort() async {
    final values = widget.values;
    final chosen = await showSortDialog(context,
        keys: values.sorts,
        chosen: values.sorts.where((s) => s.selected).firstOrNull?.id ?? '',
        descending: values.descending,
        descendingFirst: values.descendingFirst);
    if (chosen != null) widget.onSort(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final values = widget.values;
    final look = KritzelThemeScope.of(context);
    final k = componentScaleOf(context);
    final l10n = AppLocalizations.of(context);
    final sort = values.sorts.where((s) => s.selected).firstOrNull;
    final quick = values.quick;
    final quickGroup = quick == null
        ? null
        : values.groups.where((g) => g.id == quick.group).firstOrNull;
    final quickChoice =
        quickGroup?.choices.where((c) => c.id == quick!.choice).firstOrNull;
    final marks = [
      for (final group in values.groups)
        for (final choice in group.choices)
          if (choice.selected)
            FilterMark(
              key: ValueKey('filterMark-${group.id}-${choice.id}'),
              label: values.namedInMarks.contains(group.id)
                  ? l10n.lookMarkOfGroup(group.label, choice.label)
                  : choice.label,
              onRemove: () {
                playLookSound(context, LookEvent.filterMark);
                widget.onChosen(group.id, _chosenIn(group)..remove(choice.id));
              },
            ),
    ];
    return LayoutBuilder(builder: (context, box) {
      final door = widget.door;
      // the door's label only where the bar still has room for the buttons' labels
      final doorWide = door != null &&
          box.maxWidth >=
              640 * k + look.shapes.actionWidth(context, door, small: true);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilterBar(
            text: values.text,
            onText: widget.onText,
            targets: values.targets,
            onTargets: widget.onTargets,
            filtersInUse: values.groupsInUse,
            // a chooser that only searches and sorts has no filter button
            onFilters: values.groups.isEmpty && values.groupings.isEmpty
                ? null
                : _openFilters,
            sortLabel: sort?.label ?? l10n.lookSortBy,
            onSort: _openSort,
            door: door == null
                ? null
                : look.shapes.smallAction(door, compact: !doorWide),
            doorWidth: door == null
                ? null
                : doorWide
                    ? look.shapes.actionWidth(context, door, small: true)
                    : 56 * k.clamp(1.0, 1.25),
          ),
          if (marks.isNotEmpty ||
              widget.extras.isNotEmpty ||
              (quickChoice != null && !quickChoice.selected))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 8 * k,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (quickGroup != null &&
                      quickChoice != null &&
                      !quickChoice.selected)
                    FilterChip(
                      key: const ValueKey('findQuick'),
                      label: Text(quickChoice.label),
                      selected: false,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) {
                        playLookSound(context, LookEvent.filterMark);
                        widget.onChosen(quickGroup.id,
                            _chosenIn(quickGroup)..add(quickChoice.id));
                      },
                    ),
                  if (marks.isNotEmpty)
                    FilterMarks(marks: marks, onClear: widget.onClear),
                  ...widget.extras,
                ],
              ),
            ),
        ],
      );
    });
  }
}

/// The note of a list a search or filter leaves empty (design system section 9): what to drop
/// so that something shows again ([drops], as the family reads them: the search word, a
/// filter group's name) and "Clear".
class NothingFound extends StatelessWidget {
  const NothingFound({super.key, this.drops = const [], required this.onClear});

  final List<String> drops;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.lookNothingFound,
              key: const ValueKey('nothingFound'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium),
          if (drops.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(l10n.lookNothingFoundTry(drops.join(', ')),
                key: const ValueKey('nothingFoundTry'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge),
          ],
          const SizedBox(height: 12),
          KritzelThemeScope.of(context).shapes.secondaryAction(ActionSpec(
              key: const ValueKey('nothingFoundClear'),
              label: l10n.lookFindClear,
              icon: KIcons.filterClear,
              rank: ActionRank.secondary,
              onPressed: onClear)),
        ],
      ),
    );
  }
}
