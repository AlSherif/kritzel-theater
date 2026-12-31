// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import 'glyph.dart';

/// The smallest touch target of a chip's remove button (and of the chip's height).
const removableChipTarget = 48.0;

/// A chip with a remove button whose touch target is [removableChipTarget] square (exploration
/// finding U26): the visible "×" stays small, and a tap next to it (on the label) never removes.
/// One look for the part chips, the AI's tag chips and the tag editor. With [onSelected] the
/// label toggles [selected]. [removeKey] keys the remove button (tests and drivers tap it).
class RemovableChip extends StatelessWidget {
  const RemovableChip({
    super.key,
    required this.label,
    required this.removeTooltip,
    required this.onRemove,
    this.removeKey,
    this.avatar,
    this.selected = false,
    this.onSelected,
    this.labelStyle,
  });

  final String label;
  final String removeTooltip;
  final VoidCallback onRemove;
  final Key? removeKey;
  final Widget? avatar;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onSelected = this.onSelected;
    final content = Padding(
      padding: const EdgeInsetsDirectional.only(start: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (avatar case final avatar?) ...[
            SizedBox.square(dimension: 20, child: avatar),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(label,
                overflow: TextOverflow.ellipsis,
                style: (labelStyle ?? theme.textTheme.titleSmall)?.copyWith(
                    color: selected
                        ? scheme.onSecondaryContainer
                        : scheme.onSurfaceVariant)),
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      selected: onSelected == null ? null : selected,
      child: Material(
        color: selected ? scheme.secondaryContainer : Colors.transparent,
        shape: StadiumBorder(
            side: BorderSide(
                color: selected ? scheme.secondaryContainer : scheme.outline)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: removableChipTarget),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: onSelected == null
                    ? content
                    : InkWell(
                        onTap: () => onSelected(!selected),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                              minHeight: removableChipTarget),
                          child: Center(widthFactor: 1, child: content),
                        ),
                      ),
              ),
              IconButton(
                key: removeKey,
                tooltip: removeTooltip,
                onPressed: onRemove,
                iconSize: 20,
                constraints: const BoxConstraints.tightFor(
                    width: removableChipTarget, height: removableChipTarget),
                padding: EdgeInsets.zero,
                icon: Glyph(GlyphId.close,
                    size: 20, colour: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
