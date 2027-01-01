// SPDX-License-Identifier: AGPL-3.0-or-later

import 'deal.dart';
import 'fact_card.dart';

/// How long a play is asked to be (ADR-0038; round 1 of the story-quality evaluation): an open
/// id naming the deck's length step (`length<Id>`: `lengthShort`, `lengthFull`,
/// `lengthLittle`). A length is asked for, never enforced (ADR-0039).
extension type const PlayLength(String id) {
  /// 60 to 90 seconds: the default.
  static const short = PlayLength('short');

  /// Two to three minutes: only when the commission names it.
  static const full = PlayLength('full');

  /// 45 to 60 seconds: every play for the little ones, whatever was asked (ADR-0039).
  static const little = PlayLength('little');

  /// The most spoken words the length's band asks for; an id this version doesn't know is held
  /// to the full length's.
  int get maxWords => switch (this) {
        short => 150,
        little => 110,
        _ => 400,
      };

  /// The fewest spoken words the length's band asks for; an id this version doesn't know is
  /// held to the short length's.
  int get minWords => switch (this) {
        full => 250,
        little => 60,
        _ => 110,
      };
}

/// What a figure is in its picture, as the cast sheet says it: a hint for the playwright's
/// craft, never a limit on who speaks (ADR-0015 as amended 2026-12-29, the reversal).
enum CastPart {
  /// Somebody: a person, an animal, a creature.
  character,

  /// Something that can be moved: a ball, a car.
  thing,

  /// Something that stays in its place: a house, a tree.
  scenery,
}

/// A figure as the playwright reads it: no id, position or stage vocabulary (the stager gets
/// those). [name] is how it is called in the play.
final class CommissionFigure {
  CommissionFigure({
    required this.name,
    this.kind,
    this.summary,
    this.size,
    this.part = CastPart.character,
    this.makesSounds = false,
    this.optional = false,
    this.mustPlay = false,
    List<String> tags = const [],
  }) : tags = List.unmodifiable(tags);

  final String name;

  /// What it is, in a few words ("rabbit").
  final String? kind;
  final String? summary;

  /// How big it is in its own world (`tiny` … `huge`).
  final String? size;

  /// What it is in its picture. Every figure may be given lines and may make a noise, a thing
  /// and the scenery too (owner, 2026-12-29: "by default all is possible so that the writer
  /// can build the best possible story"); the part only tells the playwright what it writes
  /// for.
  final CastPart part;

  /// Whether the family or the scan marked it as making a noise of its own (a honking car, a
  /// crackling fire): a hint for the stage business. Says nothing about lines, and a figure
  /// without the mark may make a noise all the same.
  final bool makesSounds;

  /// Whether it comes from the family's library as a candidate (use it only when it fits).
  final bool optional;

  /// "Everyone plays" (ADR-0035): the family asked that this figure is in the story at least
  /// once (it need not speak).
  final bool mustPlay;
  final List<String> tags;
}

/// One of the family's own lines (ADR-0044): its words and who says it, by the names the play
/// uses: the one of [speakers], one of several (the playwright chooses), any figure
/// ([anyone]), or, with neither, the narrator.
final class CommissionLine {
  CommissionLine(this.text,
      {List<String> speakers = const [], this.anyone = false})
      : speakers = List.unmodifiable(speakers);

  final String text;
  final List<String> speakers;
  final bool anyone;

  bool get narrator => speakers.isEmpty && !anyone;

  /// Who says it, as a request names it ([narrator]: the narrator's name there).
  String saidBy(String narrator) => saidByOf(speakers, anyone, narrator);
}

/// Who says an own line, as a request names it: the one of [speakers], "one of" several,
/// any figure ([anyone]), else the [narrator].
String saidByOf(List<String> speakers, bool anyone, String narrator) =>
    switch (speakers) {
      _ when anyone => 'any figure (you choose who fits; the narrator only '
          'when no figure is on stage)',
      [] => narrator,
      [final one] => one,
      _ => 'one of ${speakers.join(', ')} (you choose who fits)',
    };

/// A text of the family's the commission carries, with the place it comes from (the kinds and
/// refs are the consumer's; the word check names the place of a word it finds).
typedef CommissionText = ({String kind, String? ref, String text});

/// What the playwright is asked (ADR-0038, decision 2): the [figures] by name, kind and tags,
/// the [places] in plain words, the family's [wish] and [ownLines], the dealt [cards] (with the story's [facts]), the
/// [audience]'s id, the [language] and the [length] (null: the default, short). No stage set,
/// library id, place id or coordinate. [texts] labels every text of the family's in it.
final class PlayCommission {
  PlayCommission({
    List<CommissionFigure> figures = const [],
    List<String> places = const [],
    this.wish,
    List<CommissionLine> ownLines = const [],
    DealtCards? cards,
    this.audience = 'child',
    required this.language,
    this.length,
    this.onePlaceNoWish = false,
    List<CommissionText> texts = const [],
  })  : figures = List.unmodifiable(figures),
        places = List.unmodifiable(places),
        ownLines = List.unmodifiable(ownLines),
        cards = cards ?? DealtCards(),
        texts = List.unmodifiable(texts);

  final List<CommissionFigure> figures;

  /// Each place as a sentence ("The meadow", by the pond; its lights: lamp). Empty: an empty
  /// paper stage.
  final List<String> places;

  /// The family's prompt; null or blank when they gave none.
  final String? wish;
  final List<CommissionLine> ownLines;
  final DealtCards cards;

  /// The checked true facts the story was dealt ([DealtCards.facts]): the only facts the
  /// playwright is given, and their ids are what a story records of them.
  List<FactCard> get facts => cards.facts;

  /// The audience's id as the parent chose it (`little`, `child`, `teen`, `adult`, or one a
  /// later version knows): it picks the audience card and, for `little`, the length.
  final String audience;

  /// `de` or `en`.
  final String language;
  final PlayLength? length;

  /// One place and no wish: the play may pass time on it in two or three scenes (owner,
  /// 2026-12-22).
  final bool onePlaceNoWish;
  final List<CommissionText> texts;

  /// The length the play is asked at: the little ones' for `little`, else [length], else short.
  PlayLength get askedLength =>
      audience == 'little' ? PlayLength.little : (length ?? PlayLength.short);

  /// This commission at [length].
  PlayCommission withLength(PlayLength? length) => PlayCommission(
        figures: figures,
        places: places,
        wish: wish,
        ownLines: ownLines,
        cards: cards,
        audience: audience,
        language: language,
        length: length,
        onePlaceNoWish: onePlaceNoWish,
        texts: texts,
      );
}
