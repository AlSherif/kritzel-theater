// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../definitions/definitions.dart';
import '../../media/media.dart';
import 'kritzel_look.dart';
import 'kritzel_theme_scope.dart';

/// The look of one given [preset] for the subtree, whatever look the family chose (plan
/// look-setting): only for choosing the look, where each of the four is shown as itself (the
/// first-start question's cards, the settings' cards and preview). Screens never use it: a
/// screen can't choose a theme. It needs a `KritzelThemeScope` or a `PictureCacheScope` above
/// it. A preset the definitions lack (or definitions still loading) leaves the subtree in the
/// look around it.
///
/// With [drawsIn] what is built below draws in at the pace of a first visit (the chooser's
/// logos); else it is simply there. [graphite] is the family's choice for a preset with two
/// medium variants: `line` shows the line, every other choice the shaded variant.
class PresetLookScope extends ConsumerStatefulWidget {
  const PresetLookScope({
    super.key,
    required this.preset,
    this.graphite = GraphiteUse.random,
    this.drawsIn = false,
    required this.child,
  });

  final PresetId preset;
  final GraphiteUse graphite;
  final bool drawsIn;
  final Widget child;

  @override
  ConsumerState<PresetLookScope> createState() => _PresetLookScopeState();
}

class _PresetLookScopeState extends ConsumerState<PresetLookScope> {
  KritzelLook? _look;
  Object? _from;

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(lookCatalogProvider).value;
    final icons = ref.watch(iconLibraryProvider).value;
    if (catalog == null || !catalog.has(widget.preset)) return widget.child;
    final from =
        (catalog, icons, widget.preset, widget.graphite, widget.drawsIn);
    if (_look == null || from != _from) {
      _from = from;
      _look = KritzelLook.of(catalog, catalog.presetOrDefault(widget.preset),
          icons: icons,
          iconsLoaded: icons != null,
          graphite: widget.graphite,
          variant: widget.graphite == GraphiteUse.line
              ? GraphiteVariant.line
              : GraphiteVariant.shaded,
          drawIn: widget.drawsIn ? DrawIn.first : DrawIn.finished);
    }
    return LookScope(look: _look!, themed: true, child: widget.child);
  }
}
