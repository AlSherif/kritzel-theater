// SPDX-License-Identifier: AGPL-3.0-or-later

/// The steps of the one-tap story (plan one-tap-story): per picture the AI looks at it, the
/// figures are cut out and (when the AI may look) the actors' parts and mouths are found (plan
/// mouths); then the stage set is made and the story written.
enum OneTapStep {
  /// Choosing from the family's library on the device ("One idea, one tap").
  choosing,

  /// The AI scan of one picture (only when the AI may look).
  looking,

  /// Finding and cutting out one picture's figures (on the device).
  cutting,

  /// Finding the parts and mouths of one picture's actors (only when the AI may look; plan
  /// mouths).
  parts,

  /// Making the stage set from every picture.
  stageSet,

  /// Writing the story.
  writing;

  /// Whether the step is done once per picture.
  bool get perPicture => this == looking || this == cutting || this == parts;
}

/// Where one step is.
enum OneTapState {
  waiting,
  running,
  done,

  /// It failed, and the run went on without it (a failed scan cuts on the device alone).
  failedOn,

  /// Done for some, not for all, and the run went on (actors whose parts request failed or
  /// would have passed the amount agreed to: they wobble instead of moving their mouths).
  partly,

  /// It failed, and the run ended there.
  failed,

  /// Not done: the family stopped before it.
  stopped,
}

/// One row of the progress view: [step] for [picture] (its index; null for the whole run).
final class OneTapRow {
  const OneTapRow(this.step, this.picture, this.state);

  final OneTapStep step;
  final int? picture;
  final OneTapState state;

  OneTapRow withState(OneTapState state) => OneTapRow(step, picture, state);

  @override
  bool operator ==(Object other) =>
      other is OneTapRow &&
      other.step == step &&
      other.picture == picture &&
      other.state == state;

  @override
  int get hashCode => Object.hash(step, picture, state);

  @override
  String toString() => 'OneTapRow($step, $picture, $state)';
}

/// The state of one run of the one-tap story (plan one-tap-story, D9): its rows, in the order
/// they run, and whether the family asked to stop. Immutable; each change makes a new one.
///
/// Its rules: every row starts waiting; one runs at a time; "Stop" ([stopping]) ends the run
/// after the running row, and every row still waiting is then [OneTapState.stopped]. What a
/// finished row made (a paid scan answer, the saved figures, the stage set) stays, and a story
/// that still arrives after "Stop" is kept as a draft (never dropping AI output).
final class OneTapSession {
  OneTapSession._(List<OneTapRow> rows, {this.stopping = false})
      : rows = List.unmodifiable(rows);

  /// A new run over [pictures] pictures; with [analyze] the AI looks at each first.
  factory OneTapSession.start(int pictures, {required bool analyze}) {
    if (pictures < 1) throw ArgumentError.value(pictures, 'pictures');
    return OneTapSession._([
      for (var i = 0; i < pictures; i++) ...[
        if (analyze) OneTapRow(OneTapStep.looking, i, OneTapState.waiting),
        OneTapRow(OneTapStep.cutting, i, OneTapState.waiting),
        if (analyze) OneTapRow(OneTapStep.parts, i, OneTapState.waiting),
      ],
      const OneTapRow(OneTapStep.stageSet, null, OneTapState.waiting),
      const OneTapRow(OneTapStep.writing, null, OneTapState.waiting),
    ]);
  }

  /// A run of "One idea, one tap" (plan story-types-b-c): choosing from the library, then
  /// writing.
  factory OneTapSession.idea() => OneTapSession._(const [
        OneTapRow(OneTapStep.choosing, null, OneTapState.waiting),
        OneTapRow(OneTapStep.writing, null, OneTapState.waiting),
      ]);

  final List<OneTapRow> rows;

  /// The family asked to stop: the run ends after the running row.
  final bool stopping;

  /// The row of [step] (for [picture]); null when the run has none (no AI scan).
  OneTapRow? rowOf(OneTapStep step, [int? picture]) =>
      rows.where((r) => r.step == step && r.picture == picture).firstOrNull;

  /// [step] (for [picture]) in [state].
  OneTapSession withRow(OneTapStep step, int? picture, OneTapState state) =>
      OneTapSession._([
        for (final r in rows)
          r.step == step && r.picture == picture ? r.withState(state) : r,
      ], stopping: stopping);

  /// "Stop": the running row ends as it does, nothing after it starts.
  OneTapSession stop() => OneTapSession._(rows, stopping: true);

  /// The run ended by "Stop": every row still waiting is marked stopped.
  OneTapSession stopped() => OneTapSession._([
        for (final r in rows)
          r.state == OneTapState.waiting || r.state == OneTapState.running
              ? r.withState(OneTapState.stopped)
              : r,
      ], stopping: true);

  /// Whether a row is running.
  bool get running => rows.any((r) => r.state == OneTapState.running);

  /// Whether "Stop" may still be asked: the run hasn't ended and wasn't asked to stop.
  bool get canStop =>
      !stopping && rows.any((r) => r.state == OneTapState.waiting || r.running);

  /// The row running now; null between rows and at the end.
  OneTapRow? get current =>
      rows.where((r) => r.state == OneTapState.running).firstOrNull;
}

extension on OneTapRow {
  bool get running => state == OneTapState.running;
}
