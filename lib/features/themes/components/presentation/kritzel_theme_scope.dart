// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../definitions/definitions.dart';
import '../../media/media.dart';
import '../data/bundled_icons.dart';
import '../domain/icon_library.dart';
import 'kritzel_look.dart';

IconLibrary? _bundledIcons;

/// The icon forms and logos. The bundled files are read once per app run and kept when they
/// read without a problem; the library is kept, not its Future (see `lookCatalogProvider`).
final iconLibraryProvider = FutureProvider<IconLibrary>((ref) async {
  if (_bundledIcons case final cached?) return cached;
  final library = await loadBundledIcons();
  if (library.problems.isEmpty) _bundledIcons = library;
  return library;
});

/// The scope at the app's root (plan theme-components, Decision 2): it carries the family's
/// preset as a [KritzelLook] for every component below, the scope of the drawn pictures
/// ([PictureCacheScope]) and the family's "less motion". Put it above `MaterialApp` and give
/// the app [KritzelThemeScope.of]`(context).material` as its theme. A screen can't choose a
/// theme; the one exception is `ParentAreaScope`.
class KritzelThemeScope extends ConsumerWidget {
  const KritzelThemeScope({super.key, required this.child});

  final Widget child;

  /// The look of the nearest scope.
  static KritzelLook of(BuildContext context) {
    final look = maybeOf(context);
    assert(look != null,
        'No KritzelThemeScope above this widget: put one at the app\'s root.');
    return look!;
  }

  static KritzelLook? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LookMarker>()?.look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preset = ref.watch(currentPresetProvider);
    final catalog = ref.watch(lookCatalogProvider).value;
    final icons = ref.watch(iconLibraryProvider);
    final choice = ref.watch(lookChoiceProvider);
    return PictureCacheScope(
      look: preset.id,
      lessMotion: choice.lessMotion,
      child: _Looks(
        catalog: catalog,
        preset: preset,
        icons: icons.value,
        graphite: choice.graphite,
        child: child,
      ),
    );
  }
}

/// Keeps the look (and with it the read icons and the Material theme) while its inputs stay
/// the same.
class _Looks extends StatefulWidget {
  const _Looks({
    required this.catalog,
    required this.preset,
    required this.icons,
    required this.graphite,
    required this.child,
  });

  final LookCatalog? catalog;
  final LookPreset preset;
  final IconLibrary? icons;
  final GraphiteUse graphite;
  final Widget child;

  @override
  State<_Looks> createState() => _LooksState();
}

class _LooksState extends State<_Looks> {
  late KritzelLook _look = _make();

  KritzelLook _make() => KritzelLook.of(
        widget.catalog,
        widget.preset,
        icons: widget.icons,
        iconsLoaded: widget.icons != null,
        graphite: widget.graphite,
        // a fixed choice shows at once; by content and at random wait for the screen's visit
        variant: widget.graphite == GraphiteUse.line
            ? GraphiteVariant.line
            : GraphiteVariant.shaded,
      );

  @override
  void didUpdateWidget(_Looks old) {
    super.didUpdateWidget(old);
    if (!identical(old.catalog, widget.catalog) ||
        !identical(old.preset, widget.preset) ||
        !identical(old.icons, widget.icons) ||
        old.graphite != widget.graphite) {
      _look = _make();
    }
  }

  @override
  Widget build(BuildContext context) =>
      _LookMarker(look: _look, child: widget.child);
}

/// An [InheritedTheme], so a popup menu opened below a [LookScope] or the parents' area draws
/// its items in that look (menus carry the inherited themes of their button into their route).
class _LookMarker extends InheritedTheme {
  const _LookMarker({required this.look, required super.child});

  final KritzelLook look;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      _LookMarker(look: look, child: child);

  @override
  bool updateShouldNotify(_LookMarker old) => !identical(old.look, look);
}

/// A given [look] for the components below, without providers: for the developer gallery, the
/// tests and `ParentAreaScope`. It needs a [PictureCacheScope] above it. With [themed] it also
/// gives the subtree the look's Material theme.
class LookScope extends StatelessWidget {
  const LookScope({
    super.key,
    required this.look,
    this.themed = false,
    required this.child,
  });

  final KritzelLook look;
  final bool themed;
  final Widget child;

  @override
  Widget build(BuildContext context) => _LookMarker(
        look: look,
        child: themed ? Theme(data: look.material, child: child) : child,
      );
}

/// The fixed look of the area behind the parent gate (design system section 1; batch question
/// 5): the grown-ups' preset with graphite as line only, whatever look the family chose. A
/// catalog without the grown-ups' preset leaves the subtree as it is.
class ParentAreaScope extends ConsumerStatefulWidget {
  const ParentAreaScope({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ParentAreaScope> createState() => _ParentAreaScopeState();
}

class _ParentAreaScopeState extends ConsumerState<ParentAreaScope> {
  KritzelLook? _look;
  Object? _from;

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(lookCatalogProvider).value;
    final icons = ref.watch(iconLibraryProvider).value;
    if (catalog == null || !catalog.has(PresetId.grown)) {
      // the same shape as below, so the area's state stays when the definitions arrive
      final around = KritzelThemeScope.maybeOf(context);
      if (around == null) return widget.child;
      return LookScope(look: around, themed: true, child: widget.child);
    }
    final from = (catalog, icons);
    if (_look == null || from != _from) {
      _from = from;
      _look = KritzelLook.of(catalog, catalog.presetOrDefault(PresetId.grown),
          icons: icons,
          iconsLoaded: icons != null,
          graphite: GraphiteUse.line,
          variant: GraphiteVariant.line);
    }
    return LookScope(look: _look!, themed: true, child: widget.child);
  }
}

/// How much larger than on a phone the components are drawn (plan theme-components, Decision
/// 9): they grow with the screen's shorter side up to 1.7 times, then the ground shows. A
/// [ComponentScale] above sets it (the gallery, a golden board).
double componentScaleOf(BuildContext context) {
  final fixed =
      context.dependOnInheritedWidgetOfExactType<ComponentScale>()?.scale;
  if (fixed != null) return fixed;
  final size = MediaQuery.sizeOf(context);
  return (math.min(size.width, size.height) / 390).clamp(1.0, 1.7);
}

/// Fixes the components' scale for a subtree.
class ComponentScale extends InheritedWidget {
  const ComponentScale({super.key, required this.scale, required super.child});

  final double scale;

  @override
  bool updateShouldNotify(ComponentScale old) => old.scale != scale;
}
