// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/widgets/tile_label.dart';
import 'package:material_ui/material_ui.dart';

import '../../looks/looks.dart' show lookCatalogProvider;
import '../domain/stage_style.dart';
import 'stage_preview.dart';

/// The stage settings' body: the cue, caption, effects look and weather looks choices and the
/// live preview (on the theater's look definitions, [lookCatalogProvider]).
class StageSettingsSection extends ConsumerWidget {
  const StageSettingsSection({
    super.key,
    required this.cueStyle,
    required this.captionStyle,
    required this.effectsLook,
    this.weatherLooks = WeatherLooks.automatic,
    required this.livePreview,
    required this.onCue,
    required this.onCaption,
    required this.onEffectsLook,
    this.onWeatherLooks,
  });

  final SpeakerCueStyle cueStyle;
  final CaptionStyle captionStyle;
  final bool livePreview;
  final ValueChanged<SpeakerCueStyle> onCue;
  final ValueChanged<CaptionStyle> onCaption;

  /// How the effects are drawn: as the story says, or always paper or crayon (Decision 14 of
  /// plan script-author).
  final EffectsLook effectsLook;
  final ValueChanged<EffectsLook> onEffectsLook;

  /// Whether the scene looks colour the stage (plan scene-looks, Decision 6); the choice shows
  /// only with [onWeatherLooks].
  final WeatherLooks weatherLooks;
  final ValueChanged<WeatherLooks>? onWeatherLooks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final choices = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.speakerCueTitle, style: textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final style in SpeakerCueStyle.values)
              ChoiceTile(
                key: ValueKey('cue-${style.name}'),
                icon: _cueIcon(style),
                label: _cueLabel(l10n, style),
                selected: style == cueStyle,
                onTap: () => onCue(style),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(l10n.captionStyleTitle, style: textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (style, icon, label) in [
              (CaptionStyle.band, Icons.subtitles_outlined, l10n.captionBand),
              (
                CaptionStyle.bubble,
                Icons.chat_bubble_outline,
                l10n.captionBubble
              ),
            ])
              ChoiceTile(
                key: ValueKey('caption-${style.name}'),
                icon: icon,
                label: label,
                selected: style == captionStyle,
                onTap: () => onCaption(style),
                wide: true,
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(l10n.effectsLookTitle, style: textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (look, icon, label) in [
              (
                EffectsLook.automatic,
                Icons.auto_stories_outlined,
                l10n.effectsLookAutomatic
              ),
              (EffectsLook.paper, Icons.content_cut, l10n.effectsLookPaper),
              (EffectsLook.crayon, Icons.draw_outlined, l10n.effectsLookCrayon),
            ])
              ChoiceTile(
                key: ValueKey('effectsLook-${look.name}'),
                icon: icon,
                label: label,
                selected: look == effectsLook,
                onTap: () => onEffectsLook(look),
                wide: true,
              ),
          ],
        ),
        if (onWeatherLooks case final onWeatherLooks?) ...[
          const SizedBox(height: 16),
          Text(l10n.weatherLooksTitle, style: textTheme.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (looks, icon, label) in [
                (
                  WeatherLooks.automatic,
                  Icons.auto_stories_outlined,
                  l10n.weatherLooksAutomatic
                ),
                (
                  WeatherLooks.off,
                  Icons.format_color_reset,
                  l10n.weatherLooksOff
                ),
              ])
                ChoiceTile(
                  key: ValueKey('weatherLooks-${looks.name}'),
                  icon: icon,
                  label: label,
                  selected: looks == weatherLooks,
                  onTap: () => onWeatherLooks(looks),
                  wide: true,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(l10n.weatherLooksHint, style: textTheme.bodyMedium),
        ],
      ],
    );
    final preview = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.stagePreview, style: textTheme.titleLarge),
        const SizedBox(height: 8),
        StagePreview(
          cueStyle: cueStyle,
          captionStyle: captionStyle,
          weatherLooks: weatherLooks,
          looks: () => ref.read(lookCatalogProvider.future),
          animate: livePreview,
        ),
      ],
    );
    return LayoutBuilder(
      key: const ValueKey('stageSection'),
      builder: (context, constraints) => constraints.maxWidth >= 640
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: choices),
                const SizedBox(width: 16),
                Expanded(child: preview),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [choices, const SizedBox(height: 16), preview],
            ),
    );
  }

  static IconData _cueIcon(SpeakerCueStyle style) => switch (style) {
        SpeakerCueStyle.none => Icons.block,
        SpeakerCueStyle.glow => Icons.auto_awesome,
        SpeakerCueStyle.wiggle => Icons.vibration,
        SpeakerCueStyle.spotlight => Icons.highlight,
        SpeakerCueStyle.breathe => Icons.air,
        SpeakerCueStyle.hop => Icons.arrow_upward,
      };

  static String _cueLabel(AppLocalizations l10n, SpeakerCueStyle style) =>
      switch (style) {
        SpeakerCueStyle.none => l10n.cueNone,
        SpeakerCueStyle.glow => l10n.cueGlow,
        SpeakerCueStyle.wiggle => l10n.cueWiggle,
        SpeakerCueStyle.spotlight => l10n.cueSpotlight,
        SpeakerCueStyle.breathe => l10n.cueBreathe,
        SpeakerCueStyle.hop => l10n.cueHop,
      };
}

/// A big choice tile: icon above the label, highlighted when selected.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.wide = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: SizedBox(
        width: wide ? 156 : 96,
        height: 88,
        child: Material(
          color: selected ? scheme.primaryContainer : scheme.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
                color: selected ? scheme.primary : scheme.outlineVariant,
                width: selected ? 3 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon,
                      size: 32,
                      color: selected
                          ? scheme.onPrimaryContainer
                          : scheme.onSurface),
                  const SizedBox(height: 4),
                  TileLabel(label,
                      style: Theme.of(context).textTheme.labelLarge),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
