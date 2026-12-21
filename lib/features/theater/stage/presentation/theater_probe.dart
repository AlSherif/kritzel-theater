// SPDX-License-Identifier: AGPL-3.0-or-later

part of 'theater_screen.dart';

/// A read-only view of the stage for tests (integration tests take screenshots of moments inside
/// a transition). [TheaterScreen.onProbe] hands it out once the stage has loaded; no production
/// code uses it.
@visibleForTesting
abstract interface class TheaterProbe {
  /// The index of the scene last begun; null before the first.
  int? get sceneIndex;

  /// What the stage is busy with, and how far along it is (linear time, 0..1).
  StageActivity get activity;
  double get activityProgress;

  /// How far the curtain is closed, 0..1.
  double get curtainClosed;

  /// Opacity of the paper veil of a fade, 0..1.
  double get veilOpacity;

  /// The line being spoken: its role (null = narrator) and the speaker cue style shown; null
  /// when no line plays.
  ({RoleId? role, SpeakerCueStyle style})? get speakerCue;

  /// The style the effects play in: the story's, or the stage setting "Effects look"'s.
  StoryStyle get effectsStyle;

  /// How [role]'s figure talks (plan mouths): whether it has a mouth, whether it talks now, how
  /// it moves ([TalkMotion]; null: it doesn't move) and how far its mouth is open (0 closed);
  /// null when the role is not on stage.
  ({bool hasMouth, bool talking, TalkMotion? motion, double mouthOpen})? talkOf(
      RoleId role);

  /// Pauses the stage as soon as [condition] holds after an activity update or a frame; the Future completes
  /// then. The caller continues the show with [resume]. A new call replaces a pending one, whose
  /// Future then fails with a [StateError].
  Future<void> pauseWhen(bool Function(TheaterProbe probe) condition);

  /// Continues a stage paused by [pauseWhen].
  void resume();
}

/// The probe of a [TheaterGame]. (In this library because `TheaterProbe` is visible for tests
/// only.)
class _GameProbe implements TheaterProbe {
  _GameProbe(this._game);

  final TheaterGame _game;

  @override
  int? get sceneIndex => _game.sceneIndex;

  @override
  StageActivity get activity => _game.activity;

  @override
  double get activityProgress => _game.activityProgress;

  @override
  double get curtainClosed => _game.curtainClosed;

  @override
  double get veilOpacity => _game.veilOpacity;

  @override
  ({RoleId? role, SpeakerCueStyle style})? get speakerCue => _game.speakerCue;

  @override
  StoryStyle get effectsStyle => _game.style;

  @override
  ({bool hasMouth, bool talking, TalkMotion? motion, double mouthOpen})? talkOf(
      RoleId role) {
    final figure = _game.figures[role];
    return figure == null
        ? null
        : (
            hasMouth: figure.hasMouth,
            talking: figure.talking,
            motion: figure.talkMotion,
            mouthOpen: figure.mouthOpen,
          );
  }

  @override
  Future<void> pauseWhen(bool Function(TheaterProbe probe) condition) =>
      _game.pauseWhen(() => condition(this));

  @override
  void resume() => _game.resumeEngine();
}
