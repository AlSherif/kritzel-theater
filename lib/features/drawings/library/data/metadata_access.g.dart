// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'metadata_access.dart';

// ignore_for_file: type=lint
mixin _$MetadataAccessMixin on DatabaseAccessor<DrawingsDatabase> {
  $DrawingsTable get drawings => attachedDatabase.drawings;
  $FiguresTable get figures => attachedDatabase.figures;
  $FigureMetadataEntriesTable get figureMetadataEntries =>
      attachedDatabase.figureMetadataEntries;
  $DrawingMetadataEntriesTable get drawingMetadataEntries =>
      attachedDatabase.drawingMetadataEntries;
  MetadataAccessManager get managers => MetadataAccessManager(this);
}

class MetadataAccessManager {
  final _$MetadataAccessMixin _db;
  MetadataAccessManager(this._db);
  $$DrawingsTableTableManager get drawings =>
      $$DrawingsTableTableManager(_db.attachedDatabase, _db.drawings);
  $$FiguresTableTableManager get figures =>
      $$FiguresTableTableManager(_db.attachedDatabase, _db.figures);
  $$FigureMetadataEntriesTableTableManager get figureMetadataEntries =>
      $$FigureMetadataEntriesTableTableManager(
          _db.attachedDatabase, _db.figureMetadataEntries);
  $$DrawingMetadataEntriesTableTableManager get drawingMetadataEntries =>
      $$DrawingMetadataEntriesTableTableManager(
          _db.attachedDatabase, _db.drawingMetadataEntries);
}
