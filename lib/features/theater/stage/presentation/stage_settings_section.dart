// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show
        DrawnTile,
        IconId,
        KIcons,
        PresetLookScope,
        componentScaleOf,
        currentPresetProvider,
        lookChoiceProvider;
import 'package:material_ui/material_ui.dart';

import '../../captions/captions.dart'
    show CaptionBackground, CaptionStyle, captionFontOf, stageDressProvider;
import '../../looks/looks.dart' show lookCatalogProvider;
import '../domain/stage_style.dart';
import 'stage_preview.dart';

/// The stage settings' body: the cue, caption style, caption font, caption background,
/// effects look and weather looks choices as the look's tiles, and the live preview (on the
/// theater's look definitions, [lookCatalogProvider]). The preview shows the family's look,
/// not the parents' area's: its captions are what a show will show.
class StageSettingsSection extends ConsumerWidget {
  const StageSettingsSection({
    super.key,
    required this.cueStyle,
    required this.captionStyle,
    this.captionFont,
    this.captionBackground = CaptionBackground.soft,
    required this.effectsLook,
    this.weatherLooks = WeatherLooks.automatic,
    required this.livePreview,
    required this.onCue,
    required this.onCaption,
    this.onCaptionFont,
    this.onCaptionBackground,
    required this.onEffectsLook,
    this.onWeatherLooks,
  });

  final SpeakerCueStyle cueStyle;
  final CaptionStyle captionStyle;
  final bool livePreview;
  final ValueChanged<SpeakerCueStyle> onCue;
  final ValueChanged<CaptionStyle> onCaption;

  /// The caption font's family (null: "As the look") and the caption background (plan
  /// design-settings-theater, Decisions 1 and 5); each choice shows only with its callback.
  final String? captionFont;
  final ValueChanged<String?>? onCaptionFont;
  final CaptionBackground captionBackground;
  final ValueChanged<CaptionBackground>? onCaptionBackground;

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
    final dress = ref.watch(stageDressProvider);
    final fonts = dress.captionFonts(context);
    final font = captionFontOf(captionFont, fonts);

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
              header: true, child: Text(text, style: textTheme.titleLarge)),
        );
    Widget row(List<Widget> tiles) =>
        Wrap(spacing: 8, runSpacing: 8, children: tiles);

    final choices = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(l10n.speakerCueTitle),
        row([
          for (final style in SpeakerCueStyle.values)
            StageChoiceTile(
              key: ValueKey('cue-${style.name}'),
              icon: _cueIcon(style),
              label: _cueLabel(l10n, style),
              selected: style == cueStyle,
              onTap: () => onCue(style),
            ),
        ]),
        const SizedBox(height: 16),
        heading(l10n.captionStyleTitle),
        row([
          for (final (style, icon, label) in [
            (CaptionStyle.band, KIcons.captions, l10n.captionBand),
            (CaptionStyle.bubble, KIcons.bubble, l10n.captionBubble),
          ])
            StageChoiceTile(
              key: ValueKey('caption-${style.name}'),
              icon: icon,
              label: label,
              selected: style == captionStyle,
              onTap: () => onCaption(style),
              wide: true,
            ),
        ]),
        if (onCaptionFont case final onCaptionFont?) ...[
          const SizedBox(height: 16),
          heading(l10n.captionFontTitle),
          row([
            StageChoiceTile(
              key: const ValueKey('captionFont-look'),
              sample: const _FontSample(null),
              label: l10n.captionFontAsLook,
              selected: font == null,
              onTap: () => onCaptionFont(null),
              wide: true,
            ),
            for (final family in fonts)
              StageChoiceTile(
                key: ValueKey('captionFont-$family'),
                sample: _FontSample(family),
                label: fontNameOf(family),
                selected: font == family,
                onTap: () => onCaptionFont(family),
                wide: true,
              ),
          ]),
        ],
        if (onCaptionBackground case final onCaptionBackground?) ...[
          const SizedBox(height: 16),
          heading(l10n.captionBackgroundTitle),
          row([
            for (final (background, icon, label) in [
              (
                CaptionBackground.soft,
                KIcons.captions,
                l10n.captionBackgroundSoft
              ),
              (
                CaptionBackground.solid,
                KIcons.paper,
                l10n.captionBackgroundSolid
              ),
              (
                CaptionBackground.textOnly,
                KIcons.describe,
                l10n.captionBackgroundTextOnly
              ),
            ])
              StageChoiceTile(
                key: ValueKey('captionBackground-${background.name}'),
                icon: icon,
                label: label,
                selected: background == captionBackground,
                onTap: () => onCaptionBackground(background),
                wide: true,
              ),
          ]),
          const SizedBox(height: 4),
          Text(l10n.captionBackgroundTextOnlyHint,
              key: const ValueKey('captionBackgroundHint'),
              style: textTheme.bodyMedium),
        ],
        const SizedBox(height: 16),
        heading(l10n.effectsLookTitle),
        row([
          for (final (look, icon, label) in [
            (EffectsLook.automatic, KIcons.stories, l10n.effectsLookAutomatic),
            (EffectsLook.paper, KIcons.figureCut, l10n.effectsLookPaper),
            (EffectsLook.crayon, KIcons.brush, l10n.effectsLookCrayon),
          ])
            StageChoiceTile(
              key: ValueKey('effectsLook-${look.name}'),
              icon: icon,
              label: label,
              selected: look == effectsLook,
              onTap: () => onEffectsLook(look),
              wide: true,
            ),
        ]),
        if (onWeatherLooks case final onWeatherLooks?) ...[
          const SizedBox(height: 16),
          heading(l10n.weatherLooksTitle),
          row([
            for (final (looks, icon, label) in [
              (
                WeatherLooks.automatic,
                KIcons.stories,
                l10n.weatherLooksAutomatic
              ),
              (WeatherLooks.off, KIcons.noColour, l10n.weatherLooksOff),
            ])
              StageChoiceTile(
                key: ValueKey('weatherLooks-${looks.name}'),
                icon: icon,
                label: label,
                selected: looks == weatherLooks,
                onTap: () => onWeatherLooks(looks),
                wide: true,
              ),
          ]),
          const SizedBox(height: 4),
          Text(l10n.weatherLooksHint, style: textTheme.bodyMedium),
        ],
      ],
    );
    final choice = ref.watch(lookChoiceProvider);
    final preview = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(l10n.stagePreview),
        // the family's look, whatever the area around it shows
        PresetLookScope(
          preset: ref.watch(currentPresetProvider).id,
          graphite: choice.graphite,
          child: StagePreview(
            cueStyle: cueStyle,
            captionStyle: captionStyle,
            captionBackground: captionBackground,
            captionFont: font,
            dress: dress,
            weatherLooks: weatherLooks,
            looks: () => ref.read(lookCatalogProvider.future),
            animate: livePreview,
          ),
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

  static IconId _cueIcon(SpeakerCueStyle style) => switch (style) {
        SpeakerCueStyle.none => KIcons.none,
        SpeakerCueStyle.glow => KIcons.surprise,
        SpeakerCueStyle.wiggle => KIcons.shake,
        SpeakerCueStyle.spotlight => KIcons.spotlight,
        SpeakerCueStyle.breathe => KIcons.wind,
        SpeakerCueStyle.hop => KIcons.up,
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

/// A font family's name as a family reads it: `PermanentMarker` → "Permanent Marker".
String fontNameOf(String family) =>
    family.replaceAllMapped(RegExp(r'(?<=[a-z])(?=[A-Z])'), (match) => ' ');

/// Two letters in a caption font ([family]; null: the look's reading font).
class _FontSample extends StatelessWidget {
  const _FontSample(this.family);

  final String? family;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('Aa',
            textScaler: TextScaler.noScaling,
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(fontFamily: family, height: 1)),
      );
}

/// A big choice tile of the stage settings: the look's drawn icon (or a [sample]) above the
/// label, as a `DrawnTile`; the chosen one carries the done mark and is announced as chosen.
/// It grows with the screen and the family's text size.
class StageChoiceTile extends StatelessWidget {
  const StageChoiceTile({
    super.key,
    this.icon,
    this.sample,
    required this.label,
    required this.selected,
    required this.onTap,
    this.wide = false,
  });

  final IconId? icon;
  final Widget? sample;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6) *
        math.min(componentScaleOf(context), 1.4);
    return SizedBox(
      width: (wide ? 156 : 100) * scale,
      height: 96 * scale,
      child: DrawnTile(
          label: label,
          icon: icon,
          picture: sample,
          selected: selected,
          onTap: onTap),
    );
  }
}
