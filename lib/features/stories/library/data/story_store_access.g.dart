// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'story_store_access.dart';

// ignore_for_file: type=lint
mixin _$StoryStoreAccessMixin on DatabaseAccessor<StoriesDatabase> {
  $StoriesTable get stories => attachedDatabase.stories;
  $StoryUsesTable get storyUses => attachedDatabase.storyUses;
  StoryStoreAccessManager get managers => StoryStoreAccessManager(this);
}

class StoryStoreAccessManager {
  final _$StoryStoreAccessMixin _db;
  StoryStoreAccessManager(this._db);
  $$StoriesTableTableManager get stories =>
      $$StoriesTableTableManager(_db.attachedDatabase, _db.stories);
  $$StoryUsesTableTableManager get storyUses =>
      $$StoryUsesTableTableManager(_db.attachedDatabase, _db.storyUses);
}
