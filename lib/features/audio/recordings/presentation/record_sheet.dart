// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../hints/hints.dart';
import '../../playback/playback.dart';
import '../domain/recorder.dart';
import '../domain/recording.dart';
import '../domain/recording_catalog.dart';
import 'recording_providers.dart';

/// What the family did in the record sheet.
sealed class RecordSheetResult {
  const RecordSheetResult();
}

/// The line plays recording [id]: a new one ([isNew], just kept in the family's sounds: a new
/// take, or a copy of the line's recording with a changed trim) or the one it had, unchanged.
final class RecordingKept extends RecordSheetResult {
  const RecordingKept(this.id, {required this.isNew});

  final RecordingId id;
  final bool isNew;
}

/// The line has no recording any more (it speaks with the voice again). The recording itself
/// stays in the family's sounds.
final class RecordingRemoved extends RecordSheetResult {
  const RecordingRemoved();
}

/// Records a line in place (plan record-in-place): shows the line's [text] large (and its
/// [speaker]), then record (at most [RecordingLimits.maxLength]), listen, record again, trim with
/// two handles, delete. With [recording] the sheet starts with that recording (listen, trim,
/// record again, delete). Completes with what the family chose, or null when it closed the sheet
/// without choosing (a take not kept is deleted). Recording stops when the sheet closes or the
/// app goes to the background. Nothing is sent or logged.
Future<RecordSheetResult?> showRecordSheet(BuildContext context,
        {required String text, String? speaker, RecordingId? recording}) =>
    showPaperSheet<RecordSheetResult>(
      context,
      closeKey: 'recordClose',
      builder: (_) =>
          RecordSheet(text: text, speaker: speaker, recording: recording),
    );

/// The body of [showRecordSheet] (public for tests).
class RecordSheet extends ConsumerStatefulWidget {
  const RecordSheet(
      {super.key, required this.text, this.speaker, this.recording});

  final String text;
  final String? speaker;
  final RecordingId? recording;

  @override
  ConsumerState<RecordSheet> createState() => _RecordSheetState();
}

/// A take of this sheet (a file in the takes folder) or the line's stored recording.
sealed class _Sound {
  const _Sound();
  Duration get duration;
}

final class _Take extends _Sound {
  const _Take(this.path, this.duration);
  final String path;
  @override
  final Duration duration;
}

final class _Stored extends _Sound {
  const _Stored(this.recording, this.path);
  final Recording recording;
  final String path;
  @override
  Duration get duration => recording.duration;
}

class _RecordSheetState extends ConsumerState<RecordSheet>
    with WidgetsBindingObserver {
  late final RecordingLibrary _library = ref.read(recordingLibraryProvider);
  late final Recorder _recorder = ref.read(recorderProvider)();
  late final AudioPlayback _playback = ref.read(recordingPlaybackProvider)();
  late final SoundFocus _focus = ref.read(soundFocusProvider);

  /// Held while a take records or plays, so no spoken hint talks into the microphone or over
  /// the recording (plan screen-hints).
  SoundClaim? _claim;

  var _loading = true;
  var _busy = false;
  _Sound? _sound;

  /// The line's recording as loaded (null for a new line or a recording that is gone).
  _Stored? _stored;
  RangeValues? _trim;

  // While recording.
  String? _recordingTo;
  final _clock = Stopwatch();
  Timer? _ticker;
  double _level = 0;
  StreamSubscription<double>? _levels;
  StreamSubscription<void>? _interruptions;

  var _listening = false;
  RecorderProblem? _problem;
  var _missing = false;
  var _closed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _focus; // Read now: `ref` can't be used in dispose.
    _load();
  }

  Future<void> _load() async {
    final id = widget.recording;
    if (id != null) {
      try {
        final recording = await _library.recording(id);
        final clip = await _library.clipOf(id);
        if (recording != null && clip != null) {
          _sound = _stored = _Stored(recording, clip.path);
          _trim = _trimOf(recording);
        } else {
          _missing = true;
        }
      } catch (_) {
        _missing = true;
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  static RangeValues _trimOf(Recording recording) => RangeValues(
      recording.trimStart.inMilliseconds.toDouble(),
      (recording.trimEnd ?? recording.duration).inMilliseconds.toDouble());

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Leaving the app (or a call) ends the take; what was recorded is kept to listen to.
    if (state != AppLifecycleState.resumed && _recordingTo != null) {
      _stopRecording();
    }
  }

  @override
  void dispose() {
    _closed = true;
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _levels?.cancel();
    _interruptions?.cancel().ignore();
    _claim?.release();
    final recording = _recordingTo != null;
    final take = _sound is _Take ? (_sound as _Take).path : null;
    // A take that wasn't kept goes (a kept one has moved out of the takes folder already).
    if (take != null && !_kept) _library.discardTake(take).ignore();
    () async {
      if (recording) await _recorder.cancel();
      await _recorder.dispose();
      await _playback.stop();
      final playback = _playback;
      if (playback is DevicePlayback) await playback.dispose();
    }()
        .ignore();
    super.dispose();
  }

  var _kept = false;

  Future<void> _startRecording() async {
    if (_busy) return;
    await _stopListening();
    setState(() {
      _busy = true;
      _problem = null;
    });
    _claim = _focus.claim(SoundUse.recording);
    final path = await _library.newTakePath();
    try {
      await _recorder.start(path);
    } on RecorderFailure catch (failure) {
      _claim?.release();
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = failure.problem;
        });
      }
      return;
    }
    if (!mounted || _closed) {
      await _recorder.cancel();
      return;
    }
    _levels = _recorder.levels.listen((level) {
      if (mounted) setState(() => _level = level);
    });
    // The system ended the take (a call): it ends here, with the length recorded so far.
    _interruptions = _recorder.interrupted.listen((_) {
      if (mounted) _stopRecording();
    });
    _clock
      ..reset()
      ..start();
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      if (_clock.elapsed >= RecordingLimits.maxLength) {
        _stopRecording();
      } else {
        setState(() {});
      }
    });
    setState(() {
      _busy = false;
      _recordingTo = path;
    });
  }

  Future<void> _stopRecording() async {
    final path = _recordingTo;
    if (path == null) return;
    _recordingTo = null;
    _clock.stop();
    _ticker?.cancel();
    // Not awaited: the level stream may be one of another zone, and nothing waits on it.
    _levels?.cancel().ignore();
    _levels = null;
    _interruptions?.cancel().ignore();
    _interruptions = null;
    final elapsed = _clock.elapsed > RecordingLimits.maxLength
        ? RecordingLimits.maxLength
        : _clock.elapsed;
    await _recorder.stop();
    _claim?.release();
    if (!mounted) return;
    final previous = _sound;
    setState(() {
      _level = 0;
      _sound = _Take(path, elapsed);
      _missing = false;
      _trim = RangeValues(0, elapsed.inMilliseconds.toDouble());
    });
    if (previous is _Take) await _library.discardTake(previous.path);
  }

  ({Duration start, Duration? end}) get _trimNow {
    final sound = _sound!;
    final trim = _trim!;
    return trimmed(sound.duration, Duration(milliseconds: trim.start.round()),
        Duration(milliseconds: trim.end.round()));
  }

  Future<void> _listen() async {
    final sound = _sound;
    if (sound == null) return;
    final trim = _trimNow;
    final clip = Clip(
      path: switch (sound) {
        _Take(:final path) || _Stored(:final path) => path,
      },
      format: ClipFormat.m4a,
      duration: sound.duration,
      start: trim.start,
      end: trim.end,
    );
    setState(() => _listening = true);
    final claim = _claim = _focus.claim(SoundUse.recording);
    try {
      await _playback.play(clip);
    } catch (_) {
      if (mounted) {
        showNote(context, AppLocalizations.of(context).recordCannotPlay);
      }
    } finally {
      claim.release();
      if (mounted) setState(() => _listening = false);
    }
  }

  Future<void> _stopListening() async {
    if (!_listening) return;
    await _playback.stop();
  }

  Future<void> _delete() async {
    await _stopListening();
    final sound = _sound;
    if (sound is _Take) {
      // A take is thrown away; the line's recording (if any) shows again.
      await _library.discardTake(sound.path);
      if (!mounted) return;
      final stored = _stored;
      setState(() {
        _sound = stored;
        _trim = stored == null ? null : _trimOf(stored.recording);
        _missing = stored == null && widget.recording != null;
      });
      return;
    }
    // The line's recording (or the one that is gone): the line has none any more.
    if (widget.recording != null && mounted) {
      Navigator.of(context).pop(const RecordingRemoved());
    }
  }

  Future<void> _use() async {
    final sound = _sound;
    if (sound == null || _busy) return;
    await _stopListening();
    setState(() => _busy = true);
    final trim = _trimNow;
    try {
      final RecordSheetResult result;
      switch (sound) {
        case _Take(:final path, :final duration):
          final kept = await _library.add(path,
              name: recordingNameFor(widget.text),
              duration: duration,
              trimStart: trim.start,
              trimEnd: trim.end);
          _kept = true;
          result = RecordingKept(kept.id, isNew: true);
        case _Stored(:final recording):
          if (trim.start != recording.trimStart ||
              trim.end != recording.trimEnd) {
            // A new trim is a new recording (the file copied): the line's change can be undone
            // or discarded, and other stories that use the recording keep it as it was.
            final copy = await _library.duplicate(recording.id,
                trimStart: trim.start, trimEnd: trim.end);
            result = RecordingKept(copy.id, isNew: true);
          } else {
            result = RecordingKept(recording.id, isNew: false);
          }
      }
      if (mounted) Navigator.of(context).pop(result);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showNote(context, AppLocalizations.of(context).actionFailed);
    }
  }

  static String _time(Duration d) {
    final seconds = d.inMilliseconds / 1000;
    return '${seconds.floor() ~/ 60}:${(seconds.floor() % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final recording = _recordingTo != null;
    final sound = _sound;
    final speaker = widget.speaker;
    return SingleChildScrollView(
      key: const ValueKey('recordSheet'),
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child:
                        WrittenText(l10n.recordTitle, size: WrittenSize.title),
                  ),
                  ScreenHint(id: 'record', text: l10n.hintRecord),
                ],
              ),
              const SizedBox(height: 8),
              if (speaker != null)
                WrittenText(speaker, size: WrittenSize.small),
              Text(widget.text,
                  key: const ValueKey('recordLineText'),
                  style: theme.textTheme.headlineSmall),
              const SizedBox(height: 24),
              if (_loading)
                const Center(child: WaitingMark(icon: KIcons.mic))
              else if (recording)
                _recordingControls(context)
              else if (sound == null)
                _startControls(context)
              else
                _soundControls(context, sound),
              if (_problem case final problem?) ...[
                const SizedBox(height: 16),
                Text(
                  switch (problem) {
                    RecorderProblem.permissionDenied =>
                      l10n.recordPermissionDenied,
                    RecorderProblem.unavailable => l10n.recordUnavailable,
                  },
                  key: const ValueKey('recordProblem'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(color: theme.colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// A big drawn button on a sticker (the record button: the sticker in the look's first
  /// colour while [strong]), with its label under it.
  Widget _bigButton(
          {required String key,
          required IconId icon,
          required String label,
          required VoidCallback? onPressed,
          bool strong = false}) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox.square(
          dimension: 88,
          child: Stack(fit: StackFit.expand, children: [
            StickerPiece(colourIndex: strong ? 0 : 1, seed: 13),
            IconAction(
              key: ValueKey(key),
              icon: icon,
              label: label,
              size: 48,
              target: 88,
              onPressed: onPressed,
            ),
          ]),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(child: Text(label, textAlign: TextAlign.center)),
      ]);

  Widget _startControls(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (_missing)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(l10n.recordMissing,
              key: const ValueKey('recordMissing'),
              textAlign: TextAlign.center),
        ),
      _bigButton(
        key: 'recordStart',
        icon: KIcons.mic,
        label: l10n.recordStart,
        strong: true,
        onPressed: _busy ? null : _startRecording,
      ),
      const SizedBox(height: 12),
      Text(l10n.recordHint(RecordingLimits.maxLength.inSeconds),
          textAlign: TextAlign.center),
      if (_missing && widget.recording != null) ...[
        const SizedBox(height: 16),
        KritzelButton(
          key: const ValueKey('recordDelete'),
          rank: ActionRank.secondary,
          onPressed: _delete,
          icon: KIcons.delete,
          label: l10n.recordDelete,
        ),
      ],
    ]);
  }

  Widget _recordingControls(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text('${_time(_clock.elapsed)} / ${_time(RecordingLimits.maxLength)}',
          key: const ValueKey('recordTimer'),
          style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 12),
      RecordLevel(key: const ValueKey('recordLevel'), level: _level),
      const SizedBox(height: 16),
      _bigButton(
        key: 'recordStop',
        icon: KIcons.stop,
        label: l10n.recordStop,
        onPressed: _stopRecording,
      ),
    ]);
  }

  Widget _soundControls(BuildContext context, _Sound sound) {
    final l10n = AppLocalizations.of(context);
    final trim = _trim!;
    final max = sound.duration.inMilliseconds.toDouble();
    final played = _trimNow;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _bigButton(
        key: _listening ? 'recordListenStop' : 'recordListen',
        icon: _listening ? KIcons.stop : KIcons.play,
        label: _listening ? l10n.recordStop : l10n.recordListen,
        onPressed: _listening ? _stopListening : _listen,
      ),
      const SizedBox(height: 16),
      WrittenText(l10n.recordTrim, size: WrittenSize.small),
      if (max > 0)
        RangeSlider(
          key: const ValueKey('recordTrim'),
          min: 0,
          max: max,
          values: RangeValues(trim.start.clamp(0, max), trim.end.clamp(0, max)),
          labels: RangeLabels(_time(Duration(milliseconds: trim.start.round())),
              _time(Duration(milliseconds: trim.end.round()))),
          onChanged:
              _listening ? null : (values) => setState(() => _trim = values),
        ),
      Text(
          l10n.recordLength(
              ((played.end ?? sound.duration) - played.start).inMilliseconds /
                  1000),
          key: const ValueKey('recordLength')),
      const SizedBox(height: 16),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          KritzelButton(
            key: const ValueKey('recordAgain'),
            rank: ActionRank.secondary,
            onPressed: _busy ? null : _startRecording,
            icon: KIcons.mic,
            label: l10n.recordAgain,
          ),
          KritzelButton(
            key: const ValueKey('recordDelete'),
            rank: ActionRank.secondary,
            onPressed: _busy ? null : _delete,
            icon: KIcons.delete,
            label: l10n.recordDelete,
          ),
        ],
      ),
      const SizedBox(height: 16),
      KritzelButton(
        key: const ValueKey('recordUse'),
        onPressed: _busy ? null : _use,
        icon: KIcons.done,
        label: l10n.recordUse,
      ),
    ]);
  }
}

/// How loud the microphone hears the voice, drawn: a faint hand-drawn line, and over it a
/// thick one in the look's main colour as long as the [level] (0 to 1).
class RecordLevel extends StatelessWidget {
  const RecordLevel({super.key, required this.level});

  final double level;

  @override
  Widget build(BuildContext context) {
    final colours = KritzelThemeScope.of(context).colours;
    final shown = level.isFinite ? level.clamp(0.0, 1.0) : 0.0;
    return Semantics(
      value: '${(shown * 100).round()} %',
      child: SizedBox(
        height: 18,
        child: LayoutBuilder(
          builder: (context, box) => Stack(children: [
            Positioned.fill(
                child: DrawnLine(colour: colours.divider, height: 18, seed: 3)),
            // The thick line is drawn over the whole width and shown up to the level.
            PositionedDirectional(
              key: const ValueKey('recordLevelBar'),
              start: 0,
              top: 0,
              bottom: 0,
              width: box.maxWidth * shown,
              child: ClipRect(
                child: OverflowBox(
                  alignment: AlignmentDirectional.centerStart,
                  minWidth: box.maxWidth,
                  maxWidth: box.maxWidth,
                  child: DrawnLine(
                      colour: colours.main, height: 18, weight: 3.2, seed: 3),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A recording's name from its line: the line's first words, at most 60 characters.
String recordingNameFor(String text) {
  final words = text.trim().replaceAll(RegExp(r'\s+'), ' ');
  final runes = words.runes;
  if (runes.length <= 60) return words;
  return '${String.fromCharCodes(runes.take(59)).trimRight()}…';
}
