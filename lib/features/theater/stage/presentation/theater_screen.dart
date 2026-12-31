// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio_model.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart';
import 'package:material_ui/material_ui.dart';

import '../../effects/effects.dart';
import '../../looks/looks.dart' show LookCatalog, lookCatalogProvider;
import '../data/stage_preferences.dart';
import '../domain/stage_style.dart';
import '../domain/theater_clips.dart';
import '../domain/theater_images.dart';
import '../domain/timeline_runner.dart';
import 'caption_overlay.dart';
import 'caption_stage.dart';
import 'figure_component.dart' show TalkMotion;
import 'show_audience.dart';
import 'show_pause.dart';
import 'stage_dress.dart';
import 'stage_sound.dart';
import 'stage_pace.dart';
import 'stage_readouts.dart';
import 'theater_game.dart';

part 'theater_probe.dart';

/// One more way on at the end of a show, beside "Play again" (plan made-together): the stage
/// knows neither the editor nor the library, so whoever opens the show hands it the ways
/// ("Edit", "Made together"). [onPressed] gets the theater's context and leaves the theater
/// itself.
final class ShowEndAction {
  const ShowEndAction(
      {required this.id,
      required this.label,
      required this.icon,
      this.mark,
      required this.onPressed});

  /// Its button's key.
  final String id;
  final String Function(AppLocalizations l10n) label;

  /// A plain glyph for it, and what the stage's dress may know it by ([StageDress.endAction];
  /// the app: the look's icon id).
  final IconData icon;
  final Object? mark;
  final void Function(BuildContext context) onPressed;
}

/// Plays a validated story script as a paper-puppet show.
///
/// The stage is the largest 16:9 box that fits the screen (the rest is the black frame,
/// ADR-0007), with the captions on top ([CaptionOverlay], on the screen's stack: a subtitle
/// hangs in the black under the picture where there is room). While the screen is open it is
/// landscape-only and immersive. The show starts once the stage has loaded; at the end "Play
/// again" appears with the [endActions] beside it (a stored story's "Edit" and "Made
/// together"): in the black under the stage where it is high enough, else over the covered
/// stage. The close mark stops the show and leaves at any time; it fades three seconds after
/// the last touch (never with a screen reader, never at the end) and comes back with any
/// touch, and its place takes a tap all the while. The frame and the captions are drawn by the
/// stage's dress ([stageDressProvider], ADR-0043). The speaker cue and caption styles, the
/// caption font and background and the effects look are read from the stage settings once when
/// the screen opens; a show doesn't change style mid-run.
class TheaterScreen extends ConsumerStatefulWidget {
  const TheaterScreen({
    super.key,
    required this.script,
    required this.language,
    required this.images,
    this.voice,
    this.clips,
    this.playback,
    this.cueStyle,
    this.captionStyle,
    this.captionBackground,
    this.captionFont,
    this.effectsLook,
    this.weatherLooks,
    this.looks,
    this.audience,
    this.detail,
    this.endActions = const [],
    this.onProbe,
  });

  /// The ways on at the end of the show, after "Play again"; none for a show without a
  /// stored story.
  final List<ShowEndAction> endActions;

  final ValidScript script;

  /// BCP 47 tag of the story text (e.g. "de-DE"), for the voice.
  final String language;

  final TheaterImages images;

  /// Speaks the lines; null = the voice of a show that the composition root wired
  /// ([stageSoundProvider]; in the app `audio`'s voice of a show: the app's own voice or the
  /// device's text-to-speech, as the family chose).
  final VoiceSource? voice;

  /// The recorded lines' clips; null = none (every line is spoken by the voice).
  final TheaterClips? clips;

  /// Plays the recorded lines' clips; null = the player the composition root wired
  /// ([stageSoundProvider]; in the app `audio`'s device player), made only when there are
  /// [clips]; tests pass a fake.
  final AudioPlayback? playback;

  /// The speaker cue style; null = the stage settings' (tests).
  final SpeakerCueStyle? cueStyle;

  /// The caption style; null = the stage settings' (tests).
  final CaptionStyle? captionStyle;

  /// The caption background; null = the stage settings' (tests).
  final CaptionBackground? captionBackground;

  /// The caption font's family, when [captionBackground] is given too (tests); null = "As the
  /// look", or the stage settings' when [captionBackground] is null.
  final String? captionFont;

  /// The effects look over the story's style; null = the stage settings' (tests).
  final EffectsLook? effectsLook;

  /// Whether the scene looks colour the stage; null = the stage settings' (tests).
  final WeatherLooks? weatherLooks;

  /// The look definitions the scenes play; null = the theater's ([lookCatalogProvider]).
  final LookCatalog? looks;

  /// Who the story was written for (plan audience-setting; ADR-0039): a story for the little
  /// ones and one of an unknown audience play the scary effect variants gentle ([limitsFor]);
  /// kids and the older audiences play as written. Null for a show without a story (a stage
  /// set's play-through, the built-in sample show): it plays for the family's audience setting
  /// ([showAudienceProvider], read once when the screen opens; the little ones' limits when it
  /// can't be read).
  final StoryAudience? audience;

  /// The detail level the stage plays at, pinned (tests and the developer labs; plan
  /// lit-figures-and-shadows, ADR-0037); null: the stage measures its own speed and keeps the
  /// level per device ([StagePace]). No family-facing setting.
  final StageDetail? detail;

  /// Gets a [TheaterProbe] of the stage once it has loaded (tests only).
  @visibleForTesting
  final void Function(TheaterProbe probe)? onProbe;

  /// The probe of the theater screen whose element is [context], once its stage has loaded; null
  /// otherwise. For tests of a screen they don't build themselves (the app's sample show).
  @visibleForTesting
  static TheaterProbe? probeOf(BuildContext context) => switch (context) {
        StatefulElement(
          state: _TheaterScreenState(:final _game, :final _captionLayout)
        )
            when _game.isLoaded =>
          _GameProbe(_game, _captionLayout),
        _ => null,
      };

  @override
  ConsumerState<TheaterScreen> createState() => _TheaterScreenState();
}

/// Letterbox color around the stage: black, like the frame around the stage opening (plan
/// lights-quick-wins; the owner, 2026-12-26: it stays black in every look).
const _letterbox = Color(0xFF000000);

/// How long the frame's marks stay after the last touch.
const _marksStay = Duration(seconds: 3);

class _TheaterScreenState extends ConsumerState<TheaterScreen> {
  late final TheaterGame _game = TheaterGame(
    cast: widget.script.script.cast,
    scenes: widget.script.script.scenes,
    images: widget.images,
    mood: widget.script.script.mood,
    style: widget.script.script.style,
    look: widget.script.script.look,
    opening: widget.script.script.opening,
  );
  late final VoiceSource _voice =
      widget.voice ?? ref.read(stageSoundProvider).voice();

  /// Plays recorded lines; only made when the show has clips.
  late final AudioPlayback? _playback = widget.clips == null
      ? null
      : widget.playback ??
          (_madePlayback = ref.read(stageSoundProvider).playback()).player;

  /// The player this screen made (and frees when it closes); null when the caller passed one.
  StagePlayback? _madePlayback;
  CaptionStyle _captionStyle = StagePreferences.defaultCaptionStyle;
  CaptionBackground _captionBackground =
      StagePreferences.defaultCaptionBackground;
  String? _captionFont;

  /// What the caption overlay laid out last (the probe).
  final _captionLayout = CaptionLayoutHolder();

  /// Whether the frame's marks show, and the timer that fades them.
  var _marksShown = true;
  Timer? _marksTimer;

  /// Whether the family holds the show (plan player-pause), for the frame, the veil and the
  /// captions' pages; the app leaving the foreground holds it too ([_lifecycle]).
  final _paused = ValueNotifier<bool>(false);
  late final AppLifecycleListener _lifecycle;
  TimelineRunner? _runner;

  /// The show holds the sound focus while the theater is open, so no spoken screen hint talks
  /// over it (`audio`, plan screen-hints).
  late final SoundFocus _focus = ref.read(stageSoundProvider).focus;
  SoundClaim? _claim;
  var _finished = false;
  var _closed = false;

  /// The detail meter (null while the level is pinned or not read yet), the good shows in a
  /// row it started with, and how long a frame lasts on this display.
  StagePace? _pace;
  int _goodShows = 0;
  double _frameMs = 1000 / 60;

  @override
  void initState() {
    super.initState();
    _claim = _focus.claim(SoundUse.show);
    unawaited(SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]));
    unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    _touched();
    // The show's pause takes over from the engine's own pause in the background.
    _game.pauseWhenBackgrounded = false;
    // The app no longer shown (background, a call taken, the app switcher): the show holds
    // and stays held on return. Not on `inactive`: Android passes through it when the theater
    // turns the screen to landscape, and with a pulled-down shade or another window focused.
    _lifecycle = AppLifecycleListener(onHide: _pause);
    Future.wait([_game.loaded, _readStyles()]).then((_) {
      if (!mounted || _closed) return;
      _play();
      // After the show started (a failing test callback must not keep it from playing); the opening
      // transition has only just begun.
      widget.onProbe?.call(_GameProbe(_game, _captionLayout));
    });
  }

  /// A touch anywhere: the frame's marks show, and fade three seconds later.
  void _touched() {
    _marksTimer?.cancel();
    _marksTimer = Timer(_marksStay, () {
      // A held show keeps its marks: a child must find "go on".
      if (mounted && !_paused.value) setState(() => _marksShown = false);
    });
    if (!_marksShown && mounted) setState(() => _marksShown = true);
  }

  /// Reads the styles (constructor overrides first) before the show starts.
  Future<void> _readStyles() async {
    // Asked before the first await: the screen may be gone once the preferences are read.
    final definitions = widget.looks == null ? _lookCatalog() : null;
    final showAudience = widget.audience == null
        ? _showAudience()
        : Future.value(widget.audience);
    final preferences = StagePreferences();
    final cue = widget.cueStyle ?? await preferences.cueStyle();
    final caption = widget.captionStyle ?? await preferences.captionStyle();
    final background =
        widget.captionBackground ?? await preferences.captionBackground();
    final font = widget.captionBackground != null
        ? widget.captionFont
        : await preferences.captionFont();
    final look = widget.effectsLook ?? await preferences.effectsLook();
    final weatherLooks =
        widget.weatherLooks ?? await preferences.weatherLooks();
    final kept = widget.detail == null ? await preferences.detail() : null;
    final looks = widget.looks ?? await definitions!;
    await _game.loaded;
    if (!mounted) return;
    if (widget.detail case final pinned?) {
      _game.detail = pinned;
    } else if (kept != null) {
      final start = startDetail(
          kept: kept.level,
          keptVersion: kept.version,
          version: stageAppVersion,
          goodShows: kept.goodShows);
      // A step up starts the count again.
      _goodShows = start == kept.level ? kept.goodShows : 0;
      _game.detail = start;
      _pace = StagePace(
        level: start,
        frameMs: _frameMs,
        sceneIndex: () => _game.sceneIndex,
        calm: () => _game.calmForDetail,
        onLevel: (level) => _game.detail = level,
      );
    }
    await _game.useStyle(look.styleFor(widget.script.script.style));
    if (!mounted) return;
    final audience = await showAudience ?? StoryAudience.little;
    if (!mounted) return;
    _game.useLooks(looks,
        weatherLooks: weatherLooks.on, limits: limitsFor(audience));
    _game.cueStyle = cue;
    setState(() {
      _captionStyle = caption;
      _captionBackground = background;
      _captionFont = font;
    });
  }

  /// The family's audience for a show without a story; the little ones' when the setting can't
  /// be read (the safe side).
  Future<StoryAudience> _showAudience() async {
    final read = ref.read(showAudienceProvider);
    try {
      return await read();
    } on Object {
      return StoryAudience.little;
    }
  }

  /// The theater's look definitions; the empty catalog when they can't be read (the show
  /// plays the neutral looks with the fallback glows; the error is reported).
  Future<LookCatalog> _lookCatalog() async {
    final catalog = ref.read(lookCatalogProvider.future);
    try {
      return await catalog;
    } on Object catch (error, stack) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'theater',
        context: ErrorDescription('while reading the look definitions'),
      ));
      return LookCatalog.empty();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _game.reduceMotion = MediaQuery.disableAnimationsOf(context);
    final rate = View.maybeOf(context)?.display.refreshRate ?? 0;
    _frameMs = rate > 1 ? 1000 / rate : 1000 / 60;
    _pace?.frameMs = _frameMs;
  }

  void _play() {
    if (!(_claim?.held ?? false)) _claim = _focus.claim(SoundUse.show);
    final runner = TimelineRunner(
      stage: _game,
      voice: _voice,
      language: widget.language,
      clips: widget.clips,
      playback: _playback,
    );
    _runner = runner;
    if (_paused.value) runner.pause();
    _pace?.begin();
    setState(() => _finished = false);
    runner.play(widget.script).then(
      (_) => _showEnd(runner),
      onError: (Object error, StackTrace stack) {
        FlutterError.reportError(FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'theater',
          context: ErrorDescription('while playing a show'),
        ));
        _showEnd(runner);
      },
    );
  }

  /// Holds the show; a hold asked for before the show started holds it from its start.
  void _pause() {
    if (_paused.value || _finished || _closed) return;
    final runner = _runner;
    if (runner != null) {
      runner.pause();
      // Ended, its end not shown yet: nothing left to hold.
      if (!runner.paused) return;
    }
    _paused.value = true;
    _marksTimer?.cancel();
    if (mounted) setState(() => _marksShown = true);
  }

  /// Lets the held show go on from where it was; the marks fade again three seconds later.
  void _goOn() {
    if (!_paused.value) return;
    _paused.value = false;
    _runner?.resume();
    if (mounted) setState(_touched);
  }

  void _togglePause() => _paused.value ? _goOn() : _pause();

  void _showEnd(TimelineRunner runner) {
    if (!mounted || _closed || !identical(runner, _runner)) return;
    _endPace(finished: true);
    _game.clearCaption();
    setState(() => _finished = true);
  }

  /// A show ended ([finished]) or the stage closed: the meter stops and, when it measured
  /// anything, keeps the level and the good shows in a row for the next show (ADR-0037).
  void _endPace({required bool finished}) {
    final pace = _pace;
    if (pace == null || !pace.listening) return;
    pace.end();
    if (pace.windowP90s.isEmpty && !pace.stepped) return;
    _goodShows = goodShowsAfter(_goodShows,
        stepped: pace.stepped, finished: finished, good: pace.good);
    final level = pace.level, goodShows = _goodShows;
    unawaited(Future(() => StagePreferences().setDetail(level,
        version: stageAppVersion,
        goodShows: goodShows)).catchError((Object _) {}));
  }

  /// Leaves the theater; the pop handler stops the show (nothing happens if there is no route to
  /// go back to, so the show never freezes behind a screen that stays).
  void _close() => Navigator.of(context).maybePop();

  @override
  void dispose() {
    _endPace(finished: false);
    _closed = true;
    _claim?.release();
    _runner?.cancel();
    unawaited(_madePlayback?.release());
    _marksTimer?.cancel();
    _lifecycle.dispose();
    _paused.dispose();
    _game.caption.dispose();
    _game.speakerHead.dispose();
    _game.captionFacts.dispose();
    // Flutter can't read the previous preferences; the app sets none, so restore Flutter's
    // defaults (all orientations, both system bars).
    unawaited(SystemChrome.setPreferredOrientations(const []));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
        overlays: SystemUiOverlay.values));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dress = ref.watch(stageDressProvider);
    final safe = MediaQuery.paddingOf(context);
    // With a screen reader the marks stay: what can't be seen can't be found by touch.
    final paused = _paused.value;
    final marks = _marksShown ||
        _finished ||
        paused ||
        MediaQuery.accessibleNavigationOf(context);
    final fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 300);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _closed = true;
          _runner?.cancel();
        }
      },
      child: Scaffold(
        backgroundColor: _letterbox,
        body: PauseKeys(
          enabled: !_finished && !_closed,
          onToggle: _togglePause,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => _touched(),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final box = StageGeometry.stageBox(constraints.biggest);
                final unit = box.height * StageGeometry.captionFontFraction;
                final below = constraints.maxHeight - safe.bottom - box.bottom;
                // The ways on at the end stand in the black under the stage where it is high
                // enough for them, else over the covered stage.
                final endBelow = below >= _endBandHeight;
                // A subtitle's two-line slot under the picture stays free of the note.
                final noteTop = box.bottom + unit * _subtitleSlotUnits;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fromRect(
                      rect: box,
                      child: ClipRect(
                        key: const ValueKey('stage'),
                        // The stage takes no keys (it would swallow them all): the screen's
                        // pause keys keep the focus.
                        child: GameWidget(game: _game, autofocus: false),
                      ),
                    ),
                    Positioned.fromRect(
                        rect: box, child: PausedVeil(shown: paused)),
                    Positioned.fill(
                      child: CaptionOverlay(
                        caption: _game.caption,
                        stageBox: box,
                        style: _captionStyle,
                        background: _captionBackground,
                        fontFamily: captionFontOf(
                            _captionFont, dress.captionFonts(context)),
                        facts: _game.captionFacts,
                        dress: dress,
                        safe: safe,
                        layout: _captionLayout,
                        paused: _paused,
                      ),
                    ),
                    if (paused)
                      Positioned.fromRect(
                        rect: box,
                        child: PausedGoOn(
                            dress: dress,
                            label: l10n.theaterGoOn,
                            onGoOn: _goOn),
                      ),
                    if (_finished)
                      Positioned(
                        left: safe.left,
                        right: safe.right,
                        top: endBelow ? box.bottom : box.top,
                        bottom: endBelow
                            ? safe.bottom
                            : constraints.maxHeight - box.bottom,
                        child: Center(
                          // Scrolls when the ways on don't fit a low place at a large text
                          // size.
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: Wrap(
                              key: const ValueKey('showEnd'),
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 16,
                              runSpacing: 12,
                              children: [
                                KeyedSubtree(
                                  key: const ValueKey('replay'),
                                  child: dress.endAction(context,
                                      label: l10n.theaterReplay,
                                      icon: Icons.replay,
                                      mark: StageMark.replay,
                                      primary: true,
                                      onPressed: _play),
                                ),
                                for (final action in widget.endActions)
                                  KeyedSubtree(
                                    key: ValueKey(action.id),
                                    child: dress.endAction(context,
                                        label: action.label(l10n),
                                        icon: action.icon,
                                        mark: action.mark,
                                        primary: false,
                                        onPressed: () =>
                                            action.onPressed(context)),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    // Portrait (an iPad keeps it with multitasking on): the stage is a strip; the
                    // note below it suggests turning the device (usability review U15).
                    if (!_finished &&
                        constraints.maxHeight > constraints.maxWidth &&
                        constraints.maxHeight - safe.bottom - noteTop >= 64)
                      Positioned(
                        left: 16,
                        right: 16,
                        top: noteTop,
                        child: Center(
                          child: KeyedSubtree(
                            key: const ValueKey('turnDevice'),
                            child: dress.frameNote(context,
                                mark: StageMark.turnDevice,
                                text: l10n.theaterTurnDevice),
                          ),
                        ),
                      ),
                    SafeArea(
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: AnimatedOpacity(
                            key: const ValueKey('frameMarks'),
                            opacity: marks ? 1 : 0,
                            duration: fade,
                            child: KeyedSubtree(
                              key: const ValueKey('close'),
                              child: dress.frameMark(context,
                                  mark: StageMark.close,
                                  label: l10n.theaterClose,
                                  onPressed: _close),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // The pause mark, opposite the close mark (plan player-pause): it holds the
                    // show and, held, lets it go on; none at the end, where "Play again" is.
                    if (!_finished)
                      SafeArea(
                        child: Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: AnimatedOpacity(
                              opacity: marks ? 1 : 0,
                              duration: fade,
                              child: KeyedSubtree(
                                key: const ValueKey('pause'),
                                child: dress.frameMark(context,
                                    mark: paused
                                        ? StageMark.play
                                        : StageMark.pause,
                                    label: paused
                                        ? l10n.theaterGoOn
                                        : l10n.theaterPause,
                                    onPressed: _togglePause),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The least height of the black under the stage that takes the ways on at a show's end.
const _endBandHeight = 104.0;

/// How far under the picture the "turn the device" note starts, in caption units: under a
/// subtitle's two lines at the largest counted text size, with its gaps.
const _subtitleSlotUnits = 5.4;
