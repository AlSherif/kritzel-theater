// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/tile_label.dart';
import 'package:material_ui/material_ui.dart';

import '../data/flutter_tts_voice.dart';
import '../data/personal_voice_channel.dart';
import '../data/stage_preferences.dart';
import '../data/voice_catalog.dart';
import '../data/voice_preferences.dart';
import '../domain/personal_voice.dart';
import '../domain/stage_style.dart';
import '../domain/voice_choice.dart';
import '../domain/voice_source.dart';
import 'personal_voice_card.dart';
import 'stage_preview.dart';

/// The family's theater settings ("Theater settings").
///
/// *Stage* (on top): the speaker cue style (none plus five) and the caption style (band or
/// bubble) as big choice tiles, with a live preview stage; phone portrait in one column, wider
/// screens with tiles and preview side by side.
///
/// *Voice*: the speaking tempo, an always-shown short hint on installing premium or enhanced
/// system voices ("How?" expands the steps) and, per app language (German, English), the voice
/// ("Automatic: best voice" or one of the device's local voices, with quality labels), a preview
/// of the choice, and the full install hint card when the best installed voice is below
/// "enhanced". Network voices are never listed (ADR-0009). Choices are saved at once.
///
/// *Personal Voice* (iOS 17+, [PersonalVoiceCard]): the row "Use my Personal Voice" asks iOS once
/// (only when tapped); once allowed, the parent's Personal Voices are listed first in their
/// language, marked "Personal Voice". Chosen in the list it speaks every part; with "Narrator
/// only" it speaks only the narrator and the figures keep the voice chosen in the list.
class VoiceSettingsScreen extends StatefulWidget {
  const VoiceSettingsScreen({
    super.key,
    this.catalog,
    this.preferences,
    this.preview,
    this.stagePreferences,
    this.personalVoice,
    this.livePreview = true,
  });

  /// The parent's Personal Voice; null = this device's (iOS) or none (tests pass a fake).
  @visibleForTesting
  final PersonalVoicePort? personalVoice;

  /// Where the stage choices are saved; null = this device's settings store.
  @visibleForTesting
  final StagePreferences? stagePreferences;

  /// Whether the stage preview runs; false keeps it still (widget tests that settle).
  @visibleForTesting
  final bool livePreview;

  /// The device's voices; null = the `flutter_tts` voice list (tests pass a fake).
  @visibleForTesting
  final VoiceCatalog? catalog;

  /// Where the choices are saved; null = this device's settings store.
  @visibleForTesting
  final VoicePreferences? preferences;

  /// Speaks the preview; null = the device's text-to-speech with the saved choices.
  @visibleForTesting
  final VoiceSource? preview;

  @override
  State<VoiceSettingsScreen> createState() => _VoiceSettingsScreenState();
}

/// The voice languages of the app: language code and the BCP 47 tag the shows speak in.
const _languages = [('de', 'de-DE'), ('en', 'en-US')];

class _VoiceSettingsScreenState extends State<VoiceSettingsScreen> {
  // One engine for the list and the preview: each FlutterTts takes over the plugin's callbacks.
  late final FlutterTts _tts = FlutterTts();
  late final PersonalVoicePort _personalVoice =
      widget.personalVoice ?? devicePersonalVoice();
  late final VoiceCatalog _catalog =
      widget.catalog ?? VoiceCatalog(_tts, _personalVoice);
  late final VoicePreferences _preferences =
      widget.preferences ?? VoicePreferences();
  late final VoiceSource _preview = widget.preview ??
      FlutterTtsVoice(tts: _tts, preferences: _preferences, catalog: _catalog);

  /// Checks the Personal Voice again when the family comes back from the iOS Settings.
  late final AppLifecycleListener _lifecycle;
  late final StagePreferences _stagePreferences =
      widget.stagePreferences ?? StagePreferences();

  List<VoiceOption>? _voices;
  final Map<String, String?> _preferred = {};

  /// The narrator's own voice per language code ("Narrator only"); null = the voice of every part.
  final Map<String, String?> _narrator = {};
  var _personalAccess = PersonalVoiceAccess.unsupported;
  var _tempo = Tempo.normal;
  var _cueStyle = StagePreferences.defaultCueStyle;
  var _captionStyle = StagePreferences.defaultCaptionStyle;
  var _stageLoaded = false;

  /// The last save, so a preview waits until the choice it should speak with is stored.
  Future<void> _saving = Future.value();

  @override
  void initState() {
    super.initState();
    _lifecycle =
        AppLifecycleListener(onResume: () => unawaited(_refreshPersonal()));
    unawaited(_load());
  }

  Future<void> _load() async {
    // The stage choices first: they don't wait for the device's voice list.
    final cueStyle = await _stagePreferences.cueStyle();
    final captionStyle = await _stagePreferences.captionStyle();
    if (!mounted) return;
    setState(() {
      _cueStyle = cueStyle;
      _captionStyle = captionStyle;
      _stageLoaded = true;
    });
    final access = await _personalVoice.access();
    final voices = await _catalog.voices();
    final tempo = await _preferences.tempo();
    final preferred = {
      for (final (code, tag) in _languages)
        code: await _preferences.voiceFor(tag),
    };
    final narrator = {
      for (final (code, tag) in _languages)
        code: await _preferences.narratorVoiceFor(tag),
    };
    if (!mounted) return;
    setState(() {
      _personalAccess = access;
      _voices = voices;
      _tempo = tempo;
      _preferred.addAll(preferred);
      _narrator.addAll(narrator);
    });
  }

  /// Asks iOS once (its own prompt), then lists the Personal Voices it allows.
  Future<void> _requestPersonal() async {
    final access = await _personalVoice.requestAccess();
    if (!mounted) return;
    setState(() => _personalAccess = access);
    await _reloadVoices();
  }

  /// On return to the app: the access may have changed, or a Personal Voice may have been
  /// created meanwhile (iOS Settings).
  Future<void> _refreshPersonal() async {
    if (_personalAccess == PersonalVoiceAccess.unsupported) return;
    final access = await _personalVoice.access();
    if (!mounted) return;
    final changed = access != _personalAccess;
    if (changed) setState(() => _personalAccess = access);
    if (changed || access == PersonalVoiceAccess.authorized) {
      await _reloadVoices();
    }
  }

  Future<void> _reloadVoices() async {
    final voices = await _catalog.voices();
    if (!mounted) return;
    setState(() => _voices = voices);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_preview.stop());
    super.dispose();
  }

  void _save(Future<void> Function() save) {
    _saving = _saving.then((_) => save()).catchError((Object error) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        library: 'theater',
        context: ErrorDescription('while saving the theater settings'),
      ));
    });
  }

  void _chooseTempo(Tempo tempo) {
    setState(() => _tempo = tempo);
    _save(() => _preferences.setTempo(tempo));
  }

  void _chooseCue(SpeakerCueStyle style) {
    setState(() => _cueStyle = style);
    _save(() => _stagePreferences.setCueStyle(style));
  }

  void _chooseCaption(CaptionStyle style) {
    setState(() => _captionStyle = style);
    _save(() => _stagePreferences.setCaptionStyle(style));
  }

  void _chooseVoice(String code, String tag, String? voiceId) {
    final personal =
        _voices?.any((v) => v.id == voiceId && v.personal) ?? false;
    setState(() {
      _preferred[code] = voiceId;
      // A Personal Voice speaks either every part or only the narrator.
      if (personal) _narrator[code] = null;
    });
    _save(() async {
      await _preferences.setVoiceFor(tag, voiceId);
      if (personal) await _preferences.setNarratorVoiceFor(tag, null);
    });
  }

  /// "Narrator only": [voiceId] (a Personal Voice) speaks only the narrator; null = off.
  void _chooseNarrator(String code, String tag, String? voiceId) {
    final figuresToo = voiceId != null && _preferred[code] == voiceId;
    setState(() {
      _narrator[code] = voiceId;
      // The figures no longer speak with it: they get the automatic voice.
      if (figuresToo) _preferred[code] = null;
    });
    _save(() async {
      await _preferences.setNarratorVoiceFor(tag, voiceId);
      if (figuresToo) await _preferences.setVoiceFor(tag, null);
    });
  }

  Future<void> _speakPreview(String code, String tag,
      {bool narrator = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    final unavailable = AppLocalizations.of(context).voiceUnavailable;
    final sample = lookupAppLocalizations(Locale(code)).voiceSample;
    await _saving;
    try {
      await _preview.speak(sample,
          language: tag, pitch: 1.0, speed: 1.0, narrator: narrator);
    } on VoiceUnavailable {
      messenger.showSnackBar(SnackBar(content: Text(unavailable)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final voices = _voices;
    final appLanguage = Localizations.localeOf(context).languageCode;
    // The app's own language first.
    final languages = [
      ..._languages.where((l) => l.$1 == appLanguage),
      ..._languages.where((l) => l.$1 != appLanguage),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.theaterSettings)),
      body: SafeArea(
        child: !_stageLoaded
            ? const Center(child: CircularProgressIndicator())
            // A column, not a lazy list: a few dozen voices at most.
            : SingleChildScrollView(
                key: const ValueKey('theaterSettingsList'),
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // The stage part doesn't wait for the device's voice list.
                        _StageSection(
                          cueStyle: _cueStyle,
                          captionStyle: _captionStyle,
                          livePreview: widget.livePreview,
                          onCue: _chooseCue,
                          onCaption: _chooseCaption,
                        ),
                        const SizedBox(height: 24),
                        if (voices == null)
                          const Center(child: CircularProgressIndicator())
                        else
                          Column(
                            key: const ValueKey('voiceSettingsList'),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(l10n.voiceSettings,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall),
                              const SizedBox(height: 12),
                              _TempoChoice(
                                  tempo: _tempo, onChanged: _chooseTempo),
                              const SizedBox(height: 12),
                              const _PremiumHint(),
                              if (_personalAccess !=
                                  PersonalVoiceAccess.unsupported) ...[
                                const SizedBox(height: 12),
                                PersonalVoiceCard(
                                  access: _personalAccess,
                                  hasVoice: voices.any((v) => v.personal),
                                  onRequest: () =>
                                      unawaited(_requestPersonal()),
                                ),
                              ],
                              for (final (code, tag) in languages) ...[
                                const SizedBox(height: 16),
                                _LanguageVoices(
                                  code: code,
                                  tag: tag,
                                  voices: localVoicesFor(voices, tag),
                                  automatic: chooseVoice(voices, tag),
                                  preferredId: _preferred[code],
                                  narratorId: _narrator[code],
                                  onChanged: (id) =>
                                      _chooseVoice(code, tag, id),
                                  onNarrator: (id) =>
                                      _chooseNarrator(code, tag, id),
                                  onPreview: () => _speakPreview(code, tag),
                                  onNarratorPreview: () =>
                                      _speakPreview(code, tag, narrator: true),
                                ),
                              ],
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _TempoChoice extends StatelessWidget {
  const _TempoChoice({required this.tempo, required this.onChanged});

  final Tempo tempo;
  final ValueChanged<Tempo> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.voiceTempo, style: textTheme.titleLarge),
        const SizedBox(height: 8),
        SegmentedButton<Tempo>(
          key: const ValueKey('tempo'),
          segments: [
            for (final (value, label) in [
              (Tempo.slower, l10n.voiceTempoSlower),
              (Tempo.normal, l10n.voiceTempoNormal),
              (Tempo.faster, l10n.voiceTempoFaster),
            ])
              ButtonSegment(
                value: value,
                label: Text(label, key: ValueKey('tempo-${value.name}')),
              ),
          ],
          selected: {tempo},
          showSelectedIcon: false,
          onSelectionChanged: (selection) => onChanged(selection.single),
          style: SegmentedButton.styleFrom(
            minimumSize: const Size(0, 56),
            textStyle: textTheme.titleMedium,
          ),
        ),
      ],
    );
  }
}

class _LanguageVoices extends StatelessWidget {
  const _LanguageVoices({
    required this.code,
    required this.tag,
    required this.voices,
    required this.automatic,
    required this.preferredId,
    required this.narratorId,
    required this.onChanged,
    required this.onNarrator,
    required this.onPreview,
    required this.onNarratorPreview,
  });

  final String code;
  final String tag;

  /// The local voices of the language, best first.
  final List<VoiceOption> voices;

  /// The voice "Automatic" picks now; null = the platform's default voice.
  final VoiceOption? automatic;

  final String? preferredId;

  /// The narrator's own voice ("Narrator only"); null = the voice of every part.
  final String? narratorId;

  final ValueChanged<String?> onChanged;

  /// Turns "Narrator only" on (a Personal Voice's id) or off (null).
  final ValueChanged<String?> onNarrator;
  final VoidCallback onPreview;
  final VoidCallback onNarratorPreview;

  /// Radio value of "Automatic".
  static const _auto = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final heading =
        code == 'de' ? l10n.voiceLanguageGerman : l10n.voiceLanguageEnglish;
    // A preferred voice that is gone counts as "Automatic", like in the theater.
    final selected =
        voices.any((v) => v.id == preferredId) ? preferredId! : _auto;
    final best = automatic;
    // The Personal Voice that can speak only the narrator: the one chosen for it, else the first.
    final personal = voices.where((v) => v.personal).toList();
    final narratorVoice = personal.where((v) => v.id == narratorId).firstOrNull;
    final narratorChoice = narratorVoice ?? personal.firstOrNull;
    return Card(
      key: ValueKey('voices-$code'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text(heading, style: textTheme.titleLarge),
                  FilledButton.tonalIcon(
                    key: ValueKey('preview-$code'),
                    onPressed: onPreview,
                    icon: const Icon(Icons.volume_up, size: 28),
                    label: Text(l10n.voicePreview),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(140, 56),
                      textStyle: textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
            if (best == null ||
                best.quality.index < VoiceQuality.enhanced.index)
              _InstallHint(code: code),
            RadioGroup<String>(
              groupValue: selected,
              onChanged: (id) =>
                  onChanged(id == null || id == _auto ? null : id),
              child: Column(
                children: [
                  RadioListTile<String>(
                    key: ValueKey('voice-$code-auto'),
                    value: _auto,
                    title: Text(l10n.voiceAutomatic),
                    subtitle: Text(best == null
                        ? l10n.voiceAutomaticDefault
                        : l10n.voiceAutomaticPick(best.name)),
                  ),
                  for (final voice in voices)
                    RadioListTile<String>(
                      key: ValueKey('voice-$code-${voice.id}'),
                      value: voice.id,
                      title: Text(voice.name),
                      subtitle:
                          Text('${_label(l10n, voice)} · ${voice.locale}'),
                    ),
                ],
              ),
            ),
            if (narratorChoice != null)
              SwitchListTile(
                key: ValueKey('narratorOnly-$code'),
                minTileHeight: 72,
                value: narratorVoice != null,
                onChanged: (on) => onNarrator(on ? narratorChoice.id : null),
                title: Text(l10n.personalVoiceNarratorOnly),
                subtitle: Text(
                    l10n.personalVoiceNarratorOnlyHint(narratorChoice.name)),
                secondary: IconButton(
                  key: ValueKey('preview-narrator-$code'),
                  tooltip: l10n.personalVoiceNarratorPreview,
                  iconSize: 28,
                  constraints:
                      const BoxConstraints(minWidth: 56, minHeight: 56),
                  onPressed: onNarratorPreview,
                  icon: const Icon(Icons.volume_up),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _label(AppLocalizations l10n, VoiceOption voice) {
    final quality = switch (voice.quality) {
      VoiceQuality.premium => l10n.voiceQualityPremium,
      VoiceQuality.enhanced => l10n.voiceQualityEnhanced,
      VoiceQuality.normal => l10n.voiceQualityNormal,
      VoiceQuality.compact => l10n.voiceQualityCompact,
    };
    if (voice.personal) return l10n.personalVoiceLabel;
    return voice.character ? l10n.voiceCharacter(quality) : quality;
  }
}

/// How to install better free voices (apps can't install system voices themselves).
class _InstallHint extends StatelessWidget {
  const _InstallHint({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final steps = switch (theme.platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => l10n.voiceHintIos,
      _ => l10n.voiceHintAndroid,
    };
    return Card(
      key: ValueKey('voiceHint-$code'),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      color: theme.colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.tips_and_updates,
                size: 32, color: theme.colorScheme.onTertiaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.voiceHintTitle, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(steps),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The stage part: the cue and caption choices and the live preview.
class _StageSection extends StatelessWidget {
  const _StageSection({
    required this.cueStyle,
    required this.captionStyle,
    required this.livePreview,
    required this.onCue,
    required this.onCaption,
  });

  final SpeakerCueStyle cueStyle;
  final CaptionStyle captionStyle;
  final bool livePreview;
  final ValueChanged<SpeakerCueStyle> onCue;
  final ValueChanged<CaptionStyle> onCaption;

  @override
  Widget build(BuildContext context) {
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
              _ChoiceTile(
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
              _ChoiceTile(
                key: ValueKey('caption-${style.name}'),
                icon: icon,
                label: label,
                selected: style == captionStyle,
                onTap: () => onCaption(style),
                wide: true,
              ),
          ],
        ),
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
          animate: livePreview,
        ),
      ],
    );
    return Column(
      key: const ValueKey('stageSection'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.stageSection, style: textTheme.headlineSmall),
        const SizedBox(height: 12),
        LayoutBuilder(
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
        ),
      ],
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
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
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

/// The always-shown short hint on installing premium or enhanced system voices; "How?" expands
/// the steps for this platform.
class _PremiumHint extends StatefulWidget {
  const _PremiumHint();

  @override
  State<_PremiumHint> createState() => _PremiumHintState();
}

class _PremiumHintState extends State<_PremiumHint> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final steps = switch (theme.platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => l10n.voiceHintIos,
      _ => l10n.voiceHintAndroid,
    };
    return Card(
      key: const ValueKey('premiumHint'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.tips_and_updates_outlined,
                    color: theme.colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(child: Text(l10n.voiceHintShort)),
                TextButton(
                  key: const ValueKey('premiumHintHow'),
                  onPressed: () => setState(() => _open = !_open),
                  style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
                  child: Text(l10n.voiceHintHow),
                ),
              ],
            ),
            if (_open)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(steps, key: const ValueKey('premiumHintSteps')),
              ),
          ],
        ),
      ),
    );
  }
}
