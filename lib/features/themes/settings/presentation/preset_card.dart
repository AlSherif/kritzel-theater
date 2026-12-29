// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../components/components.dart';
import '../../definitions/definitions.dart';

/// A name in [languageCode], else English, else any, else [fallback].
String _nameIn(
        Map<String, String> names, String languageCode, String fallback) =>
    names[languageCode] ?? names['en'] ?? names.values.firstOrNull ?? fallback;

/// The second line of a preset's card (plan look-setting, Decision 3): its theme and its
/// medium by name ("Zeichenblock · Buntstift"); no age. A preset with two variants of its
/// medium (the grown-ups' graphite: "Bleistift, nur Linien" and "Bleistift, schattiert")
/// names the medium without its variant ("Bleistift").
String presetCaption(
    LookCatalog catalog, LookPreset preset, String languageCode) {
  final theme = catalog.theme(preset.theme);
  final medium = catalog.medium(preset.medium);
  var mediumName =
      medium == null ? null : _nameIn(medium.names, languageCode, medium.id);
  if (mediumName != null && preset.shadedMedium != null) {
    mediumName = mediumName.split(',').first.trim();
  }
  return [
    if (theme != null) _nameIn(theme.names, languageCode, theme.id),
    if (mediumName != null && mediumName.isNotEmpty) mediumName,
  ].join(' · ');
}

/// One look to choose (plan look-setting): the preset's logo, its name and its theme and
/// medium, shown in that preset's own look whatever the family chose. With [drawsIn] the logo
/// draws in once [started]; before that its place is empty and the card can already be
/// tapped.
class PresetCard extends ConsumerWidget {
  const PresetCard({
    super.key,
    required this.preset,
    required this.onTap,
    this.selected,
    this.drawsIn = false,
    this.started = true,
  });

  final LookPreset preset;
  final VoidCallback? onTap;

  /// Whether this is the family's look; null where none is chosen yet (the first start).
  final bool? selected;
  final bool drawsIn, started;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = Localizations.localeOf(context).languageCode;
    final catalog = ref.watch(lookCatalogProvider).value;
    final graphite = ref.watch(lookChoiceProvider.select((c) => c.graphite));
    return PresetLookScope(
      preset: preset.id,
      graphite: graphite,
      drawsIn: drawsIn,
      child: DrawnTile(
        label: preset.nameFor(language),
        caption:
            catalog == null ? null : presetCaption(catalog, preset, language),
        selected: selected,
        onTap: onTap,
        picture: !started
            ? const SizedBox.expand()
            : LayoutBuilder(
                builder: (context, box) => Center(
                    child: DrawnLogo(
                        size: math.max(24,
                            math.min(box.maxWidth, box.maxHeight) * 0.92)))),
      ),
    );
  }
}

/// The four cards in a grid that fills [width]: two beside each other, four where they fit
/// ([wide]). Each card is [tileHeight] high.
class PresetGrid extends StatelessWidget {
  const PresetGrid({
    super.key,
    required this.presets,
    required this.width,
    required this.tileHeight,
    required this.wide,
    required this.card,
  });

  final List<LookPreset> presets;
  final double width, tileHeight;
  final bool wide;
  final Widget Function(int index, LookPreset preset) card;

  static const gap = 12.0;

  @override
  Widget build(BuildContext context) {
    final columns = wide ? math.max(1, presets.length) : 2;
    final tileWidth = (width - gap * (columns - 1)) / columns;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      alignment: WrapAlignment.center,
      children: [
        for (final (i, preset) in presets.indexed)
          SizedBox(
              // a hair narrower, so rounding never breaks the row
              width: tileWidth.floorToDouble(),
              height: tileHeight,
              child: card(i, preset)),
      ],
    );
  }
}

/// Reports a failed save of the look's choice or memory: the change stays for this app run,
/// and the error goes where the app's errors go (never logged; architecture §8).
void reportLookSave(Future<void> save, String what) {
  save.catchError((Object error, StackTrace stack) {
    FlutterError.reportError(FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'themes',
      context: ErrorDescription('while saving $what'),
    ));
  });
}
