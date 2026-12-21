// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show SystemMark;

/// The system marks only stories store (plan one-tap-story, Decision 14; ADR-0026): how a story
/// was made. They are open marks (`SystemMark`): a new one is a constant here, never a format
/// change, and a version that doesn't know one keeps it. `draft` and `sample` are the marks
/// every kind of resource shares (`resources`).
abstract final class StoryMarks {
  /// Made by "One picture, one tap" (the one-tap story).
  static const madeFromPicture = SystemMark('made-from-picture');

  /// Made by "Build from your library" (the maker with picked stage sets and figures).
  static const madeFromPicks = SystemMark('made-from-picks');

  /// Made by "One idea, one tap" (plan 4).
  static const madeFromIdea = SystemMark('made-from-idea');

  /// The AI was allowed to add more from the library (plan 4).
  static const withLibraryThings = SystemMark('with-library-things');

  /// The marks that say which way made a story: each story has at most one, set by the way that
  /// made it.
  static const ways = [madeFromPicture, madeFromPicks, madeFromIdea];

  /// What a story derived from one with [marks] ("Write again", "Make a new story from this")
  /// keeps of them: every mark except `draft` (it follows the new story's state), `sample` (a
  /// derived story is the family's), the way's and `with-library-things` (both set by the way
  /// and the switch that make the new one). Marks this version doesn't know stay (ADR-0026).
  static List<SystemMark> keptBy(Iterable<SystemMark> marks) => [
        for (final m in marks)
          if (m != SystemMark.draft &&
              m != SystemMark.sample &&
              m != withLibraryThings &&
              !ways.contains(m))
            m,
      ];
}
