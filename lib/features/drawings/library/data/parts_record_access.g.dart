// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'parts_record_access.dart';

// ignore_for_file: type=lint
mixin _$PartsRecordAccessMixin on DatabaseAccessor<DrawingsDatabase> {
  $DrawingsTable get drawings => attachedDatabase.drawings;
  $FiguresTable get figures => attachedDatabase.figures;
  $FigurePartAnalysesTable get figurePartAnalyses =>
      attachedDatabase.figurePartAnalyses;
  PartsRecordAccessManager get managers => PartsRecordAccessManager(this);
}

class PartsRecordAccessManager {
  final _$PartsRecordAccessMixin _db;
  PartsRecordAccessManager(this._db);
  $$DrawingsTableTableManager get drawings =>
      $$DrawingsTableTableManager(_db.attachedDatabase, _db.drawings);
  $$FiguresTableTableManager get figures =>
      $$FiguresTableTableManager(_db.attachedDatabase, _db.figures);
  $$FigurePartAnalysesTableTableManager get figurePartAnalyses =>
      $$FigurePartAnalysesTableTableManager(
          _db.attachedDatabase, _db.figurePartAnalyses);
}
