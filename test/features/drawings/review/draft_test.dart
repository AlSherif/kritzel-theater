// SPDX-License-Identifier: AGPL-3.0-or-later

// What the review saves per figure (`draftOf`, review A2): the values before the AI's in the
// fields that still show the AI's, and which fields are the family's.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure_orientation.dart';
import 'package:kritzel_theater/features/drawings/library/domain/ids.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';

final _cut = FigureCut(
    box: PixelBox(x: 1, y: 2, width: 3, height: 4),
    spritePng: Uint8List.fromList([1]),
    maskPng: Uint8List.fromList([2]));

ReviewFigure _figure(
        {FigureId? savedId,
        String name = '',
        FigureOrientation orientation = FigureOrientation.sideRight,
        bool orientationGuessed = false,
        ReviewAi? ai}) =>
    ReviewFigure(
        key: 1,
        savedId: savedId,
        mask: Mask.empty(4, 4),
        defaultRole: DefaultRole.actor,
        name: name,
        orientation: orientation,
        orientationGuessed: orientationGuessed,
        ai: ai);

void main() {
  test(
      'a new figure: the cut, the typed name and the picked orientation are the family\'s',
      () {
    final draft = draftOf(
        _figure(name: ' Bello ', orientation: FigureOrientation.front), _cut);
    expect(draft.id, isNull);
    expect(draft.box, _cut.box);
    expect(draft.spritePng, _cut.spritePng);
    expect(draft.maskPng, _cut.maskPng);
    expect(draft.name, 'Bello');
    expect(draft.orientation, FigureOrientation.front);
    expect(draft.familyEdited, {FigureField.name, FigureField.orientation});
  });

  test('a guessed orientation and no name are nobody\'s', () {
    final draft = draftOf(_figure(orientationGuessed: true), _cut);
    expect(draft.name, isNull);
    expect(draft.familyEdited, isEmpty);
  });

  test(
      'fields that still show the AI\'s value are saved with the value before it',
      () {
    final ai = ReviewAi(finding: 0, fields: {
      FigureField.name,
      FigureField.orientation
    }, before: (
      name: '',
      defaultRole: DefaultRole.movable,
      makesSounds: false,
      orientation: FigureOrientation.none,
    ), byFamily: {
      FigureField.defaultRole
    });
    final draft = draftOf(
        _figure(
            name: 'Drache', orientation: FigureOrientation.sideLeft, ai: ai),
        _cut);
    expect(draft.name, isNull);
    expect(draft.orientation, FigureOrientation.none);
    expect(draft.defaultRole, DefaultRole.actor,
        reason: 'not the AI\'s any more');
    expect(draft.familyEdited, {FigureField.defaultRole});
  });

  test('a saved figure keeps its id and marks nothing new', () {
    final draft =
        draftOf(_figure(savedId: const FigureId('f1'), name: 'Bello'), _cut);
    expect(draft.id, const FigureId('f1'));
    expect(draft.familyEdited, isEmpty);
  });

  test('the "found by the AI" mark goes with the draft and comes back', () {
    final found = ReviewFigure(
        key: 1,
        mask: Mask.empty(4, 4),
        defaultRole: DefaultRole.actor,
        foundByAi: true);
    expect(draftOf(found, _cut).foundByAi, isTrue);
    expect(draftOf(found.copyWith(name: 'Lea'), _cut).foundByAi, isTrue,
        reason: 'the family\'s edits keep it');
    expect(draftOf(_figure(), _cut).foundByAi, isFalse);

    final saved = Figure(
        id: const FigureId('f'),
        drawing: const DrawingId('d'),
        defaultRole: DefaultRole.actor,
        box: _cut.box,
        createdAt: DateTime.utc(2026, 12, 17),
        foundByAi: true);
    final reopened = reviewFigureFromSaved(2, saved, Mask.empty(3, 4),
        drawingWidth: 10, drawingHeight: 10, width: 10, height: 10);
    expect(reopened.foundByAi, isTrue);
    expect(saved.withChanges(name: 'Lea', byFamily: true).foundByAi, isTrue);
  });
}
