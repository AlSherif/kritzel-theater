// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../definitions/definitions.dart' show LookEvent;
import '../../../media/media.dart' show hashText;
import '../../domain/icon_id.dart';
import '../kritzel_theme_scope.dart';
import '../parts.dart';
import '../specs.dart';
import '../written_text.dart';
import 'action_box.dart';
import 'shape_language.dart';
import 'tab_box.dart';

/// Nachtmarker's shapes (design system section 3): marker and neon on a dark wall. The
/// primary action is a written neon label with its mark and no box, the secondary a smaller
/// one in another neon colour; sheets and dialogs are dark panels with a neon line at the
/// top; tabs are neon words, the chosen one underlined; a filter in use is an underlined neon
/// word.
final class NeonMarks implements ShapeLanguage {
  const NeonMarks();

  static const _primary = ActionMetrics(
      minHeight: 64,
      cap: 344,
      padding: EdgeInsets.fromLTRB(8, 8, 8, 8),
      iconSize: 46,
      gap: 10);
  static const _secondary = ActionMetrics(
      minHeight: 48,
      cap: 300,
      padding: EdgeInsets.fromLTRB(6, 6, 6, 6),
      iconSize: 32,
      gap: 8);
  static const _small = ActionMetrics(
      minHeight: 48,
      cap: 180,
      padding: EdgeInsets.fromLTRB(6, 6, 6, 6),
      iconSize: 26,
      gap: 5);

  @override
  bool get drawnUnderline => true;

  @override
  Widget primaryAction(ActionSpec spec) => Builder(builder: (context) {
        final c = KritzelThemeScope.of(context).colours;
        return ActionBox(
          spec: spec,
          metrics: _primary,
          label: ActionLabel.written(WrittenSize.label, c.colour(0)),
          background: null,
          icon: plainIcon(spec),
        );
      });

  @override
  Widget secondaryAction(ActionSpec spec) => Builder(builder: (context) {
        final c = KritzelThemeScope.of(context).colours;
        final colour = c.colour(3);
        return ActionBox(
          spec: spec,
          metrics: _secondary,
          label: ActionLabel.written(WrittenSize.small, colour),
          background: null,
          icon: plainIcon(spec, colour: colour),
        );
      });

  @override
  Widget smallAction(ActionSpec spec, {bool compact = false, Widget? badge}) =>
      Builder(builder: (context) {
        final c = KritzelThemeScope.of(context).colours;
        final colour = c.colour(hashText(spec.label) % 2 == 0 ? 0 : 3);
        return ActionBox(
          spec: spec,
          metrics: _small,
          label: ActionLabel.reading(Theme.of(context)
              .textTheme
              .labelLarge!
              .copyWith(color: Color(colour))),
          compactLabel: compact ? spec.label : null,
          badge: badge,
          background: null,
          icon: plainIcon(spec, colour: colour),
        );
      });

  @override
  double actionWidth(BuildContext context, ActionSpec spec,
      {bool small = false}) {
    final c = KritzelThemeScope.of(context).colours;
    if (small) {
      return ActionBox.naturalWidth(context, spec, _small,
          ActionLabel.reading(Theme.of(context).textTheme.labelLarge!));
    }
    return spec.rank == ActionRank.primary
        ? ActionBox.naturalWidth(context, spec, _primary,
            ActionLabel.written(WrittenSize.label, c.ink))
        : ActionBox.naturalWidth(context, spec, _secondary,
            ActionLabel.written(WrittenSize.small, c.ink));
  }

  @override
  Widget surface(SurfaceKind kind, Widget child) => Builder(builder: (context) {
        final k = componentScaleOf(context);
        final c = KritzelThemeScope.of(context).colours;
        final large = kind == SurfaceKind.sheet || kind == SurfaceKind.dialog;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: Color(c.surface),
            borderRadius: BorderRadius.circular(large ? 6 : 4),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x99000000),
                  blurRadius: 14,
                  offset: Offset(0, 3))
            ],
          ),
          child: Stack(children: [
            // the neon line along the top
            Positioned(
                top: 0,
                left: 6,
                right: 6,
                child: DrawnLine(
                    colour: c.colour(switch (kind) {
                      SurfaceKind.sheet => 0,
                      SurfaceKind.dialog => 1,
                      SurfaceKind.card => 3,
                      SurfaceKind.note => 2,
                    }),
                    seed: 80 + kind.index,
                    weight: large ? 1.5 : 1)),
            Padding(
                padding: EdgeInsets.fromLTRB(
                    (large ? 20 : 12) * k,
                    large ? 22 : 15,
                    (large ? 20 : 12) * k,
                    (large ? 18 : 11) * k),
                child: DefaultTextStyle.merge(
                    style: TextStyle(color: Color(c.ink)), child: child)),
          ]),
        );
      });

  @override
  Widget tab(TabSpec spec,
          {required int index,
          required bool selected,
          required VoidCallback onTap,
          Axis axis = Axis.horizontal}) =>
      Builder(builder: (context) {
        final c = KritzelThemeScope.of(context).colours;
        final colour = c.colour(index);
        return TabBox(
          spec: spec,
          selected: selected,
          onTap: onTap,
          axis: axis,
          labelColour: colour,
          iconColour: colour,
          restOpacity: 0.62,
          underline: DrawnLine(colour: colour, seed: 90 + index, weight: 1.5),
        );
      });

  @override
  Widget filterMark(
          {required String label,
          required String removeLabel,
          required VoidCallback onRemove}) =>
      Builder(builder: (context) {
        final k = componentScaleOf(context);
        final c = KritzelThemeScope.of(context).colours;
        final colour = c.colour(hashText(label) % 4);
        return Pressable(
          label: removeLabel,
          sound: LookEvent.filterMark,
          onPressed: onRemove,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Stack(children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge!
                              .copyWith(color: Color(colour)))),
                  SizedBox(width: 6 * k),
                  DrawnIcon(KIcons.close, size: 18 * k, colour: colour),
                ]),
              ),
              Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: DrawnLine(
                      colour: colour, seed: hashText(label), height: 8)),
            ]),
          ),
        );
      });
}
