// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart' show FigureId;
import 'package:kritzel_theater/features/stories/stories.dart';

/// The library trip's rules in `writing` (plan review-fixes-one-tap-story, review E6); the
/// library screen's trip form is tested in `test/app/library_home_screen_test.dart`.
void main() {
  test('the trip collects each stage set and figure once, in the order added',
      () {
    final trip = LibraryTripCollector()
      ..addFigures(const [FigureId('fox'), FigureId('owl')])
      ..addStageSet(const StageSetId('garden'))
      ..addFigures(const [FigureId('owl'), FigureId('bee')])
      ..addStageSet(const StageSetId('forest'))
      ..addStageSet(const StageSetId('garden'));
    final collected = trip.collected;
    expect(collected.figures,
        const [FigureId('fox'), FigureId('owl'), FigureId('bee')]);
    expect(collected.stageSets,
        const [StageSetId('garden'), StageSetId('forest')]);
  });

  test('from the home every door goes to the writer', () {
    const doors = LibraryStoryDoors.home();
    expect(doors.onTrip, isFalse);
    expect(doors.addToStory, isFalse);
    expect([
      doors.createStory,
      doors.openDraft,
      doors.makeNewFrom,
      doors.translate,
      doors.withPictures,
      // "Story in one tap" from pictures and on a stage set (plan one-tap-from-anywhere).
      doors.oneTapFromPictures,
      doors.oneTapOnStageSet,
    ], everyElement(isNotNull));
  });

  test(
      'on the trip the Figures and Stage sets tabs add to the story; no door '
      'starts or reopens another story', () {
    final doors = LibraryStoryDoors.trip(LibraryTripCollector());
    expect(doors.onTrip, isTrue);
    expect(doors.addToStory, isTrue);
    expect([
      doors.createStory,
      doors.openDraft,
      doors.makeNewFrom,
      doors.translate,
      doors.withPictures,
      doors.oneTapFromPictures,
      doors.oneTapOnStageSet,
    ], everyElement(isNull));
  });
}
