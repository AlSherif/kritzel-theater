// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceRef;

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

  /// Not run: what the step makes was there already (plan one-tap-from-anywhere: a saved
  /// picture's look, cut or parts, a chosen stage set).
  alreadyThere,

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

/// One row of the progress view: [step] for [picture] (its index; null for the whole run),
/// and what it [made] (or what was there already): the thing whose page the row opens.
final class OneTapRow {
  const OneTapRow(this.step, this.picture, this.state, {this.made});

  final OneTapStep step;
  final int? picture;
  final OneTapState state;

  /// What the step made, once it is done, or what was already there: a picture (its look, its
  /// figures and their parts show on its page), the stage set, the story. Null while there is
  /// nothing to open.
  final ResourceRef? made;

  OneTapRow withState(OneTapState state, {ResourceRef? made}) =>
      OneTapRow(step, picture, state, made: made ?? this.made);

  @override
  bool operator ==(Object other) =>
      other is OneTapRow &&
      other.step == step &&
      other.picture == picture &&
      other.state == state &&
      other.made == made;

  @override
  int get hashCode => Object.hash(step, picture, state, made);

  @override
  String toString() =>
      'OneTapRow($step, $picture, $state${made == null ? '' : ', $made'})';
}

/// What one picture of a run still needs (plan one-tap-from-anywhere): the steps that are
/// there already show as [OneTapState.alreadyThere] and don't run. [ref] is the picture, for
/// the rows' links.
typedef OneTapPicture = ({bool look, bool cut, bool parts, ResourceRef? ref});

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
    return OneTapSession.from([
      for (var i = 0; i < pictures; i++)
        (look: true, cut: true, parts: true, ref: null),
    ], analyze: analyze);
  }

  /// A new run over [pictures], each with the steps it still needs (plan
  /// one-tap-from-anywhere): a step a picture needs no more is a row "already there". With
  /// [analyze] the run uses the AI (the look and the parts have rows). With [stageSet] the run
  /// plays on that stage set: no picture rows, and the stage set is already there.
  factory OneTapSession.from(List<OneTapPicture> pictures,
      {required bool analyze, ResourceRef? stageSet}) {
    if (pictures.isEmpty && stageSet == null) {
      throw ArgumentError.value(pictures, 'pictures');
    }
    OneTapRow row(OneTapStep step, int i, bool runs, ResourceRef? ref) => runs
        ? OneTapRow(step, i, OneTapState.waiting)
        : OneTapRow(step, i, OneTapState.alreadyThere, made: ref);
    return OneTapSession._([
      for (final (i, p) in pictures.indexed) ...[
        if (analyze) row(OneTapStep.looking, i, p.look, p.ref),
        row(OneTapStep.cutting, i, p.cut, p.ref),
        if (analyze) row(OneTapStep.parts, i, p.parts, p.ref),
      ],
      stageSet == null
          ? const OneTapRow(OneTapStep.stageSet, null, OneTapState.waiting)
          : OneTapRow(OneTapStep.stageSet, null, OneTapState.alreadyThere,
              made: stageSet),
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

  /// [step] (for [picture]) in [state], with what it [made] (kept when not given). A row that
  /// is already there stays so: nothing ran for it.
  OneTapSession withRow(OneTapStep step, int? picture, OneTapState state,
          {ResourceRef? made}) =>
      OneTapSession._([
        for (final r in rows)
          r.step == step &&
                  r.picture == picture &&
                  r.state != OneTapState.alreadyThere
              ? r.withState(state, made: made)
              : r,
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
