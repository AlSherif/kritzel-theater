// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart'
    show askedLines, commissionOf;
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'writing_fixtures.dart';

void main() {
  const hoppel = FigureSpeaks('Hoppel', ref: FigureRef('rabbit'));
  const mimi = FigureSpeaks('Mimi', ref: FigureRef('cat'));
  const narrator = NarratorSpeaks();

  /// Hoppel says the even lines, the narrator (in a together group) the odd ones.
  StoryScript script(List<String> lines,
          {List<CastMember>? cast, List<Speaker>? speakers}) =>
      StoryScript(
        cast: cast ??
            const [
              CastMember(
                  id: RoleId('hoppel'),
                  name: 'Hoppel',
                  figure: FigureRef('rabbit')),
              CastMember(
                  id: RoleId('mimi'), name: 'Mimi', figure: FigureRef('cat')),
            ],
        scenes: [
          Scene(id: 's1', timeline: [
            for (final (i, l) in lines.indexed)
              if (speakers != null)
                SayStep(speakers[i], l)
              else if (i.isEven)
                SayStep(const RoleSpeaker(RoleId('hoppel')), l)
              else
                TogetherStep([
                  SayStep(const Narrator(), l),
                  const WiggleStep(RoleId('hoppel')),
                ]),
          ]),
        ],
      );

  group('lostOwnLines', () {
    final lines = [const OwnLine(hoppel, 'A'), const OwnLine(narrator, 'B')];

    test('every line found word for word and in order: none lost', () {
      expect(lostOwnLines(script(['A', 'B', 'C']), lines), isEmpty);
      expect(lostOwnLines(script(['x', 'A', 'y', 'B']), lines), isEmpty);
    });

    test('a changed or reordered line is lost', () {
      expect(lostOwnLines(script(['B', 'A']), lines), [lines[1]]);
      expect(lostOwnLines(script(['A!', 'B']), lines), [lines[0]]);
    });
  });

  group('askedLines: who the writer is asked for', () {
    List<AskedLine> asked(List<OwnLine> lines) => askedLines(meadowRequest(
        brief: StoryBrief(
            ownLines: lines,
            stageSets: const [StageSetId('set1')],
            figures: const [FigureRef('cat')])));

    test('a figure by ref goes by its play name, also after a rename', () {
      final line = asked([
        const OwnLine(FigureSpeaks('Hase', ref: FigureRef('rabbit')), 'Hallo'),
      ]).single;
      expect(
          line.speakers, [(name: 'Hoppel', figure: const FigureRef('rabbit'))]);
      expect((line.narrator, line.anyone, line.text), (false, false, 'Hallo'));
    });

    test('a figure by name only is matched by its name, else kept as written',
        () {
      final lines = asked([
        const OwnLine(FigureSpeaks('mimi'), 'Miau'),
        const OwnLine(FigureSpeaks('Oma: die Beste'), 'Na so was'),
        // A ref the request no longer holds falls back to the name.
        const OwnLine(FigureSpeaks('Eule', ref: FigureRef('gone')), 'Schuhu'),
      ]);
      expect(
          lines[0].speakers, [(name: 'Mimi', figure: const FigureRef('cat'))]);
      expect(lines[1].speakers, [(name: 'Oma die Beste', figure: null)]);
      expect(
          lines[2].speakers, [(name: 'Eule', figure: const FigureRef('owl'))]);
    });

    test('the narrator, one of several, anyone and an unknown kind', () {
      final lines = asked([
        const OwnLine(narrator, 'Es war einmal.'),
        OwnLine(OneOfSpeaks(const [hoppel, mimi, hoppel]), 'Ich!'),
        const OwnLine(AnyoneSpeaks(), 'Hurra!'),
        const OwnLine(OtherSpeaker('together'), 'Alle!'),
      ]);
      expect(lines[0].narrator, isTrue);
      expect(lines[1].names, ['Hoppel', 'Mimi']);
      expect(lines[2].anyone, isTrue);
      expect(lines[2].speakers, isEmpty);
      expect(lines[3].anyone, isTrue);
    });

    test('the commission and the request name each line\'s speaker', () {
      final request = meadowRequest(
          brief: StoryBrief(ownLines: [
        const OwnLine(hoppel, 'Wo ist mein Ball?'),
        OwnLine(OneOfSpeaks(const [hoppel, mimi]), 'Ich!'),
        const OwnLine(AnyoneSpeaks(), 'Hurra!'),
        const OwnLine(narrator, 'Ende.'),
      ], stageSets: const [
        StageSetId('set1')
      ], figures: const [
        FigureRef('cat')
      ]));
      final commission = commissionOf(request, audience: 'child');
      expect([
        for (final line in commission.ownLines)
          (line.speakers.join('+'), line.anyone, line.text)
      ], [
        ('Hoppel', false, 'Wo ist mein Ball?'),
        ('Hoppel+Mimi', false, 'Ich!'),
        ('', true, 'Hurra!'),
        ('', false, 'Ende.'),
      ]);
      final text = request.describe();
      expect(text, contains('- Hoppel: Wo ist mein Ball?'));
      expect(
          text, contains('- one of Hoppel, Mimi (you choose who fits): Ich!'));
      expect(
          text,
          contains('- any figure (you choose who fits; the narrator only when '
              'no figure is on stage): Hurra!'));
      expect(text, contains('- narrator: Ende.'));
      // The word check reads the names and the words.
      expect(request.familyTexts, containsAll(['Hoppel', 'Mimi', 'Ich!']));
      expect(
          request.sentTexts
              .where((t) => t.kind == SentTextKind.ownLine)
              .map((t) => (t.ref, t.text)),
          [
            ('0', 'Hoppel: Wo ist mein Ball?'),
            ('1', 'Hoppel: Mimi: Ich!'),
            ('2', 'Hurra!'),
            ('3', 'Ende.'),
          ]);
    });
  });

  group('misgivenOwnLines: said by whom it was given to (ADR-0044)', () {
    AskedLine line(String text,
            {List<AskedSpeaker> speakers = const [], bool anyone = false}) =>
        AskedLine(OwnLine(const AnyoneSpeaks(), text),
            speakers: speakers, anyone: anyone);
    const rabbit = (name: 'Hoppel', figure: FigureRef('rabbit'));
    const cat = (name: 'Mimi', figure: FigureRef('cat'));
    List<String> misgiven(StoryScript script, List<AskedLine> lines) =>
        [for (final l in misgivenOwnLines(script, lines)) l.text];

    test('the right speaker, by the figure and not by the role\'s name', () {
      final renamed = script([
        'A'
      ], cast: const [
        CastMember(
            id: RoleId('hoppel'), name: 'Rabbit', figure: FigureRef('rabbit')),
      ]);
      expect(
          misgiven(renamed, [
            line('A', speakers: [rabbit])
          ]),
          isEmpty);
      expect(
          misgiven(renamed, [
            line('A', speakers: [cat])
          ]),
          ['A']);
    });

    test('one of: met by any of them, not met by another figure', () {
      final s = script(['A', 'B', 'C']);
      expect(
          misgiven(s, [
            line('A', speakers: [cat, rabbit])
          ]),
          isEmpty);
      expect(
          misgiven(s, [
            line('C', speakers: [cat])
          ]),
          ['C']);
    });

    test('the narrator\'s line by a role, a figure\'s line by the narrator',
        () {
      final s = script(['A', 'B']);
      expect(misgiven(s, [line('A')]), ['A']);
      expect(
          misgiven(s, [
            line('B', speakers: [rabbit])
          ]),
          ['B']);
      expect(misgiven(s, [line('B')]), isEmpty);
    });

    test('anyone: any role; the narrator only when the story has no cast', () {
      final s = script(['A', 'B']);
      expect(misgiven(s, [line('A', anyone: true)]), isEmpty);
      expect(misgiven(s, [line('B', anyone: true)]), ['B']);
      final told = script(['B'], cast: const [], speakers: const [Narrator()]);
      expect(misgiven(told, [line('B', anyone: true)]), isEmpty);
    });

    test('a speaker without a figure: by the role\'s name, else any role', () {
      final s = script(['A']);
      expect(
          misgiven(s, [
            line('A', speakers: const [(name: 'hoppel', figure: null)])
          ]),
          isEmpty);
      // "Mimi" is another role's name: Hoppel is the wrong one.
      expect(
          misgiven(s, [
            line('A', speakers: const [(name: 'Mimi', figure: null)])
          ]),
          ['A']);
      // Nobody is called "Oma": any role may say it, the narrator may not.
      const oma = [(name: 'Oma', figure: null)];
      expect(misgiven(s, [line('A', speakers: oma)]), isEmpty);
      expect(misgiven(script(['x', 'B']), [line('B', speakers: oma)]), ['B']);
    });

    test('a lost line is lost, not misgiven; the order counts as for lost', () {
      final s = script(['A', 'B', 'A']);
      expect(
          misgiven(s, [
            line('Gone', speakers: [cat])
          ]),
          isEmpty);
      // The second "A" is the one after "B": Hoppel's again.
      expect(
          misgiven(s, [
            line('B'),
            line('A', speakers: [rabbit])
          ]),
          isEmpty);
    });
  });
}
