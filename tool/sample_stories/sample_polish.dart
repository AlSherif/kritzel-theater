// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';

// The polish of the written sample stories (plan sample-stories, Decision 1): what a parent
// would change in the story editor (line wording, start places, sizes, figure swaps), as the
// editor's pure edit operations (`script_edits.dart`), applied to the writer's script in this
// order. Recorded as code, so the pack is reproducible and every change reviewable.

/// One edit: what it does (for a refusal's message) and the operation.
typedef SampleEdit = ({String what, EditResult Function(StoryScript) apply});

/// The edits per story id.
final Map<String, List<SampleEdit>> samplePolish = {};

/// A title the family gives instead of the writer's, per story id.
const Map<String, String> sampleTitles = {};
