// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';

const fox = RoleId('fox');
const hedgehog = RoleId('hedgehog');
const owl = RoleId('owl');
const ghost = RoleId('ghost');

const left = StagePoint(0.3, 0.9);
const middle = StagePoint(0.5, 0.9);
const right = StagePoint(0.7, 0.9);

/// A line of [count] words (at speed 1.0, each word takes 0.4 s).
String words(int count) => List.filled(count, 'word').join(' ');

const foxMember = CastMember(id: fox, name: 'Fox', figure: FigureRef('f-fox'));
const hedgehogMember = CastMember(
  id: hedgehog,
  name: 'Hedgehog',
  figure: FigureRef('f-hedgehog'),
  voice: Voice(pitch: 0.8, speed: 0.5),
);
const owlMember = CastMember(
  id: owl,
  name: 'Owl',
  figure: FigureRef('f-owl'),
  voice: Voice(pitch: 1.5, speed: 2.0),
);

/// A script within all caps: an image backdrop, a composed canvas entered with a pan, and a
/// travel with `during` steps. Estimated length: 1.1 s (opening) + 13.5 s + 11.3 s + 19.1 s +
/// 1.8 s (closing) = 46.8 s.
StoryScript sampleScript() => StoryScript(
      cast: const [foxMember, hedgehogMember, owlMember],
      scenes: [
        // 4 + 1.5 + 2 + 4 + 2 = 13.5 s (the opening covers its transition)
        Scene(
          id: 'meadow',
          backdrop: const ImageBackdrop(DrawingRef('d-meadow')),
          onStage: const [Placement(role: fox, at: left)],
          timeline: [
            SayStep(const Narrator(), words(10)),
            const EnterStep(hedgehog, right, from: StageDirection.right),
            SayStep(const RoleSpeaker(fox), words(5)),
            SayStep(const RoleSpeaker(hedgehog), words(5)),
            TogetherStep([
              const MoveStep(fox, middle),
              const BounceStep(hedgehog),
              SayStep(const Narrator(), words(5)),
            ]),
          ],
        ),
        // 2 (pan) + 4 + 1 + 0.5 + 1 + 0.3 + 1 + 1.5 = 11.3 s
        Scene(
          id: 'village',
          transition: const Pan(),
          backdrop: CanvasBackdrop(
            fill:
                const GradientFill(topArgb: 0xFF87CEEB, bottomArgb: 0xFFFFFFFF),
            items: const [
              BackdropItem(
                  figure: FigureRef('f-tree'),
                  at: StagePoint(0.2, 0.8),
                  scale: 1.5),
              BackdropItem(
                  figure: FigureRef('f-house'),
                  at: StagePoint(0.8, 0.8),
                  facing: Facing.left),
            ],
          ),
          onStage: const [
            Placement(role: fox, at: left),
            Placement(role: hedgehog, at: right, facing: Facing.left),
          ],
          timeline: [
            SayStep(const RoleSpeaker(fox), words(10)),
            const SpinStep(hedgehog),
            const ScaleStep(fox, 1.5),
            const WiggleStep(fox),
            const FlipStep(hedgehog),
            const WaitStep(Duration(seconds: 1)),
            const ExitStep(hedgehog),
          ],
        ),
        // 1.1 (paper fade) + 6 (scroll; during is 3) + 1.5 + 8 + 1.5 + 1 = 19.1 s
        Scene(
          id: 'woods',
          transition: const Change(colour: ChangeColour.paper),
          onStage: const [Placement(role: fox, at: left)],
          travel: Travel(
            tile: CanvasBackdrop(
              fill: const SolidFill(0xFF228B22),
              items: const [
                BackdropItem(figure: FigureRef('f-tree'), at: middle)
              ],
            ),
            screens: 2,
            travellers: const [fox],
            during: [
              SayStep(const Narrator(), words(5)),
              const BounceStep(fox),
            ],
          ),
          timeline: [
            const EnterStep(hedgehog, right),
            SayStep(const RoleSpeaker(hedgehog), words(10)),
            const EnterStep(owl, middle),
            SayStep(const RoleSpeaker(owl), words(5)),
          ],
        ),
      ],
    );

/// A script with the fox and the hedgehog in the cast and one scene; the fox starts on stage.
StoryScript oneScene({
  List<CastMember> cast = const [foxMember, hedgehogMember],
  String id = 's',
  SceneTransition transition = Change.between,
  Backdrop? backdrop,
  List<Placement> onStage = const [Placement(role: fox, at: left)],
  Travel? travel,
  List<TimelineStep> timeline = const [WaitStep(Duration(seconds: 1))],
}) =>
    StoryScript(
      cast: cast,
      scenes: [
        Scene(
          id: id,
          transition: transition,
          backdrop: backdrop,
          onStage: onStage,
          travel: travel,
          timeline: timeline,
        ),
      ],
    );

/// An issue as a comparable record.
typedef Issue = (
  ScriptIssueKind, {
  int? scene,
  ScenePart? part,
  int? index,
  int? child,
  RoleId? role,
});

Issue issue(
  ScriptIssueKind kind, {
  int? scene,
  ScenePart? part,
  int? index,
  int? child,
  RoleId? role,
}) =>
    (kind, scene: scene, part: part, index: index, child: child, role: role);

/// All issues of [script] (warnings included), in validation order, optionally without [except].
List<Issue> issuesOf(StoryScript script,
    {Set<ScriptIssueKind> except = const {}}) {
  final issues = switch (validateScript(script)) {
    ValidScript(:final warnings) => warnings,
    InvalidScript(:final issues) => issues,
  };
  return [
    for (final i in issues)
      if (!except.contains(i.kind))
        issue(i.kind,
            scene: i.scene,
            part: i.part,
            index: i.index,
            child: i.child,
            role: i.role),
  ];
}
