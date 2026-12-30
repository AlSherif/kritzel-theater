// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show SystemMark;

import '../../library/library_model.dart' show StoryMarks;

/// The way a story is being made (plan one-tap-story, Decision 14): one of the entries of
/// "Create a story". It decides the story's mark of how it was made and is what the device
/// remembers as the last choice. The library switch ("The AI may add more from the library",
/// plan story-types-b-c) is a choice on the first two ways, kept beside the way
/// (`MakerInputs.withLibrary`); "One idea, one tap" always uses the library.
enum StoryMaking {
  /// "One picture, one tap": photos in, a whole story out.
  picture,

  /// "One idea, one tap": an idea in, a whole story from the library out (plan
  /// story-types-b-c).
  idea,

  /// "Build from your library": the maker with picked stage sets and figures.
  picks;

  /// The story mark this way sets.
  SystemMark get mark => switch (this) {
        StoryMaking.picture => StoryMarks.madeFromPicture,
        StoryMaking.idea => StoryMarks.madeFromIdea,
        StoryMaking.picks => StoryMarks.madeFromPicks,
      };

  /// Whether the way offers the library switch (the idea way always takes from the library).
  bool get hasLibrarySwitch => this != StoryMaking.idea;

  /// The way [marks] say a story was made; null when they say none this version knows.
  static StoryMaking? of(Iterable<SystemMark> marks) {
    for (final way in values) {
      if (marks.contains(way.mark)) return way;
    }
    return null;
  }
}
