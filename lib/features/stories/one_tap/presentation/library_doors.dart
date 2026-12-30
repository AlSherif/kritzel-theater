// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiTextLanguageOf;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show DrawingId, FigureId, MakeStory, StoryInOneTap;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart' show StoryId;
import '../../stage_sets/stage_sets.dart'
    show StageSetId, StageSetLimits, StoryOnStageSetInOneTap;
import '../../maker/maker.dart'
    show
        LibraryTripCollector,
        makeNewStoryFrom,
        openStoryDraft,
        openStoryMaker,
        translateStoryFrom;
import '../domain/one_tap_story_use_case.dart'
    show FromPictures, FromStageSet, OneTapStart;
import 'create_story_screen.dart';
import 'one_tap_screen.dart';

/// The story doors of the library's tabs (plan review-fixes-one-tap-story, review E6: the
/// trip's rules live in `stories`, not in the composition root, which only hands them to the
/// tabs; in the part `one_tap` since plan write-story-one-tap-part, because the home form hands
/// the tabs the "Create a story" chooser, while the trip's collector and bar stay `maker`'s). Opened from the home ([LibraryStoryDoors.home]) every door goes to the writer
/// (plan prompt-screen, Decision 1). On a trip from the story maker ([LibraryStoryDoors.trip])
/// "Add to my story" takes the place of "Make a story" in the Figures and Stage sets tabs and
/// collects into the trip (the library stays open, a snack bar says so), and the doors that
/// would start or reopen another story are left out: the Stories tab's "Create a story", its
/// drafts' review, "Make a new story from this" and "Translate", and the Images tab's "Make a
/// story" and every "Story in one tap" (a draft plays instead of opening its review).
final class LibraryStoryDoors {
  /// The library opened from the home.
  const LibraryStoryDoors.home() : _trip = null;

  /// The library opened from the story maker, collecting into [trip].
  const LibraryStoryDoors.trip(LibraryTripCollector trip) : _trip = trip;

  final LibraryTripCollector? _trip;

  /// Whether this is the trip form (the library shows [LibraryTripBar] on top).
  bool get onTrip => _trip != null;

  // The Stories tab.

  /// "Create a story": the same chooser as the home (plan one-tap-story).
  void Function(BuildContext context)? get createStory =>
      onTrip ? null : openCreateStory;

  Future<void> Function(BuildContext context, StoryId story)? get openDraft =>
      onTrip ? null : openStoryDraft;

  Future<void> Function(BuildContext context, StoryId story)? get makeNewFrom =>
      onTrip ? null : makeNewStoryFrom;

  Future<void> Function(BuildContext context, StoryId story)? get translate =>
      onTrip ? null : translateStoryFrom;

  // The Figures and Stage sets tabs.

  /// "Make a story" with picked figures, or on the trip "Add to my story".
  MakeStory get withFigures => onTrip ? _addFigures : _makeStoryWith;

  /// "Make a story" on a stage set, or on the trip "Add to my story".
  void Function(BuildContext context, StageSetId stageSet) get onStageSet =>
      onTrip ? _addStageSet : _makeStoryOn;

  /// Whether the Figures and Stage sets tabs say "Add to my story".
  bool get addToStory => onTrip;

  // The Images tab.

  /// "Make a story" from a picture; none on the trip.
  MakeStory? get withPictures => onTrip ? null : _makeStoryWith;

  // "Story in one tap" (plan one-tap-from-anywhere).

  /// From saved pictures: a picture's page, the Pictures tab's pick bar, the end of a scan.
  /// None on the trip.
  StoryInOneTap? get oneTapFromPictures =>
      onTrip ? null : openOneTapFromPictures;

  /// On a stage set: its page. None on the trip.
  StoryOnStageSetInOneTap? get oneTapOnStageSet =>
      onTrip ? null : openOneTapOnStageSet;

  static void _makeStoryWith(BuildContext context,
          {List<DrawingId> pictures = const [],
          List<FigureId> figures = const []}) =>
      openStoryMaker(context, pictures: pictures, figures: figures);

  static void _makeStoryOn(BuildContext context, StageSetId stageSet) =>
      openStoryMaker(context, stageSets: [stageSet]);

  void _addFigures(BuildContext context,
      {List<DrawingId> pictures = const [],
      List<FigureId> figures = const []}) {
    _trip!.addFigures(figures);
    _added(context);
  }

  void _addStageSet(BuildContext context, StageSetId stageSet) {
    _trip!.addStageSet(stageSet);
    _added(context);
  }

  static void _added(BuildContext context) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(
        key: const ValueKey('tripAdded'),
        content: Text(AppLocalizations.of(context).tripAdded)));
  }
}

/// Opens the one-tap screen on [from] (saved pictures or a stage set). With [returnsToChain]
/// (opened from "Made together" of what the run starts from) the run's end closes the screen
/// and shows that page again, instead of opening a second one.
Future<void> openOneTap(BuildContext context, OneTapStart from,
        {bool returnsToChain = false}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => OneTapScreen(
            language: aiTextLanguageOf(context),
            from: from,
            returnsToChain: returnsToChain)));

/// "Story in one tap" from the saved [pictures] (1 to [StageSetLimits.maxScreens]; more are
/// not offered by the doors).
void openOneTapFromPictures(BuildContext context, List<DrawingId> pictures) {
  if (pictures.isEmpty || pictures.length > StageSetLimits.maxScreens) return;
  openOneTap(context, FromPictures(pictures));
}

/// "Story in one tap" on [stageSet].
void openOneTapOnStageSet(BuildContext context, StageSetId stageSet) =>
    openOneTap(context, FromStageSet(stageSet));
