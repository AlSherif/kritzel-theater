// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'figure_assessment_access.dart';

// ignore_for_file: type=lint
mixin _$FigureAssessmentAccessMixin on DatabaseAccessor<DrawingsDatabase> {
  $DrawingsTable get drawings => attachedDatabase.drawings;
  $FiguresTable get figures => attachedDatabase.figures;
  $FigureAssessmentsTable get figureAssessments =>
      attachedDatabase.figureAssessments;
  FigureAssessmentAccessManager get managers =>
      FigureAssessmentAccessManager(this);
}

class FigureAssessmentAccessManager {
  final _$FigureAssessmentAccessMixin _db;
  FigureAssessmentAccessManager(this._db);
  $$DrawingsTableTableManager get drawings =>
      $$DrawingsTableTableManager(_db.attachedDatabase, _db.drawings);
  $$FiguresTableTableManager get figures =>
      $$FiguresTableTableManager(_db.attachedDatabase, _db.figures);
  $$FigureAssessmentsTableTableManager get figureAssessments =>
      $$FigureAssessmentsTableTableManager(
          _db.attachedDatabase, _db.figureAssessments);
}
