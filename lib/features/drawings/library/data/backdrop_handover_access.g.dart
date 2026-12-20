// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backdrop_handover_access.dart';

// ignore_for_file: type=lint
mixin _$BackdropHandoverAccessMixin on DatabaseAccessor<DrawingsDatabase> {
  $DrawingsTable get drawings => attachedDatabase.drawings;
  $BackdropsTable get backdrops => attachedDatabase.backdrops;
  $BackdropTagsTable get backdropTags => attachedDatabase.backdropTags;
  BackdropHandoverAccessManager get managers =>
      BackdropHandoverAccessManager(this);
}

class BackdropHandoverAccessManager {
  final _$BackdropHandoverAccessMixin _db;
  BackdropHandoverAccessManager(this._db);
  $$DrawingsTableTableManager get drawings =>
      $$DrawingsTableTableManager(_db.attachedDatabase, _db.drawings);
  $$BackdropsTableTableManager get backdrops =>
      $$BackdropsTableTableManager(_db.attachedDatabase, _db.backdrops);
  $$BackdropTagsTableTableManager get backdropTags =>
      $$BackdropTagsTableTableManager(_db.attachedDatabase, _db.backdropTags);
}
