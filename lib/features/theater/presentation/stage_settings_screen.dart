// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../data/stage_preferences.dart';
import '../domain/stage_style.dart';
import 'stage_settings_section.dart';

/// The family's stage settings ("Stage", in the settings hub next to `audio`'s "Voices"): the
/// speaker cue style (none plus five) and the caption style (band or bubble) as big choice tiles,
/// with a live preview stage; phone portrait in one column, wider screens with tiles and preview
/// side by side. Choices are saved at once.
class StageSettingsScreen extends StatefulWidget {
  const StageSettingsScreen(
      {super.key, this.stagePreferences, this.livePreview = true});

  /// Where the stage choices are saved; null = this device's settings store.
  @visibleForTesting
  final StagePreferences? stagePreferences;

  /// Whether the stage preview runs; false keeps it still (widget tests that settle).
  @visibleForTesting
  final bool livePreview;

  @override
  State<StageSettingsScreen> createState() => _StageSettingsScreenState();
}

class _StageSettingsScreenState extends State<StageSettingsScreen> {
  late final StagePreferences _preferences =
      widget.stagePreferences ?? StagePreferences();
  var _cueStyle = StagePreferences.defaultCueStyle;
  var _captionStyle = StagePreferences.defaultCaptionStyle;
  var _loaded = false;

  /// The last save, so saves run in order.
  Future<void> _saving = Future.value();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final cueStyle = await _preferences.cueStyle();
    final captionStyle = await _preferences.captionStyle();
    if (!mounted) return;
    setState(() {
      _cueStyle = cueStyle;
      _captionStyle = captionStyle;
      _loaded = true;
    });
  }

  void _save(Future<void> Function() save) {
    _saving = _saving.then((_) => save()).catchError((Object error) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        library: 'theater',
        context: ErrorDescription('while saving the stage settings'),
      ));
    });
  }

  void _chooseCue(SpeakerCueStyle style) {
    setState(() => _cueStyle = style);
    _save(() => _preferences.setCueStyle(style));
  }

  void _chooseCaption(CaptionStyle style) {
    setState(() => _captionStyle = style);
    _save(() => _preferences.setCaptionStyle(style));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsStage)),
      body: SafeArea(
        child: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                key: const ValueKey('stageSettingsList'),
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: StageSettingsSection(
                      cueStyle: _cueStyle,
                      captionStyle: _captionStyle,
                      livePreview: widget.livePreview,
                      onCue: _chooseCue,
                      onCaption: _chooseCaption,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
