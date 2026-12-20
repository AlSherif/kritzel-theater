// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_access.dart';

// ignore_for_file: type=lint
mixin _$LibraryAccessMixin on DatabaseAccessor<DrawingsDatabase> {
  $DrawingsTable get drawings => attachedDatabase.drawings;
  $FiguresTable get figures => attachedDatabase.figures;
  $FigureTagsTable get figureTags => attachedDatabase.figureTags;
  LibraryAccessManager get managers => LibraryAccessManager(this);
}

class LibraryAccessManager {
  final _$LibraryAccessMixin _db;
  LibraryAccessManager(this._db);
  $$DrawingsTableTableManager get drawings =>
      $$DrawingsTableTableManager(_db.attachedDatabase, _db.drawings);
  $$FiguresTableTableManager get figures =>
      $$FiguresTableTableManager(_db.attachedDatabase, _db.figures);
  $$FigureTagsTableTableManager get figureTags =>
      $$FigureTagsTableTableManager(_db.attachedDatabase, _db.figureTags);
}
