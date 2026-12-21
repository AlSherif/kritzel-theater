// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart'
    show DrawingId, FigureId, MakeStory;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart' show StoryId;
import '../../stage_sets/stage_sets.dart' show StageSetId;
import 'create_story_screen.dart';
import 'library_trip.dart';
import 'story_doors.dart';
import 'translate_story_screen.dart';

/// What the family adds to the story on a trip from the story maker into the library ("Add to
/// my story"; plan story-types-b-c, Decision 10): stage sets and figures, each once, in the
/// order added.
class LibraryTripCollector {
  final _stageSets = <StageSetId>[];
  final _figures = <FigureId>[];

  void addStageSet(StageSetId id) {
    if (!_stageSets.contains(id)) _stageSets.add(id);
  }

  void addFigures(Iterable<FigureId> ids) {
    for (final id in ids) {
      if (!_figures.contains(id)) _figures.add(id);
    }
  }

  LibraryTrip get collected =>
      LibraryTrip(stageSets: _stageSets, figures: _figures);
}

/// The story doors of the library's tabs (plan review-fixes-one-tap-story, review E6: the
/// trip's rules live in `writing`, which owns the trip; the composition root only hands them to
/// the tabs). Opened from the home ([LibraryStoryDoors.home]) every door goes to the writer
/// (plan prompt-screen, Decision 1). On a trip from the story maker ([LibraryStoryDoors.trip])
/// "Add to my story" takes the place of "Make a story" in the Figures and Stage sets tabs and
/// collects into the trip (the library stays open, a snack bar says so), and the doors that
/// would start or reopen another story are left out: the Stories tab's "Create a story", its
/// drafts' review, "Make a new story from this" and "Translate", and the Images tab's "Make a
/// story" (a draft plays instead of opening its review).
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

/// The bar on top of the library on a trip: "Back to my story" ends the trip (the system back
/// does too).
class LibraryTripBar extends StatelessWidget {
  const LibraryTripBar({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: const ValueKey('tripBar'),
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(children: [
          Expanded(
            child: Text(l10n.tripLine,
                style: TextStyle(color: colors.onSecondaryContainer)),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            key: const ValueKey('tripBack'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back),
            label: Text(l10n.tripBack),
          ),
        ]),
      ),
    );
  }
}
