// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../data/flutter_tts_voice.dart';
import '../data/voice_catalog.dart';
import '../data/voice_preferences.dart';
import '../domain/voice_choice.dart';
import '../domain/voice_source.dart';

/// The family's voice settings: the speaking tempo and, per app language (German, English), the
/// voice ("Automatic: best voice" or one of the device's local voices, with quality labels), a
/// preview of the choice, and how to install better free voices when the best installed one is
/// below "enhanced". Network voices are never listed (ADR-0009). Choices are saved at once.
class VoiceSettingsScreen extends StatefulWidget {
  const VoiceSettingsScreen({
    super.key,
    this.catalog,
    this.preferences,
    this.preview,
  });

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
  late final VoiceCatalog _catalog = widget.catalog ?? VoiceCatalog(_tts);
  late final VoicePreferences _preferences =
      widget.preferences ?? VoicePreferences();
  late final VoiceSource _preview =
      widget.preview ?? FlutterTtsVoice(tts: _tts, preferences: _preferences);

  List<VoiceOption>? _voices;
  final Map<String, String?> _preferred = {};
  var _tempo = Tempo.normal;

  /// The last save, so a preview waits until the choice it should speak with is stored.
  Future<void> _saving = Future.value();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final voices = await _catalog.voices();
    final tempo = await _preferences.tempo();
    final preferred = {
      for (final (code, tag) in _languages)
        code: await _preferences.voiceFor(tag),
    };
    if (!mounted) return;
    setState(() {
      _voices = voices;
      _tempo = tempo;
      _preferred.addAll(preferred);
    });
  }

  @override
  void dispose() {
    unawaited(_preview.stop());
    super.dispose();
  }

  void _save(Future<void> Function() save) {
    _saving = _saving.then((_) => save()).catchError((Object error) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        library: 'theater',
        context: ErrorDescription('while saving the voice settings'),
      ));
    });
  }

  void _chooseTempo(Tempo tempo) {
    setState(() => _tempo = tempo);
    _save(() => _preferences.setTempo(tempo));
  }

  void _chooseVoice(String code, String tag, String? voiceId) {
    setState(() => _preferred[code] = voiceId);
    _save(() => _preferences.setVoiceFor(tag, voiceId));
  }

  Future<void> _speakPreview(String code, String tag) async {
    final messenger = ScaffoldMessenger.of(context);
    final unavailable = AppLocalizations.of(context).voiceUnavailable;
    final sample = lookupAppLocalizations(Locale(code)).voiceSample;
    await _saving;
    try {
      await _preview.speak(sample, language: tag, pitch: 1.0, speed: 1.0);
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
      appBar: AppBar(title: Text(l10n.voiceSettings)),
      body: SafeArea(
        child: voices == null
            ? const Center(child: CircularProgressIndicator())
            // A column, not a lazy list: a few dozen voices at most.
            : SingleChildScrollView(
                key: const ValueKey('voiceSettingsList'),
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _TempoChoice(tempo: _tempo, onChanged: _chooseTempo),
                        for (final (code, tag) in languages) ...[
                          const SizedBox(height: 16),
                          _LanguageVoices(
                            code: code,
                            tag: tag,
                            voices: localVoicesFor(voices, tag),
                            automatic: chooseVoice(voices, tag),
                            preferredId: _preferred[code],
                            onChanged: (id) => _chooseVoice(code, tag, id),
                            onPreview: () => _speakPreview(code, tag),
                          ),
                        ],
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
    required this.onChanged,
    required this.onPreview,
  });

  final String code;
  final String tag;

  /// The local voices of the language, best first.
  final List<VoiceOption> voices;

  /// The voice "Automatic" picks now; null = the platform's default voice.
  final VoiceOption? automatic;

  final String? preferredId;
  final ValueChanged<String?> onChanged;
  final VoidCallback onPreview;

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
