// SPDX-License-Identifier: AGPL-3.0-or-later

import 'stage_set.dart';

/// What the AI scan suggests for a draft from one image (plan stage-set-drafts, Decision 1): the
/// cut-outs taken out at first ([takenOut]) and the stage set's [title] and [setting] (the
/// drawing's description, the family's edits included). [F] is the figure id the caller uses
/// (`stories/domain` knows no `drawings` types).
typedef DraftHint<F> = ({Set<F> takenOut, String? title, String? setting});

/// A cut-out of an image as the draft rule sees it: its [id] and whether its default role is
/// fixed.
typedef DraftCutOut<F> = ({F id, bool fixed});

/// The hint of one image (plan stage-set-drafts, Decision 1): an image that wasn't [analysed] by
/// the AI scan gets none (it starts as without the AI); an analysed one takes out its cut-outs
/// whose default role is movable or actor (not fixed; [cutOuts] holds no background plates) and
/// suggests its description's stage set [title] and [setting].
DraftHint<F>? draftHintOf<F>(
        {required bool analysed,
        required Iterable<DraftCutOut<F>> cutOuts,
        String? title,
        String? setting}) =>
    analysed
        ? (
            takenOut: {
              for (final cutOut in cutOuts)
                if (!cutOut.fixed) cutOut.id
            },
            title: title,
            setting: setting,
          )
        : null;

/// The images one "make a stage set" run takes, in order, and whether some were left out: one
/// stage set holds at most [StageSetLimits.maxScreens] scenes, one per image, so only the first
/// ones are taken; with [onePerPhoto] every image becomes a stage set of its own, so all of them
/// are (plan stage-set-drafts, Decision 2).
({List<T> run, bool capped}) draftRun<T>(List<T> images,
    {required bool onePerPhoto}) {
  final run = onePerPhoto
      ? List<T>.of(images)
      : images.take(StageSetLimits.maxScreens).toList();
  return (run: run, capped: run.length < images.length);
}

/// The title and setting of one stage set drafted from several images: the first hinted title and
/// the first hinted setting win, each on its own, in image order ([hints] in that order, null for
/// an image without a hint).
({String? title, String? setting}) draftTitleAndSetting<F>(
    Iterable<DraftHint<F>?> hints) {
  final hinted = hints.nonNulls;
  return (
    title: hinted.map((h) => h.title).nonNulls.firstOrNull,
    setting: hinted.map((h) => h.setting).nonNulls.firstOrNull,
  );
}
