// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../components/components.dart';
import '../../definitions/definitions.dart';
import 'preset_card.dart';

/// The settings section "Look" (plan look-setting, T2; design system section 2): the four
/// looks as cards, each in its own look, the chosen one marked; a preview tile in the chosen
/// look; for a look with two pencil variants (the grown-ups' graphite) the four pencil
/// choices; "Less motion" with what it does (it also follows the device) and "Sounds". Every
/// change shows at once on every open screen and is saved; nothing here touches the story
/// audience. The screen around it is the shell's, behind the settings' parent gate.
class LookSettingsSection extends ConsumerWidget {
  const LookSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final k = componentScaleOf(context);
    final choice = ref.watch(lookChoiceProvider);
    final catalog = ref.watch(lookCatalogProvider).value;
    final current = ref.watch(currentPresetProvider);
    final presets = catalog?.presets ?? const <LookPreset>[];
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);

    void choose(LookChoice next) => reportLookSave(
        ref.read(lookChoiceProvider.notifier).choose(next), 'the look');

    Widget section({required String key, required List<Widget> children}) =>
        Card(
          key: ValueKey(key),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section(key: 'lookPresets', children: [
          Text(l10n.lookPresetsHeading, style: textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(l10n.lookPresetsHint),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) => PresetGrid(
              presets: presets,
              width: box.maxWidth,
              tileHeight: 104 + 48 * textScale * math.min(k, 1.4),
              wide: box.maxWidth >= 560,
              card: (_, preset) => PresetCard(
                key: ValueKey('lookPreset-${preset.id.id}'),
                preset: preset,
                selected: preset.id == current.id,
                onTap: () => choose(choice.copyWith(preset: preset.id)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // said once, by the preview itself
          ExcludeSemantics(
              child: Text(l10n.lookPreview, style: textTheme.titleMedium)),
          const SizedBox(height: 8),
          _Preview(preset: current.id, graphite: choice.graphite),
        ]),
        if (current.shadedMedium != null) ...[
          const SizedBox(height: 12),
          section(key: 'lookPencil', children: [
            Text(l10n.lookPencilHeading, style: textTheme.titleLarge),
            RadioGroup<GraphiteUse>(
              groupValue: choice.graphite,
              onChanged: (use) {
                if (use != null) choose(choice.copyWith(graphite: use));
              },
              child: Column(children: [
                for (final (use, title, hint) in [
                  (GraphiteUse.line, l10n.lookPencilLine, null),
                  (GraphiteUse.shaded, l10n.lookPencilShaded, null),
                  (
                    GraphiteUse.byContent,
                    l10n.lookPencilByContent,
                    l10n.lookPencilByContentHint
                  ),
                  (
                    GraphiteUse.random,
                    l10n.lookPencilRandom,
                    l10n.lookPencilRandomHint
                  ),
                ])
                  RadioListTile<GraphiteUse>(
                    key: ValueKey('lookPencil-${use.name}'),
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: 64,
                    value: use,
                    title: Text(title),
                    subtitle: hint == null ? null : Text(hint),
                  ),
              ]),
            ),
          ]),
        ],
        const SizedBox(height: 12),
        section(key: 'lookSwitches', children: [
          SwitchListTile(
            key: const ValueKey('lookLessMotion'),
            contentPadding: EdgeInsets.zero,
            value: choice.lessMotion,
            title: Text(l10n.lookLessMotion, style: textTheme.titleLarge),
            subtitle: Text(l10n.lookLessMotionHint),
            onChanged: (on) => choose(choice.copyWith(lessMotion: on)),
          ),
          const Divider(height: 24),
          SwitchListTile(
            key: const ValueKey('lookSounds'),
            contentPadding: EdgeInsets.zero,
            value: choice.sounds,
            title: Text(l10n.lookSounds, style: textTheme.titleLarge),
            subtitle: Text(l10n.lookSoundsHint),
            onChanged: (on) => choose(choice.copyWith(sounds: on)),
          ),
        ]),
      ],
    );
  }
}

/// A piece of the app in the chosen look: its ground, its logo, the app's name as it writes
/// it and a primary action. Only looked at: nothing in it can be taken, and the screen reader
/// hears one label.
class _Preview extends StatelessWidget {
  const _Preview({required this.preset, required this.graphite});

  final PresetId preset;
  final GraphiteUse graphite;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final k = componentScaleOf(context);
    return Semantics(
      key: const ValueKey('lookPreview'),
      container: true,
      label: l10n.lookPreview,
      image: true,
      // a picture of the look: no touch, no focus (keyboard, switch access), one label
      child: ExcludeSemantics(
        child: ExcludeFocus(
            child: IgnorePointer(
          child: PresetLookScope(
            // a new look draws its preview anew
            key: ValueKey('lookPreview-${preset.id}-${graphite.name}'),
            preset: preset,
            graphite: graphite,
            // a preview, not a screen: its pieces stay near a phone's size on a tablet
            child: ComponentScale(
              scale: math.min(k, 1.15),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: PaperGround(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        DrawnLogo(size: 84 * math.min(k, 1.15)),
                        ConstrainedBox(
                          constraints:
                              BoxConstraints(maxWidth: 300 * math.min(k, 1.15)),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              WrittenText(l10n.appTitle,
                                  size: WrittenSize.title),
                              const SizedBox(height: 8),
                              KritzelButton(
                                  label: l10n.homePlayStory,
                                  icon: KIcons.storyPlay,
                                  onPressed: () {}),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        )),
      ),
    );
  }
}
