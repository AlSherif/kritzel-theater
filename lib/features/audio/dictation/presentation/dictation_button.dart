// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../playback/playback.dart';
import '../domain/dictation.dart';
import 'dictation_providers.dart';
import 'ensure_dictation.dart';

/// A big microphone for saying a text instead of typing it (the prompt screen, plan
/// prompt-screen; ADR-0024).
///
/// A tap decides with [ensureDictation] (on the device; explains, or asks the parent gate for the
/// device's service), then listens: the button turns into a stop button and, below it, shows
/// what is heard so far ("Listening…" before the first word). It stops on a tap, after
/// [afterSpeech] without new words, or after [beforeSpeech] without any; then [onText] gets the
/// final text (nothing when nothing was heard). A refused permission or a recognizer error shows
/// a short message; typing always works. The button never disappears, also where nothing can
/// listen (it explains). From the tap until listening ends it holds the sound focus (part
/// `playback`), so a spoken hint stops and none starts (plan screen-hints).
class DictationButton extends ConsumerStatefulWidget {
  const DictationButton({
    super.key,
    required this.onText,
    this.onPartial,
    this.language,
    this.showLiveText = true,
    this.afterSpeech = const Duration(seconds: 4),
    this.beforeSpeech = const Duration(seconds: 10),
  });

  /// The final text, once listening ends with words.
  final ValueChanged<String> onText;

  /// Text heard so far, while listening (e.g. to show it in the prompt field).
  final ValueChanged<String>? onPartial;

  /// BCP 47 tag to listen in; null = the app's language (`de-DE`, `en-US`).
  final String? language;

  /// Shows what is heard below the button while listening.
  final bool showLiveText;

  /// Listening stops this long after the last new words.
  final Duration afterSpeech;

  /// Listening stops this long after the start when nothing was heard.
  final Duration beforeSpeech;

  /// The button's diameter: a big target for a child's finger.
  static const dimension = 72.0;

  @override
  ConsumerState<DictationButton> createState() => _DictationButtonState();
}

class _DictationButtonState extends ConsumerState<DictationButton> {
  StreamSubscription<DictationText>? _listening;
  Dictation? _dictation;
  Timer? _silence;
  String _heard = '';
  var _deciding = false;
  var _stopping = false;
  late final SoundFocus _focus = ref.read(soundFocusProvider);
  SoundClaim? _claim;

  bool get _active => _listening != null;

  @override
  void initState() {
    super.initState();
    _focus; // Read now: `ref` can't be used in dispose.
  }

  @override
  void dispose() {
    _claim?.release();
    _silence?.cancel();
    // Cancelling stops the recognizer.
    unawaited(_listening?.cancel());
    super.dispose();
  }

  Future<void> _tap() async {
    if (_active) {
      await _stop();
      return;
    }
    if (_deciding) return;
    _claim = _focus.claim(SoundUse.dictation);
    setState(() => _deciding = true);
    final language = widget.language ??
        dictationLanguageFor(Localizations.localeOf(context).languageCode);
    DictationRoute? route;
    try {
      route = await ensureDictation(context, language);
    } finally {
      if (route == null) _claim?.release();
      if (mounted) setState(() => _deciding = false);
    }
    if (route == null || !mounted) {
      _claim?.release();
      return;
    }
    final dictation = ref.read(dictationProvider);
    _dictation = dictation;
    setState(() {
      _heard = '';
      _stopping = false;
      _listening = dictation
          .listen(language, onDeviceOnly: route == DictationRoute.onDevice)
          .listen(_onText, onError: _onError, onDone: _onDone);
    });
    _waitFor(widget.beforeSpeech);
  }

  void _waitFor(Duration duration) {
    _silence?.cancel();
    _silence = Timer(duration, () => unawaited(_stop()));
  }

  Future<void> _stop() async {
    if (_stopping || !_active) return;
    _stopping = true;
    _silence?.cancel();
    await _dictation?.stop();
    // The recognizer ends the stream with the final text; if it doesn't, end it here.
    _silence = Timer(const Duration(seconds: 3), () {
      final listening = _listening;
      if (listening == null) return;
      unawaited(listening.cancel());
      _onDone();
    });
  }

  void _onText(DictationText text) {
    if (!mounted) return;
    setState(() => _heard = text.text);
    widget.onPartial?.call(text.text);
    if (!_stopping) _waitFor(widget.afterSpeech);
  }

  void _onDone() {
    _silence?.cancel();
    _claim?.release();
    if (!mounted) return;
    final heard = _heard.trim();
    setState(() {
      _listening = null;
      _heard = '';
    });
    if (heard.isNotEmpty) widget.onText(heard);
  }

  void _onError(Object error) {
    _silence?.cancel();
    _claim?.release();
    if (!mounted) return;
    setState(() {
      _listening = null;
      _heard = '';
    });
    final l10n = AppLocalizations.of(context);
    final problem =
        error is DictationFailure ? error.problem : DictationProblem.failed;
    final message = switch (problem) {
      DictationProblem.permissionDenied => l10n.dictationPermissionDenied,
      DictationProblem.unavailable => l10n.dictationUnavailable,
      DictationProblem.noSpeech => l10n.dictationNoSpeech,
      DictationProblem.failed => l10n.dictationFailed,
    };
    showNote(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final active = _active;
    // A drawn button: the microphone on a scrap of paper cut with scissors; while it listens
    // the scrap has the look's first colour and the mark is "stop".
    final button = SizedBox.square(
      dimension: DictationButton.dimension,
      child: Stack(fit: StackFit.expand, children: [
        StickerPiece(colourIndex: active ? 0 : 1, seed: 11),
        IconAction(
          key: const ValueKey('dictationButton'),
          icon: active ? KIcons.stop : KIcons.mic,
          label: active ? l10n.dictationStop : l10n.dictationSpeak,
          size: 38,
          target: DictationButton.dimension,
          selected: active,
          onPressed: _deciding ? null : () => unawaited(_tap()),
        ),
      ]),
    );
    if (!widget.showLiveText) return button;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        button,
        AnimatedSize(
          duration: const Duration(milliseconds: 150),
          child: active
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Text(
                      _heard.isEmpty ? l10n.dictationListening : _heard,
                      key: const ValueKey('dictationLiveText'),
                      textAlign: TextAlign.center,
                      maxLines: 4,
                      overflow: TextOverflow.fade,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                )
              : const SizedBox(width: DictationButton.dimension),
        ),
      ],
    );
  }
}
