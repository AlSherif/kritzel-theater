// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';

/// The built-in sample show: a hand-written story that uses every step kind and every kind of
/// scenery, so the theater can be watched before there are drawings or AI stories.
///
/// German for [languageCode] `de`, English otherwise. The text is story content in two language
/// versions, not UI strings. Figures and drawings are demo ids; `DemoImages` paints crayon
/// drawings for them.
StoryScript sampleShow(String languageCode) {
  final t = languageCode == 'de' ? _german : _english;
  const fox = RoleId('fox');
  const hedgehog = RoleId('hedgehog');
  const owl = RoleId('owl');
  // Foot line above the caption band.
  const ground = 0.78;
  final forest = CanvasBackdrop(
    fill: const GradientFill(topArgb: 0xFF24452F, bottomArgb: 0xFF5C8A4E),
    items: const [
      BackdropItem(
          figure: FigureRef('demo-tree'),
          at: StagePoint(0.12, 0.8),
          scale: 1.6),
      BackdropItem(
          figure: FigureRef('demo-tree'),
          at: StagePoint(0.5, 0.75),
          scale: 1.3,
          facing: Facing.left),
      BackdropItem(
          figure: FigureRef('demo-tree'),
          at: StagePoint(0.88, 0.8),
          scale: 1.7),
    ],
  );
  return StoryScript(
    cast: [
      CastMember(id: fox, name: t.fox, figure: const FigureRef('demo-fox')),
      CastMember(
        id: hedgehog,
        name: t.hedgehog,
        figure: const FigureRef('demo-hedgehog'),
        voice: const Voice(pitch: 1.3, speed: 1.05),
      ),
      CastMember(
        id: owl,
        name: t.owl,
        figure: const FigureRef('demo-owl'),
        voice: const Voice(pitch: 0.8, speed: 0.9),
      ),
    ],
    scenes: [
      Scene(
        id: 'meadow',
        // The story's opening (a paper dissolve from dark) reveals the first scene.
        transition: const Cut(),
        backdrop: const ImageBackdrop(DrawingRef('demo-meadow')),
        onStage: const [Placement(role: hedgehog, at: StagePoint(0.3, ground))],
        timeline: [
          SayStep(const Narrator(), t.opening),
          const EnterStep(fox, StagePoint(0.7, ground),
              from: StageDirection.right),
          SayStep(const RoleSpeaker(fox), t.foxInvites),
          const BounceStep(hedgehog, times: 3),
          SayStep(const RoleSpeaker(hedgehog), t.hedgehogAgrees),
          TogetherStep(const [SpinStep(fox), WiggleStep(hedgehog)]),
          const MoveStep(hedgehog, StagePoint(0.45, ground)),
          const WaitStep(Duration(milliseconds: 500)),
        ],
      ),
      Scene(
        id: 'forest',
        // The fox stays in view and glides along; the hedgehog catches up during the travel.
        transition: const Pan(toward: StageDirection.right),
        backdrop: forest,
        onStage: const [
          Placement(
              role: fox, at: StagePoint(0.6, ground), facing: Facing.left),
        ],
        travel: Travel(
          tile: forest,
          screens: 2,
          toward: StageDirection.right,
          travellers: const [fox],
          during: const [EnterStep(hedgehog, StagePoint(0.35, ground))],
        ),
        timeline: [
          SayStep(const Narrator(), t.forest),
          SayStep(const RoleSpeaker(hedgehog), t.hedgehogScared),
          const FlipStep(fox),
          SayStep(const RoleSpeaker(fox), t.foxComforts),
          const ScaleStep(hedgehog, 1.3),
          SayStep(const RoleSpeaker(hedgehog), t.hedgehogBrave),
          TogetherStep(const [ExitStep(fox), ExitStep(hedgehog)]),
        ],
      ),
      Scene(
        id: 'oak',
        transition: Change.between,
        backdrop: CanvasBackdrop(
          fill: const GradientFill(topArgb: 0xFF1A2347, bottomArgb: 0xFF3D4F7A),
          items: const [
            BackdropItem(
                figure: FigureRef('demo-oak'),
                at: StagePoint(0.75, 0.95),
                scale: 2.4),
          ],
        ),
        onStage: const [
          Placement(role: owl, at: StagePoint(0.78, 0.55), facing: Facing.left),
        ],
        timeline: [
          TogetherStep(const [
            EnterStep(fox, StagePoint(0.25, ground)),
            EnterStep(hedgehog, StagePoint(0.42, ground)),
          ]),
          SayStep(const RoleSpeaker(owl), t.owlAsks),
          SayStep(const RoleSpeaker(hedgehog), t.hedgehogGreets),
          const WiggleStep(owl),
          SayStep(const RoleSpeaker(owl), t.owlInvites),
          TogetherStep([
            const BounceStep(fox),
            const BounceStep(hedgehog),
            SayStep(const Narrator(), t.ending),
          ]),
          const SpinStep(owl),
          const WaitStep(Duration(seconds: 1)),
        ],
      ),
    ],
  );
}

/// The BCP 47 tag of the voice for the sample show in [languageCode]: a language with a region,
/// so the device's text-to-speech finds a voice for it.
String sampleShowVoiceLanguage(String languageCode) =>
    languageCode == 'de' ? 'de-DE' : 'en-US';

typedef _Text = ({
  String fox,
  String hedgehog,
  String owl,
  String opening,
  String foxInvites,
  String hedgehogAgrees,
  String forest,
  String hedgehogScared,
  String foxComforts,
  String hedgehogBrave,
  String owlAsks,
  String hedgehogGreets,
  String owlInvites,
  String ending,
});

const _Text _english = (
  fox: 'Fox',
  hedgehog: 'Hedgehog',
  owl: 'Owl',
  opening: 'Once upon a time, a little hedgehog lived on a sunny meadow.',
  foxInvites:
      'Hello, Hedgehog! Will you come with me to visit the wise old owl?',
  hedgehogAgrees: 'Oh yes, I would love to!',
  forest: 'So the two friends walked deep into the dark forest.',
  hedgehogScared: 'It is so dark in here. I am a little scared.',
  foxComforts: 'Do not worry. I am right here with you.',
  hedgehogBrave: 'Then I feel big and brave!',
  owlAsks: 'Who comes to visit me so late at night?',
  hedgehogGreets: 'It is us, wise owl! We came to say hello.',
  owlInvites: 'How kind of you. Come, let us watch the moon together.',
  ending:
      'And so the three friends watched the moon until they fell asleep. The end.',
);

const _Text _german = (
  fox: 'Fuchs',
  hedgehog: 'Igel',
  owl: 'Eule',
  opening:
      'Es war einmal ein kleiner Igel, der auf einer sonnigen Wiese wohnte.',
  foxInvites: 'Hallo, Igel! Kommst du mit mir zur weisen alten Eule?',
  hedgehogAgrees: 'Oh ja, sehr gerne!',
  forest: 'Also liefen die beiden Freunde tief in den dunklen Wald.',
  hedgehogScared: 'Hier ist es so dunkel. Ich habe ein bisschen Angst.',
  foxComforts: 'Keine Sorge. Ich bin ja bei dir.',
  hedgehogBrave: 'Dann fühle ich mich groß und mutig!',
  owlAsks: 'Wer besucht mich denn so spät in der Nacht?',
  hedgehogGreets: 'Wir sind es, weise Eule! Wir wollten Hallo sagen.',
  owlInvites: 'Wie lieb von euch. Kommt, wir schauen zusammen den Mond an.',
  ending:
      'Und so schauten die drei Freunde den Mond an, bis sie einschliefen. Ende.',
);
