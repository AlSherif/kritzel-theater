// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show
        Backdrop,
        CastMember,
        Cut,
        EnterStep,
        ExitStep,
        Narrator,
        Placement,
        RoleId,
        RoleSpeaker,
        SayStep,
        Scene,
        SceneLook,
        ScriptLimits,
        ShowFigure,
        StagePoint,
        StageDirection,
        StoryScript,
        TimelineStep,
        TogetherStep,
        WiggleStep,
        skyTimeHint;

/// Foot line of the figures that enter in the stage preview (share of the stage height).
const previewGround = 0.8;

/// The lines of the show, in the story language.
typedef ShowTexts = ({
  String opening,
  String Function(String name) hello,
  String helloUnnamed,
  String ending,
  String unnamed,
});

/// The look of every scene of an automatic show that shows the light words [lightKinds] (its
/// pictures' and its figures'): nobody set a time, so it plays at the time the drawn sky
/// suggests ([skyTimeHint]: a moon or stars without a sun say night), else as any plain scene, a
/// clear day. One time for the whole show: nobody asked for a change of time on the way.
SceneLook showLook(Iterable<String> lightKinds) =>
    switch (skyTimeHint(lightKinds)) {
      final time? => SceneLook(time: time),
      null => SceneLook.plain,
    };

/// The short automatic show of "try on stage": the curtain opens on [backdrop]; figures in
/// place ([ShowFigure.at]) stand there at their size from the start, the others enter from
/// alternating sides; each acting figure says hello with its name (speaking) or wiggles
/// (silent); the narrator ends and all that move exit (a figure in place that doesn't move
/// ([ShowFigure.moves]) stays where it is). Nobody bounces in between (owner, 2026-12-14).
/// [lightKinds] are the light words of the backdrop's picture and the figures: they suggest the
/// time ([showLook]).
///
/// Throws an [ArgumentError] for more than [ScriptLimits.maxCharacters] figures.
StoryScript buildPreviewScript({
  required Backdrop backdrop,
  required List<ShowFigure> figures,
  required ShowTexts texts,
  Iterable<String> lightKinds = const [],
}) {
  if (figures.length > ScriptLimits.maxCharacters) {
    throw ArgumentError('At most ${ScriptLimits.maxCharacters} figures, '
        'got ${figures.length}');
  }
  RoleId role(int i) => RoleId('figure-${i + 1}');
  final cast = [
    for (var i = 0; i < figures.length; i++)
      CastMember(
        id: role(i),
        name: figures[i].name ?? texts.unnamed,
        figure: figures[i].figure,
      ),
  ];
  final placed = [
    for (var i = 0; i < figures.length; i++)
      if (figures[i].at != null) i
  ];
  final entering = [
    for (var i = 0; i < figures.length; i++)
      if (figures[i].at == null) i
  ];
  final moving = [
    for (var i = 0; i < figures.length; i++)
      if (figures[i].moves || figures[i].at == null) i
  ];

  TimelineStep together(List<TimelineStep> steps) =>
      steps.length == 1 ? steps.single : TogetherStep(steps);

  List<TimelineStep> greet(int i) => [
        if (figures[i].acts)
          figures[i].speaks
              ? SayStep(
                  RoleSpeaker(role(i)),
                  switch (figures[i].name) {
                    final name? => texts.hello(name),
                    null => texts.helloUnnamed,
                  })
              : WiggleStep(role(i)),
      ];

  final timeline = <TimelineStep>[
    SayStep(const Narrator(), texts.opening),
    for (final i in placed) ...greet(i),
    for (var j = 0; j < entering.length; j++) ...[
      EnterStep(
        role(entering[j]),
        StagePoint(0.15 + 0.7 * (j + 0.5) / entering.length, previewGround),
        from: j.isEven ? StageDirection.left : StageDirection.right,
      ),
      ...greet(entering[j]),
    ],
    SayStep(const Narrator(), texts.ending),
    if (moving.isNotEmpty)
      together([
        for (final i in moving)
          ExitStep(role(i),
              toward: i.isEven ? StageDirection.left : StageDirection.right),
      ]),
  ];

  return StoryScript(cast: cast, scenes: [
    Scene(
      id: 'stage-preview',
      // The show's opening reveals it.
      transition: const Cut(),
      look: showLook(lightKinds),
      backdrop: backdrop,
      onStage: [
        for (final i in placed)
          Placement(
              role: role(i),
              at: figures[i].at!,
              facing: figures[i].facing,
              scale: placementScale(figures[i].scale)),
      ],
      timeline: timeline,
    ),
  ]);
}

/// A stage set figure's [scale] as a placement's scale: in the script's range.
double placementScale(double scale) =>
    scale.clamp(ScriptLimits.minScale, ScriptLimits.maxScale).toDouble();
