// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/icon_id.dart';
import 'kritzel_theme_scope.dart';
import 'parts.dart';
import 'specs.dart';
import 'written_text.dart';

/// One thing's page in three zones (design system section 9; usability round 5): what it is
/// ([picture] and [about]), what it belongs to ([belongsTo]) and what you can do ([primary],
/// [actions], and the less used ones in [more] under "⋯"; a thing without a first thing to do
/// has no [primary]). The zones sit under the picture when the page is narrow and beside it
/// when it is wide.
class ItemPage extends StatelessWidget {
  const ItemPage({
    super.key,
    required this.picture,
    required this.about,
    required this.belongsTo,
    this.primary,
    this.actions = const [],
    this.more = const [],
  });

  final Widget picture, about;
  final List<Widget> belongsTo;
  final ActionSpec? primary;
  final List<ActionSpec> actions, more;

  /// From this width on the zones sit beside the picture.
  static const wideFrom = 600.0;

  @override
  Widget build(BuildContext context) {
    final k = componentScaleOf(context);
    final l10n = AppLocalizations.of(context);
    final shapes = KritzelThemeScope.of(context).shapes;
    final gap = SizedBox(height: 14 * k);
    final doing = Column(
      key: const ValueKey('itemPageActions'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (primary case final first?) shapes.primaryAction(first),
        if (actions.isNotEmpty || more.isNotEmpty) ...[
          if (primary != null) SizedBox(height: 8 * k),
          Wrap(
            spacing: 10 * k,
            runSpacing: 6 * k,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final a in actions) shapes.secondaryAction(a),
              if (more.isNotEmpty)
                PopupMenuButton<int>(
                  key: const ValueKey('itemPageMore'),
                  tooltip: l10n.lookMore,
                  onSelected: (i) => more[i].onPressed?.call(),
                  itemBuilder: (context) => [
                    for (var i = 0; i < more.length; i++)
                      PopupMenuItem(
                        key: more[i].key,
                        value: i,
                        enabled: more[i].onPressed != null,
                        child: Row(children: [
                          if (more[i].icon != null) ...[
                            DrawnIcon(more[i].icon!, size: 26),
                            const SizedBox(width: 10),
                          ],
                          Flexible(child: Text(more[i].label)),
                        ]),
                      ),
                  ],
                  child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      child: Center(
                          widthFactor: 1,
                          child: DrawnIcon(KIcons.more, size: 30 * k))),
                ),
            ],
          ),
        ],
      ],
    );
    final zones = <Widget>[
      KeyedSubtree(key: const ValueKey('itemPageAbout'), child: about),
      if (belongsTo.isNotEmpty) ...[
        gap,
        KeyedSubtree(
            key: const ValueKey('itemPageBelongsTo'),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < belongsTo.length; i++) ...[
                    if (i > 0) SizedBox(height: 8 * k),
                    belongsTo[i],
                  ],
                ])),
      ],
      gap,
      doing,
    ];
    return LayoutBuilder(builder: (context, box) {
      final pad = EdgeInsets.all(16 * k);
      if (box.maxWidth >= wideFrom) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
                flex: 5,
                child: Padding(
                    padding: pad,
                    child: SizedBox(
                        key: const ValueKey('itemPagePicture'),
                        height: box.maxHeight.isFinite
                            ? math.max(160, box.maxHeight - pad.vertical)
                            : 320 * k,
                        child: picture))),
            Expanded(
              flex: 6,
              child: SingleChildScrollView(
                padding: pad,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: zones),
              ),
            ),
          ],
        );
      }
      return SingleChildScrollView(
        padding: pad,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
                key: const ValueKey('itemPagePicture'),
                height: box.maxHeight.isFinite
                    ? math.max(160, box.maxHeight * 0.42)
                    : 320 * k,
                child: picture),
            gap,
            ...zones,
          ],
        ),
      );
    });
  }
}

/// "Made from" or "Made into" as a row of the real things (design system section 9): a label,
/// the [items] side by side (the row scrolls) and, with [onAll], a way to all of them.
class RelationRow extends StatelessWidget {
  const RelationRow({
    super.key,
    required this.label,
    required this.items,
    this.onAll,
  });

  final String label;
  final List<Widget> items;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    final k = componentScaleOf(context);
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
              child: Semantics(
                  header: true,
                  child: Text(label, style: theme.textTheme.titleMedium))),
          if (onAll != null)
            Pressable(
              key: const ValueKey('relationRowAll'),
              label: '${l10n.lookShowAll}: $label',
              onPressed: onAll,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(l10n.lookShowAll, style: theme.textTheme.labelLarge),
                DrawnIcon(KIcons.chevron, size: 24 * k),
              ]),
            ),
        ]),
        SizedBox(
          height: 96 * k,
          // every item is built, also one past the edge: the rows are short, and a screen
          // reader or a search for a thing must find it without scrolling first
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) SizedBox(width: 10 * k),
                SizedBox(width: 96 * k, height: 96 * k, child: items[i]),
              ],
            ]),
          ),
        ),
      ],
    );
  }
}

/// One step of a chain (design system section 9; one tap, "Made together"): waiting, running,
/// done, already there, partly, failed or open, each with its own drawn mark and its name for
/// the screen reader (colour never carries the state alone), a [detail], a way into what it
/// made ([onOpen]) and an [action] (an open step's, a failed step's "again").
class StepRow extends StatelessWidget {
  const StepRow({
    super.key,
    required this.label,
    required this.state,
    this.detail,
    this.onOpen,
    this.action,
  });

  final String label;
  final StepStatus state;
  final String? detail;
  final VoidCallback? onOpen;
  final ActionSpec? action;

  /// The mark of a state.
  static IconId markOf(StepStatus state) => switch (state) {
        StepStatus.waiting => KIcons.waiting,
        StepStatus.running => KIcons.refresh,
        StepStatus.done => KIcons.doneCircle,
        StepStatus.alreadyThere => KIcons.done,
        StepStatus.partly => KIcons.warning,
        StepStatus.failed => KIcons.error,
        StepStatus.open => KIcons.forward,
      };

  /// The state's name.
  static String nameOf(AppLocalizations l10n, StepStatus state) =>
      switch (state) {
        StepStatus.waiting => l10n.lookStepWaiting,
        StepStatus.running => l10n.lookStepRunning,
        StepStatus.done => l10n.lookStepDone,
        StepStatus.alreadyThere => l10n.lookStepAlreadyThere,
        StepStatus.partly => l10n.lookStepPartly,
        StepStatus.failed => l10n.lookStepFailed,
        StepStatus.open => l10n.lookStepOpen,
      };

  @override
  Widget build(BuildContext context) {
    final k = componentScaleOf(context);
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final shapes = KritzelThemeScope.of(context).shapes;
    final name = nameOf(l10n, state);
    final quiet = state == StepStatus.waiting;
    final row = Row(
      children: [
        SizedBox.square(
          dimension: 36 * k,
          child: state == StepStatus.running &&
                  !MediaQuery.disableAnimationsOf(context)
              ? Padding(
                  padding: EdgeInsets.all(6 * k),
                  child: const CircularProgressIndicator(strokeWidth: 3))
              : DrawnIcon(markOf(state), size: 36 * k),
        ),
        SizedBox(width: 12 * k),
        Expanded(
          child: Opacity(
            opacity: quiet ? 0.7 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: theme.textTheme.titleMedium),
                Text(detail == null ? name : '$name · $detail',
                    style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ),
        if (onOpen != null && action == null)
          DrawnIcon(KIcons.chevron, size: 28 * k),
      ],
    );
    final info = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: onOpen == null
          ? Semantics(
              container: true,
              label: '$label, ${detail == null ? name : '$name, $detail'}',
              child: ExcludeSemantics(child: row))
          : Pressable(
              key: const ValueKey('stepRowOpen'),
              label: '$label, ${detail == null ? name : '$name, $detail'}',
              onPressed: onOpen,
              minHeight: 56,
              child: row),
    );
    if (action == null) return info;
    return LayoutBuilder(builder: (context, box) {
      // the action beside the step when both fit, else under it
      final wanted = shapes.actionWidth(
          context,
          ActionSpec(
              label: action!.label,
              icon: action!.icon,
              onPressed: action!.onPressed,
              rank: ActionRank.secondary));
      final button = shapes.secondaryAction(action!);
      if (box.maxWidth - wanted >= 200 * k) {
        return Row(children: [
          Expanded(child: info),
          SizedBox(width: 8 * k),
          button,
        ]);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          info,
          Align(alignment: AlignmentDirectional.centerEnd, child: button),
        ],
      );
    });
  }
}

/// One thing in a row of links ("Made from", "Made into", "Used in"; ADR-0033): its small
/// [picture] (or [placeholder], the drawn icon of its kind, when it has none) over its
/// [title], on the look's card. With [onOpen] a tap opens the thing's page; without, it only
/// names it. At least 48 points high and wide.
class LinkTile extends StatelessWidget {
  const LinkTile({
    super.key,
    required this.title,
    this.picture,
    this.placeholder,
    this.onOpen,
  });

  final String title;
  final Widget? picture;

  /// What stands for the thing without a [picture]; null: the mark of a picture.
  final Widget? placeholder;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final card = ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: KritzelThemeScope.of(context).shapes.surface(
          SurfaceKind.card,
          Padding(
            padding: const EdgeInsets.all(4),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: picture ??
                        placeholder ??
                        const DrawnIcon(KIcons.pictures, size: 36),
                  ),
                ),
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall),
              ],
            ),
          )),
    );
    return onOpen == null
        ? Semantics(label: title, excludeSemantics: true, child: card)
        : Pressable(
            label: l10n.linkOpen(title), onPressed: onOpen, child: card);
  }
}
