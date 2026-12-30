// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart'
    show
        EnterStep,
        FigureRef,
        RoleId,
        ScriptLimits,
        StoryScript,
        TimelineStep,
        TogetherStep,
        TransformStep;
import '../../stage_sets/stage_sets_model.dart' show StageRole;
import 'story_request.dart';

/// "Everyone plays" (ADR-0035; plan one-tap-from-anywhere, Decisions 5 and 6): the figures of
/// [request] that must be on stage at least once, in the request's order. None unless the
/// brief asks ([StoryBrief.everyonePlays]). Otherwise every figure of the family's own
/// material (not one the library only offers) that can act or move, by the library's facts or
/// by how it stands on one of the chosen stage sets, except those the family left out
/// ([StoryBrief.leftOut]) and those the library no longer has; at most
/// [ScriptLimits.maxCharacters], the first in the order (the others are offered to the writer
/// as before: [beyondRequiredCast]).
List<StoryFigure> requiredCast(StoryRequest request) =>
    _wanted(request).take(ScriptLimits.maxCharacters).toList();

/// The figures "Everyone plays" would require beyond the cast limit ([requiredCast]): the
/// screen names them before sending ("6 can have a role; the others stay in the picture").
List<StoryFigure> beyondRequiredCast(StoryRequest request) =>
    _wanted(request).skip(ScriptLimits.maxCharacters).toList();

Iterable<StoryFigure> _wanted(StoryRequest request) sync* {
  final brief = request.brief;
  if (!brief.everyonePlays) return;
  final leftOut = brief.leftOut.toSet();
  final active = <FigureRef>{
    for (final place in request.places)
      if (!place.optional)
        for (final placed in place.screen.figures)
          if (placed.role != StageRole.fixed) placed.figure,
  };
  for (final figure in request.figures) {
    final facts = figure.facts;
    if (figure.optional || facts == null || facts.plate) continue;
    if (leftOut.contains(figure.ref)) continue;
    if (facts.role != StageRole.fixed || active.contains(figure.ref)) {
      yield figure;
    }
  }
}

/// The figures of [required] that are on stage in no scene of [script]: a figure is on stage
/// when a role cast with it is placed in a scene or enters in one (it need not speak), or when
/// a placement or a transformation shows it.
List<FigureRef> castMissing(StoryScript script, Iterable<FigureRef> required) {
  final figureOf = {for (final member in script.cast) member.id: member.figure};
  final onStage = <FigureRef>{};
  void role(RoleId id) {
    if (figureOf[id] case final figure?) onStage.add(figure);
  }

  void visit(TimelineStep step) {
    switch (step) {
      case EnterStep(role: final id):
        role(id);
      case TransformStep(:final to):
        onStage.add(to);
      case TogetherStep(:final steps):
        steps.forEach(visit);
      default:
        break;
    }
  }

  for (final scene in script.scenes) {
    for (final placement in scene.onStage) {
      role(placement.role);
      if (placement.figure case final figure?) onStage.add(figure);
    }
    [...?scene.travel?.during, ...scene.timeline].forEach(visit);
  }
  return [
    for (final figure in {...required})
      if (!onStage.contains(figure)) figure,
  ];
}

/// What the writer is asked in the one repair of "Everyone plays": to bring [missing] on stage,
/// changing nothing else.
String everyonePlaysRepair(List<StoryFigure> missing) =>
    'Everyone plays: these figures are in no scene yet. Cast each of them and '
    'place it in a scene or let it enter, where it fits best; it need not '
    'speak. Change nothing else: '
    '${[
      for (final f in missing)
        '${f.alias}${switch (f.facts?.name) {
          final name? => ' ($name)',
          null => '',
        }}'
    ].join('; ')}.';

/// The figures "Everyone plays" asked for that [script] doesn't bring on stage
/// ([requiredCast], [castMissing]), as the request names them: for the repair and for the
/// review's note.
List<StoryFigure> missingCast(StoryRequest request, StoryScript script) {
  final required = requiredCast(request);
  final missing =
      castMissing(script, [for (final figure in required) figure.ref]).toSet();
  return [
    for (final figure in required)
      if (missing.contains(figure.ref)) figure,
  ];
}
