// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart';

import '../../stage_sets/stage_sets_data.dart';

part 'story_store_access.g.dart';

/// The `library` part's access to its own tables in the shared `stories.sqlite` (ADR-0018
/// amendment: each table belongs to one part, which alone queries it): [Stories] and
/// [StoryUses]. The story store queries through it only.
@DriftAccessor(tables: [Stories, StoryUses])
class StoryStoreAccess extends DatabaseAccessor<StoriesDatabase>
    with _$StoryStoreAccessMixin {
  StoryStoreAccess(super.attachedDatabase);
}
