// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/story_script/story_script.dart';

/// Foot line of the figures that enter in the stage preview (share of the stage height).
const previewGround = 0.8;

/// How long a figure in place (a stage set's live figure) takes to grow or shrink to its size.
const previewScaleDuration = Duration(milliseconds: 400);

/// A figure in the "try on stage" show.
final class ShowFigure {
  const ShowFigure({
    required this.figure,
    this.name,
    this.speaks = false,
    this.acts = true,
    this.moves = true,
    this.at,
    this.scale = 1.0,
    this.facing = Facing.right,
  });

  final FigureRef figure;

  /// The family's name for it; null = unnamed.
  final String? name;

  /// Says hello (it makes sounds); otherwise it wiggles.
  final bool speaks;

  /// Takes part: says hello or wiggles; otherwise it only stands and bounces along (no show
  /// sets this since the original setup went, plan default-roles).
  final bool acts;

  /// Bounces along and exits at the end; a fixed figure of a stage set never moves (it only
  /// speaks, ADR-0015).
  final bool moves;

  /// In place from the start (a stage set's live figure); null = it enters.
  final StagePoint? at;

  /// Size of a figure in place, relative to the base figure height (clamped to the script's
  /// scale range when played).
  final double scale;

  /// The side it looks to on the stage (the script's `Facing`); the theater turns the sprite by
  /// how it is drawn (ADR-0012).
  final Facing facing;
}

/// The lines of the show, in the story language.
typedef ShowTexts = ({
  String opening,
  String Function(String name) hello,
  String helloUnnamed,
  String ending,
  String unnamed,
});

/// The short automatic show of "try on stage": the curtain opens on [backdrop]; figures in
/// place ([ShowFigure.at]) start there (grown or shrunk to their size), the others enter from
/// alternating sides; each acting figure says hello with its name (speaking) or wiggles
/// (silent); all that move bounce together, the narrator ends and they exit (a figure in
/// place that doesn't move ([ShowFigure.moves]) stays where it is).
///
/// Throws an [ArgumentError] for more than [ScriptLimits.maxCharacters] figures.
StoryScript buildPreviewScript({
  required Backdrop backdrop,
  required List<ShowFigure> figures,
  required ShowTexts texts,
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

  final resize = [
    for (final i in placed)
      if ((figures[i].scale - 1).abs() > 0.05)
        ScaleStep(
            role(i),
            figures[i]
                .scale
                .clamp(ScriptLimits.minScale, ScriptLimits.maxScale),
            duration: previewScaleDuration),
  ];

  final timeline = <TimelineStep>[
    if (resize.isNotEmpty) together(resize),
    SayStep(const Narrator(), texts.opening),
    for (final i in placed) ...greet(i),
    for (var j = 0; j < entering.length; j++) ...[
      EnterStep(
        role(entering[j]),
        StagePoint(0.15 + 0.7 * (j + 0.5) / entering.length, previewGround),
        from: j.isEven ? StageSide.left : StageSide.right,
      ),
      ...greet(entering[j]),
    ],
    if (moving.isNotEmpty)
      together([
        for (final i in moving) BounceStep(role(i)),
      ]),
    SayStep(const Narrator(), texts.ending),
    if (moving.isNotEmpty)
      together([
        for (final i in moving)
          ExitStep(role(i),
              toward: i.isEven ? StageSide.left : StageSide.right),
      ]),
  ];

  return StoryScript(cast: cast, scenes: [
    Scene(
      id: 'stage-preview',
      transition: const Curtain(),
      backdrop: backdrop,
      onStage: [
        for (final i in placed)
          Placement(
              role: role(i), at: figures[i].at!, facing: figures[i].facing),
      ],
      timeline: timeline,
    ),
  ]);
}
