// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show SystemMark;

import '../../library/library.dart' show StoryMarks;

/// The way a story is being made (plan one-tap-story, Decision 14): one of the entries of
/// "Create a story". It decides the story's mark of how it was made and is what the device
/// remembers as the last choice. Plan 4 adds the idea and the library switch.
enum StoryMaking {
  /// "One picture, one tap": photos in, a whole story out.
  picture,

  /// "Build from your library": the maker with picked stage sets and figures.
  picks;

  /// The story mark this way sets.
  SystemMark get mark => switch (this) {
        StoryMaking.picture => StoryMarks.madeFromPicture,
        StoryMaking.picks => StoryMarks.madeFromPicks,
      };

  /// The way [marks] say a story was made; null when they say none this version knows.
  static StoryMaking? of(Iterable<SystemMark> marks) {
    for (final way in values) {
      if (marks.contains(way.mark)) return way;
    }
    return null;
  }
}
