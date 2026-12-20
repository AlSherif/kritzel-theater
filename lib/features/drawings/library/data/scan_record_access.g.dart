// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'scan_record_access.dart';

// ignore_for_file: type=lint
mixin _$ScanRecordAccessMixin on DatabaseAccessor<DrawingsDatabase> {
  $DrawingsTable get drawings => attachedDatabase.drawings;
  $DrawingAnalysesTable get drawingAnalyses => attachedDatabase.drawingAnalyses;
  ScanRecordAccessManager get managers => ScanRecordAccessManager(this);
}

class ScanRecordAccessManager {
  final _$ScanRecordAccessMixin _db;
  ScanRecordAccessManager(this._db);
  $$DrawingsTableTableManager get drawings =>
      $$DrawingsTableTableManager(_db.attachedDatabase, _db.drawings);
  $$DrawingAnalysesTableTableManager get drawingAnalyses =>
      $$DrawingAnalysesTableTableManager(
          _db.attachedDatabase, _db.drawingAnalyses);
}
