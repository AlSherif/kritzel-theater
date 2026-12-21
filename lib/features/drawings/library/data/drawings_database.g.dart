// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'drawings_database.dart';

// ignore_for_file: type=lint
class $DrawingsTable extends Drawings
    with TableInfo<$DrawingsTable, DrawingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DrawingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _widthPxMeta =
      const VerificationMeta('widthPx');
  @override
  late final GeneratedColumn<int> widthPx = GeneratedColumn<int>(
      'width_px', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _heightPxMeta =
      const VerificationMeta('heightPx');
  @override
  late final GeneratedColumn<int> heightPx = GeneratedColumn<int>(
      'height_px', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
      'origin', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sourceIdMeta =
      const VerificationMeta('sourceId');
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
      'source_id', aliasedName, true,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES drawings (id) ON DELETE CASCADE'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, widthPx, heightPx, origin, sourceId, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'drawings';
  @override
  VerificationContext validateIntegrity(Insertable<DrawingRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('width_px')) {
      context.handle(_widthPxMeta,
          widthPx.isAcceptableOrUnknown(data['width_px']!, _widthPxMeta));
    } else if (isInserting) {
      context.missing(_widthPxMeta);
    }
    if (data.containsKey('height_px')) {
      context.handle(_heightPxMeta,
          heightPx.isAcceptableOrUnknown(data['height_px']!, _heightPxMeta));
    } else if (isInserting) {
      context.missing(_heightPxMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(_originMeta,
          origin.isAcceptableOrUnknown(data['origin']!, _originMeta));
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(_sourceIdMeta,
          sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DrawingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DrawingRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      widthPx: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}width_px'])!,
      heightPx: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}height_px'])!,
      origin: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}origin'])!,
      sourceId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source_id']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $DrawingsTable createAlias(String alias) {
    return $DrawingsTable(attachedDatabase, alias);
  }
}

class DrawingRow extends DataClass implements Insertable<DrawingRow> {
  final String id;
  final int widthPx;
  final int heightPx;
  final String origin;
  final String? sourceId;
  final DateTime createdAt;
  const DrawingRow(
      {required this.id,
      required this.widthPx,
      required this.heightPx,
      required this.origin,
      this.sourceId,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['width_px'] = Variable<int>(widthPx);
    map['height_px'] = Variable<int>(heightPx);
    map['origin'] = Variable<String>(origin);
    if (!nullToAbsent || sourceId != null) {
      map['source_id'] = Variable<String>(sourceId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  DrawingsCompanion toCompanion(bool nullToAbsent) {
    return DrawingsCompanion(
      id: Value(id),
      widthPx: Value(widthPx),
      heightPx: Value(heightPx),
      origin: Value(origin),
      sourceId: sourceId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceId),
      createdAt: Value(createdAt),
    );
  }

  factory DrawingRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DrawingRow(
      id: serializer.fromJson<String>(json['id']),
      widthPx: serializer.fromJson<int>(json['widthPx']),
      heightPx: serializer.fromJson<int>(json['heightPx']),
      origin: serializer.fromJson<String>(json['origin']),
      sourceId: serializer.fromJson<String?>(json['sourceId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'widthPx': serializer.toJson<int>(widthPx),
      'heightPx': serializer.toJson<int>(heightPx),
      'origin': serializer.toJson<String>(origin),
      'sourceId': serializer.toJson<String?>(sourceId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  DrawingRow copyWith(
          {String? id,
          int? widthPx,
          int? heightPx,
          String? origin,
          Value<String?> sourceId = const Value.absent(),
          DateTime? createdAt}) =>
      DrawingRow(
        id: id ?? this.id,
        widthPx: widthPx ?? this.widthPx,
        heightPx: heightPx ?? this.heightPx,
        origin: origin ?? this.origin,
        sourceId: sourceId.present ? sourceId.value : this.sourceId,
        createdAt: createdAt ?? this.createdAt,
      );
  DrawingRow copyWithCompanion(DrawingsCompanion data) {
    return DrawingRow(
      id: data.id.present ? data.id.value : this.id,
      widthPx: data.widthPx.present ? data.widthPx.value : this.widthPx,
      heightPx: data.heightPx.present ? data.heightPx.value : this.heightPx,
      origin: data.origin.present ? data.origin.value : this.origin,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DrawingRow(')
          ..write('id: $id, ')
          ..write('widthPx: $widthPx, ')
          ..write('heightPx: $heightPx, ')
          ..write('origin: $origin, ')
          ..write('sourceId: $sourceId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, widthPx, heightPx, origin, sourceId, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DrawingRow &&
          other.id == this.id &&
          other.widthPx == this.widthPx &&
          other.heightPx == this.heightPx &&
          other.origin == this.origin &&
          other.sourceId == this.sourceId &&
          other.createdAt == this.createdAt);
}

class DrawingsCompanion extends UpdateCompanion<DrawingRow> {
  final Value<String> id;
  final Value<int> widthPx;
  final Value<int> heightPx;
  final Value<String> origin;
  final Value<String?> sourceId;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const DrawingsCompanion({
    this.id = const Value.absent(),
    this.widthPx = const Value.absent(),
    this.heightPx = const Value.absent(),
    this.origin = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DrawingsCompanion.insert({
    required String id,
    required int widthPx,
    required int heightPx,
    required String origin,
    this.sourceId = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        widthPx = Value(widthPx),
        heightPx = Value(heightPx),
        origin = Value(origin),
        createdAt = Value(createdAt);
  static Insertable<DrawingRow> custom({
    Expression<String>? id,
    Expression<int>? widthPx,
    Expression<int>? heightPx,
    Expression<String>? origin,
    Expression<String>? sourceId,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (widthPx != null) 'width_px': widthPx,
      if (heightPx != null) 'height_px': heightPx,
      if (origin != null) 'origin': origin,
      if (sourceId != null) 'source_id': sourceId,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DrawingsCompanion copyWith(
      {Value<String>? id,
      Value<int>? widthPx,
      Value<int>? heightPx,
      Value<String>? origin,
      Value<String?>? sourceId,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return DrawingsCompanion(
      id: id ?? this.id,
      widthPx: widthPx ?? this.widthPx,
      heightPx: heightPx ?? this.heightPx,
      origin: origin ?? this.origin,
      sourceId: sourceId ?? this.sourceId,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (widthPx.present) {
      map['width_px'] = Variable<int>(widthPx.value);
    }
    if (heightPx.present) {
      map['height_px'] = Variable<int>(heightPx.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DrawingsCompanion(')
          ..write('id: $id, ')
          ..write('widthPx: $widthPx, ')
          ..write('heightPx: $heightPx, ')
          ..write('origin: $origin, ')
          ..write('sourceId: $sourceId, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FiguresTable extends Figures with TableInfo<$FiguresTable, FigureRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FiguresTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _drawingIdMeta =
      const VerificationMeta('drawingId');
  @override
  late final GeneratedColumn<String> drawingId = GeneratedColumn<String>(
      'drawing_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES drawings (id) ON DELETE CASCADE'));
  static const VerificationMeta _defaultRoleMeta =
      const VerificationMeta('defaultRole');
  @override
  late final GeneratedColumn<String> defaultRole = GeneratedColumn<String>(
      'default_role', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _makesSoundsMeta =
      const VerificationMeta('makesSounds');
  @override
  late final GeneratedColumn<bool> makesSounds = GeneratedColumn<bool>(
      'makes_sounds', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("makes_sounds" IN (0, 1))'));
  static const VerificationMeta _viewMeta = const VerificationMeta('view');
  @override
  late final GeneratedColumn<String> view = GeneratedColumn<String>(
      'view', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _headingDegMeta =
      const VerificationMeta('headingDeg');
  @override
  late final GeneratedColumn<int> headingDeg = GeneratedColumn<int>(
      'heading_deg', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _boxXMeta = const VerificationMeta('boxX');
  @override
  late final GeneratedColumn<int> boxX = GeneratedColumn<int>(
      'box_x', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _boxYMeta = const VerificationMeta('boxY');
  @override
  late final GeneratedColumn<int> boxY = GeneratedColumn<int>(
      'box_y', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _boxWMeta = const VerificationMeta('boxW');
  @override
  late final GeneratedColumn<int> boxW = GeneratedColumn<int>(
      'box_w', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _boxHMeta = const VerificationMeta('boxH');
  @override
  late final GeneratedColumn<int> boxH = GeneratedColumn<int>(
      'box_h', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _plateMeta = const VerificationMeta('plate');
  @override
  late final GeneratedColumn<String> plate = GeneratedColumn<String>(
      'plate', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _plateRemovedJsonMeta =
      const VerificationMeta('plateRemovedJson');
  @override
  late final GeneratedColumn<String> plateRemovedJson = GeneratedColumn<String>(
      'plate_removed_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _familyEditedMeta =
      const VerificationMeta('familyEdited');
  @override
  late final GeneratedColumn<String> familyEdited = GeneratedColumn<String>(
      'family_edited', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _foundByAiMeta =
      const VerificationMeta('foundByAi');
  @override
  late final GeneratedColumn<bool> foundByAi = GeneratedColumn<bool>(
      'found_by_ai', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("found_by_ai" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _saveOrderMeta =
      const VerificationMeta('saveOrder');
  @override
  late final GeneratedColumn<int> saveOrder = GeneratedColumn<int>(
      'save_order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        drawingId,
        defaultRole,
        name,
        makesSounds,
        view,
        headingDeg,
        boxX,
        boxY,
        boxW,
        boxH,
        createdAt,
        plate,
        plateRemovedJson,
        familyEdited,
        foundByAi,
        saveOrder
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'figures';
  @override
  VerificationContext validateIntegrity(Insertable<FigureRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('drawing_id')) {
      context.handle(_drawingIdMeta,
          drawingId.isAcceptableOrUnknown(data['drawing_id']!, _drawingIdMeta));
    } else if (isInserting) {
      context.missing(_drawingIdMeta);
    }
    if (data.containsKey('default_role')) {
      context.handle(
          _defaultRoleMeta,
          defaultRole.isAcceptableOrUnknown(
              data['default_role']!, _defaultRoleMeta));
    } else if (isInserting) {
      context.missing(_defaultRoleMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    }
    if (data.containsKey('makes_sounds')) {
      context.handle(
          _makesSoundsMeta,
          makesSounds.isAcceptableOrUnknown(
              data['makes_sounds']!, _makesSoundsMeta));
    } else if (isInserting) {
      context.missing(_makesSoundsMeta);
    }
    if (data.containsKey('view')) {
      context.handle(
          _viewMeta, view.isAcceptableOrUnknown(data['view']!, _viewMeta));
    } else if (isInserting) {
      context.missing(_viewMeta);
    }
    if (data.containsKey('heading_deg')) {
      context.handle(
          _headingDegMeta,
          headingDeg.isAcceptableOrUnknown(
              data['heading_deg']!, _headingDegMeta));
    }
    if (data.containsKey('box_x')) {
      context.handle(
          _boxXMeta, boxX.isAcceptableOrUnknown(data['box_x']!, _boxXMeta));
    } else if (isInserting) {
      context.missing(_boxXMeta);
    }
    if (data.containsKey('box_y')) {
      context.handle(
          _boxYMeta, boxY.isAcceptableOrUnknown(data['box_y']!, _boxYMeta));
    } else if (isInserting) {
      context.missing(_boxYMeta);
    }
    if (data.containsKey('box_w')) {
      context.handle(
          _boxWMeta, boxW.isAcceptableOrUnknown(data['box_w']!, _boxWMeta));
    } else if (isInserting) {
      context.missing(_boxWMeta);
    }
    if (data.containsKey('box_h')) {
      context.handle(
          _boxHMeta, boxH.isAcceptableOrUnknown(data['box_h']!, _boxHMeta));
    } else if (isInserting) {
      context.missing(_boxHMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('plate')) {
      context.handle(
          _plateMeta, plate.isAcceptableOrUnknown(data['plate']!, _plateMeta));
    }
    if (data.containsKey('plate_removed_json')) {
      context.handle(
          _plateRemovedJsonMeta,
          plateRemovedJson.isAcceptableOrUnknown(
              data['plate_removed_json']!, _plateRemovedJsonMeta));
    }
    if (data.containsKey('family_edited')) {
      context.handle(
          _familyEditedMeta,
          familyEdited.isAcceptableOrUnknown(
              data['family_edited']!, _familyEditedMeta));
    }
    if (data.containsKey('found_by_ai')) {
      context.handle(
          _foundByAiMeta,
          foundByAi.isAcceptableOrUnknown(
              data['found_by_ai']!, _foundByAiMeta));
    }
    if (data.containsKey('save_order')) {
      context.handle(_saveOrderMeta,
          saveOrder.isAcceptableOrUnknown(data['save_order']!, _saveOrderMeta));
    } else if (isInserting) {
      context.missing(_saveOrderMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FigureRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FigureRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      drawingId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}drawing_id'])!,
      defaultRole: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}default_role'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name']),
      makesSounds: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}makes_sounds'])!,
      view: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}view'])!,
      headingDeg: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}heading_deg']),
      boxX: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}box_x'])!,
      boxY: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}box_y'])!,
      boxW: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}box_w'])!,
      boxH: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}box_h'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      plate: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}plate']),
      plateRemovedJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}plate_removed_json']),
      familyEdited: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}family_edited'])!,
      foundByAi: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}found_by_ai'])!,
      saveOrder: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}save_order'])!,
    );
  }

  @override
  $FiguresTable createAlias(String alias) {
    return $FiguresTable(attachedDatabase, alias);
  }
}

class FigureRow extends DataClass implements Insertable<FigureRow> {
  final String id;
  final String drawingId;
  final String defaultRole;
  final String? name;
  final bool makesSounds;
  final String view;
  final int? headingDeg;
  final int boxX;
  final int boxY;
  final int boxW;
  final int boxH;
  final DateTime createdAt;
  final String? plate;
  final String? plateRemovedJson;
  final String familyEdited;
  final bool foundByAi;
  final int saveOrder;
  const FigureRow(
      {required this.id,
      required this.drawingId,
      required this.defaultRole,
      this.name,
      required this.makesSounds,
      required this.view,
      this.headingDeg,
      required this.boxX,
      required this.boxY,
      required this.boxW,
      required this.boxH,
      required this.createdAt,
      this.plate,
      this.plateRemovedJson,
      required this.familyEdited,
      required this.foundByAi,
      required this.saveOrder});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['drawing_id'] = Variable<String>(drawingId);
    map['default_role'] = Variable<String>(defaultRole);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    map['makes_sounds'] = Variable<bool>(makesSounds);
    map['view'] = Variable<String>(view);
    if (!nullToAbsent || headingDeg != null) {
      map['heading_deg'] = Variable<int>(headingDeg);
    }
    map['box_x'] = Variable<int>(boxX);
    map['box_y'] = Variable<int>(boxY);
    map['box_w'] = Variable<int>(boxW);
    map['box_h'] = Variable<int>(boxH);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || plate != null) {
      map['plate'] = Variable<String>(plate);
    }
    if (!nullToAbsent || plateRemovedJson != null) {
      map['plate_removed_json'] = Variable<String>(plateRemovedJson);
    }
    map['family_edited'] = Variable<String>(familyEdited);
    map['found_by_ai'] = Variable<bool>(foundByAi);
    map['save_order'] = Variable<int>(saveOrder);
    return map;
  }

  FiguresCompanion toCompanion(bool nullToAbsent) {
    return FiguresCompanion(
      id: Value(id),
      drawingId: Value(drawingId),
      defaultRole: Value(defaultRole),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      makesSounds: Value(makesSounds),
      view: Value(view),
      headingDeg: headingDeg == null && nullToAbsent
          ? const Value.absent()
          : Value(headingDeg),
      boxX: Value(boxX),
      boxY: Value(boxY),
      boxW: Value(boxW),
      boxH: Value(boxH),
      createdAt: Value(createdAt),
      plate:
          plate == null && nullToAbsent ? const Value.absent() : Value(plate),
      plateRemovedJson: plateRemovedJson == null && nullToAbsent
          ? const Value.absent()
          : Value(plateRemovedJson),
      familyEdited: Value(familyEdited),
      foundByAi: Value(foundByAi),
      saveOrder: Value(saveOrder),
    );
  }

  factory FigureRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FigureRow(
      id: serializer.fromJson<String>(json['id']),
      drawingId: serializer.fromJson<String>(json['drawingId']),
      defaultRole: serializer.fromJson<String>(json['defaultRole']),
      name: serializer.fromJson<String?>(json['name']),
      makesSounds: serializer.fromJson<bool>(json['makesSounds']),
      view: serializer.fromJson<String>(json['view']),
      headingDeg: serializer.fromJson<int?>(json['headingDeg']),
      boxX: serializer.fromJson<int>(json['boxX']),
      boxY: serializer.fromJson<int>(json['boxY']),
      boxW: serializer.fromJson<int>(json['boxW']),
      boxH: serializer.fromJson<int>(json['boxH']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      plate: serializer.fromJson<String?>(json['plate']),
      plateRemovedJson: serializer.fromJson<String?>(json['plateRemovedJson']),
      familyEdited: serializer.fromJson<String>(json['familyEdited']),
      foundByAi: serializer.fromJson<bool>(json['foundByAi']),
      saveOrder: serializer.fromJson<int>(json['saveOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'drawingId': serializer.toJson<String>(drawingId),
      'defaultRole': serializer.toJson<String>(defaultRole),
      'name': serializer.toJson<String?>(name),
      'makesSounds': serializer.toJson<bool>(makesSounds),
      'view': serializer.toJson<String>(view),
      'headingDeg': serializer.toJson<int?>(headingDeg),
      'boxX': serializer.toJson<int>(boxX),
      'boxY': serializer.toJson<int>(boxY),
      'boxW': serializer.toJson<int>(boxW),
      'boxH': serializer.toJson<int>(boxH),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'plate': serializer.toJson<String?>(plate),
      'plateRemovedJson': serializer.toJson<String?>(plateRemovedJson),
      'familyEdited': serializer.toJson<String>(familyEdited),
      'foundByAi': serializer.toJson<bool>(foundByAi),
      'saveOrder': serializer.toJson<int>(saveOrder),
    };
  }

  FigureRow copyWith(
          {String? id,
          String? drawingId,
          String? defaultRole,
          Value<String?> name = const Value.absent(),
          bool? makesSounds,
          String? view,
          Value<int?> headingDeg = const Value.absent(),
          int? boxX,
          int? boxY,
          int? boxW,
          int? boxH,
          DateTime? createdAt,
          Value<String?> plate = const Value.absent(),
          Value<String?> plateRemovedJson = const Value.absent(),
          String? familyEdited,
          bool? foundByAi,
          int? saveOrder}) =>
      FigureRow(
        id: id ?? this.id,
        drawingId: drawingId ?? this.drawingId,
        defaultRole: defaultRole ?? this.defaultRole,
        name: name.present ? name.value : this.name,
        makesSounds: makesSounds ?? this.makesSounds,
        view: view ?? this.view,
        headingDeg: headingDeg.present ? headingDeg.value : this.headingDeg,
        boxX: boxX ?? this.boxX,
        boxY: boxY ?? this.boxY,
        boxW: boxW ?? this.boxW,
        boxH: boxH ?? this.boxH,
        createdAt: createdAt ?? this.createdAt,
        plate: plate.present ? plate.value : this.plate,
        plateRemovedJson: plateRemovedJson.present
            ? plateRemovedJson.value
            : this.plateRemovedJson,
        familyEdited: familyEdited ?? this.familyEdited,
        foundByAi: foundByAi ?? this.foundByAi,
        saveOrder: saveOrder ?? this.saveOrder,
      );
  FigureRow copyWithCompanion(FiguresCompanion data) {
    return FigureRow(
      id: data.id.present ? data.id.value : this.id,
      drawingId: data.drawingId.present ? data.drawingId.value : this.drawingId,
      defaultRole:
          data.defaultRole.present ? data.defaultRole.value : this.defaultRole,
      name: data.name.present ? data.name.value : this.name,
      makesSounds:
          data.makesSounds.present ? data.makesSounds.value : this.makesSounds,
      view: data.view.present ? data.view.value : this.view,
      headingDeg:
          data.headingDeg.present ? data.headingDeg.value : this.headingDeg,
      boxX: data.boxX.present ? data.boxX.value : this.boxX,
      boxY: data.boxY.present ? data.boxY.value : this.boxY,
      boxW: data.boxW.present ? data.boxW.value : this.boxW,
      boxH: data.boxH.present ? data.boxH.value : this.boxH,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      plate: data.plate.present ? data.plate.value : this.plate,
      plateRemovedJson: data.plateRemovedJson.present
          ? data.plateRemovedJson.value
          : this.plateRemovedJson,
      familyEdited: data.familyEdited.present
          ? data.familyEdited.value
          : this.familyEdited,
      foundByAi: data.foundByAi.present ? data.foundByAi.value : this.foundByAi,
      saveOrder: data.saveOrder.present ? data.saveOrder.value : this.saveOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FigureRow(')
          ..write('id: $id, ')
          ..write('drawingId: $drawingId, ')
          ..write('defaultRole: $defaultRole, ')
          ..write('name: $name, ')
          ..write('makesSounds: $makesSounds, ')
          ..write('view: $view, ')
          ..write('headingDeg: $headingDeg, ')
          ..write('boxX: $boxX, ')
          ..write('boxY: $boxY, ')
          ..write('boxW: $boxW, ')
          ..write('boxH: $boxH, ')
          ..write('createdAt: $createdAt, ')
          ..write('plate: $plate, ')
          ..write('plateRemovedJson: $plateRemovedJson, ')
          ..write('familyEdited: $familyEdited, ')
          ..write('foundByAi: $foundByAi, ')
          ..write('saveOrder: $saveOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      drawingId,
      defaultRole,
      name,
      makesSounds,
      view,
      headingDeg,
      boxX,
      boxY,
      boxW,
      boxH,
      createdAt,
      plate,
      plateRemovedJson,
      familyEdited,
      foundByAi,
      saveOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FigureRow &&
          other.id == this.id &&
          other.drawingId == this.drawingId &&
          other.defaultRole == this.defaultRole &&
          other.name == this.name &&
          other.makesSounds == this.makesSounds &&
          other.view == this.view &&
          other.headingDeg == this.headingDeg &&
          other.boxX == this.boxX &&
          other.boxY == this.boxY &&
          other.boxW == this.boxW &&
          other.boxH == this.boxH &&
          other.createdAt == this.createdAt &&
          other.plate == this.plate &&
          other.plateRemovedJson == this.plateRemovedJson &&
          other.familyEdited == this.familyEdited &&
          other.foundByAi == this.foundByAi &&
          other.saveOrder == this.saveOrder);
}

class FiguresCompanion extends UpdateCompanion<FigureRow> {
  final Value<String> id;
  final Value<String> drawingId;
  final Value<String> defaultRole;
  final Value<String?> name;
  final Value<bool> makesSounds;
  final Value<String> view;
  final Value<int?> headingDeg;
  final Value<int> boxX;
  final Value<int> boxY;
  final Value<int> boxW;
  final Value<int> boxH;
  final Value<DateTime> createdAt;
  final Value<String?> plate;
  final Value<String?> plateRemovedJson;
  final Value<String> familyEdited;
  final Value<bool> foundByAi;
  final Value<int> saveOrder;
  final Value<int> rowid;
  const FiguresCompanion({
    this.id = const Value.absent(),
    this.drawingId = const Value.absent(),
    this.defaultRole = const Value.absent(),
    this.name = const Value.absent(),
    this.makesSounds = const Value.absent(),
    this.view = const Value.absent(),
    this.headingDeg = const Value.absent(),
    this.boxX = const Value.absent(),
    this.boxY = const Value.absent(),
    this.boxW = const Value.absent(),
    this.boxH = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.plate = const Value.absent(),
    this.plateRemovedJson = const Value.absent(),
    this.familyEdited = const Value.absent(),
    this.foundByAi = const Value.absent(),
    this.saveOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FiguresCompanion.insert({
    required String id,
    required String drawingId,
    required String defaultRole,
    this.name = const Value.absent(),
    required bool makesSounds,
    required String view,
    this.headingDeg = const Value.absent(),
    required int boxX,
    required int boxY,
    required int boxW,
    required int boxH,
    required DateTime createdAt,
    this.plate = const Value.absent(),
    this.plateRemovedJson = const Value.absent(),
    this.familyEdited = const Value.absent(),
    this.foundByAi = const Value.absent(),
    required int saveOrder,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        drawingId = Value(drawingId),
        defaultRole = Value(defaultRole),
        makesSounds = Value(makesSounds),
        view = Value(view),
        boxX = Value(boxX),
        boxY = Value(boxY),
        boxW = Value(boxW),
        boxH = Value(boxH),
        createdAt = Value(createdAt),
        saveOrder = Value(saveOrder);
  static Insertable<FigureRow> custom({
    Expression<String>? id,
    Expression<String>? drawingId,
    Expression<String>? defaultRole,
    Expression<String>? name,
    Expression<bool>? makesSounds,
    Expression<String>? view,
    Expression<int>? headingDeg,
    Expression<int>? boxX,
    Expression<int>? boxY,
    Expression<int>? boxW,
    Expression<int>? boxH,
    Expression<DateTime>? createdAt,
    Expression<String>? plate,
    Expression<String>? plateRemovedJson,
    Expression<String>? familyEdited,
    Expression<bool>? foundByAi,
    Expression<int>? saveOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (drawingId != null) 'drawing_id': drawingId,
      if (defaultRole != null) 'default_role': defaultRole,
      if (name != null) 'name': name,
      if (makesSounds != null) 'makes_sounds': makesSounds,
      if (view != null) 'view': view,
      if (headingDeg != null) 'heading_deg': headingDeg,
      if (boxX != null) 'box_x': boxX,
      if (boxY != null) 'box_y': boxY,
      if (boxW != null) 'box_w': boxW,
      if (boxH != null) 'box_h': boxH,
      if (createdAt != null) 'created_at': createdAt,
      if (plate != null) 'plate': plate,
      if (plateRemovedJson != null) 'plate_removed_json': plateRemovedJson,
      if (familyEdited != null) 'family_edited': familyEdited,
      if (foundByAi != null) 'found_by_ai': foundByAi,
      if (saveOrder != null) 'save_order': saveOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FiguresCompanion copyWith(
      {Value<String>? id,
      Value<String>? drawingId,
      Value<String>? defaultRole,
      Value<String?>? name,
      Value<bool>? makesSounds,
      Value<String>? view,
      Value<int?>? headingDeg,
      Value<int>? boxX,
      Value<int>? boxY,
      Value<int>? boxW,
      Value<int>? boxH,
      Value<DateTime>? createdAt,
      Value<String?>? plate,
      Value<String?>? plateRemovedJson,
      Value<String>? familyEdited,
      Value<bool>? foundByAi,
      Value<int>? saveOrder,
      Value<int>? rowid}) {
    return FiguresCompanion(
      id: id ?? this.id,
      drawingId: drawingId ?? this.drawingId,
      defaultRole: defaultRole ?? this.defaultRole,
      name: name ?? this.name,
      makesSounds: makesSounds ?? this.makesSounds,
      view: view ?? this.view,
      headingDeg: headingDeg ?? this.headingDeg,
      boxX: boxX ?? this.boxX,
      boxY: boxY ?? this.boxY,
      boxW: boxW ?? this.boxW,
      boxH: boxH ?? this.boxH,
      createdAt: createdAt ?? this.createdAt,
      plate: plate ?? this.plate,
      plateRemovedJson: plateRemovedJson ?? this.plateRemovedJson,
      familyEdited: familyEdited ?? this.familyEdited,
      foundByAi: foundByAi ?? this.foundByAi,
      saveOrder: saveOrder ?? this.saveOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (drawingId.present) {
      map['drawing_id'] = Variable<String>(drawingId.value);
    }
    if (defaultRole.present) {
      map['default_role'] = Variable<String>(defaultRole.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (makesSounds.present) {
      map['makes_sounds'] = Variable<bool>(makesSounds.value);
    }
    if (view.present) {
      map['view'] = Variable<String>(view.value);
    }
    if (headingDeg.present) {
      map['heading_deg'] = Variable<int>(headingDeg.value);
    }
    if (boxX.present) {
      map['box_x'] = Variable<int>(boxX.value);
    }
    if (boxY.present) {
      map['box_y'] = Variable<int>(boxY.value);
    }
    if (boxW.present) {
      map['box_w'] = Variable<int>(boxW.value);
    }
    if (boxH.present) {
      map['box_h'] = Variable<int>(boxH.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (plate.present) {
      map['plate'] = Variable<String>(plate.value);
    }
    if (plateRemovedJson.present) {
      map['plate_removed_json'] = Variable<String>(plateRemovedJson.value);
    }
    if (familyEdited.present) {
      map['family_edited'] = Variable<String>(familyEdited.value);
    }
    if (foundByAi.present) {
      map['found_by_ai'] = Variable<bool>(foundByAi.value);
    }
    if (saveOrder.present) {
      map['save_order'] = Variable<int>(saveOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FiguresCompanion(')
          ..write('id: $id, ')
          ..write('drawingId: $drawingId, ')
          ..write('defaultRole: $defaultRole, ')
          ..write('name: $name, ')
          ..write('makesSounds: $makesSounds, ')
          ..write('view: $view, ')
          ..write('headingDeg: $headingDeg, ')
          ..write('boxX: $boxX, ')
          ..write('boxY: $boxY, ')
          ..write('boxW: $boxW, ')
          ..write('boxH: $boxH, ')
          ..write('createdAt: $createdAt, ')
          ..write('plate: $plate, ')
          ..write('plateRemovedJson: $plateRemovedJson, ')
          ..write('familyEdited: $familyEdited, ')
          ..write('foundByAi: $foundByAi, ')
          ..write('saveOrder: $saveOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BackdropsTable extends Backdrops
    with TableInfo<$BackdropsTable, BackdropRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BackdropsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _baseJsonMeta =
      const VerificationMeta('baseJson');
  @override
  late final GeneratedColumn<String> baseJson = GeneratedColumn<String>(
      'base_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _itemsJsonMeta =
      const VerificationMeta('itemsJson');
  @override
  late final GeneratedColumn<String> itemsJson = GeneratedColumn<String>(
      'items_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _flatDrawingIdMeta =
      const VerificationMeta('flatDrawingId');
  @override
  late final GeneratedColumn<String> flatDrawingId = GeneratedColumn<String>(
      'flat_drawing_id', aliasedName, true,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES drawings (id) ON DELETE SET NULL'));
  static const VerificationMeta _sourceDrawingIdMeta =
      const VerificationMeta('sourceDrawingId');
  @override
  late final GeneratedColumn<String> sourceDrawingId = GeneratedColumn<String>(
      'source_drawing_id', aliasedName, true,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES drawings (id) ON DELETE CASCADE'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        name,
        baseJson,
        itemsJson,
        flatDrawingId,
        sourceDrawingId,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'backdrops';
  @override
  VerificationContext validateIntegrity(Insertable<BackdropRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    }
    if (data.containsKey('base_json')) {
      context.handle(_baseJsonMeta,
          baseJson.isAcceptableOrUnknown(data['base_json']!, _baseJsonMeta));
    } else if (isInserting) {
      context.missing(_baseJsonMeta);
    }
    if (data.containsKey('items_json')) {
      context.handle(_itemsJsonMeta,
          itemsJson.isAcceptableOrUnknown(data['items_json']!, _itemsJsonMeta));
    } else if (isInserting) {
      context.missing(_itemsJsonMeta);
    }
    if (data.containsKey('flat_drawing_id')) {
      context.handle(
          _flatDrawingIdMeta,
          flatDrawingId.isAcceptableOrUnknown(
              data['flat_drawing_id']!, _flatDrawingIdMeta));
    }
    if (data.containsKey('source_drawing_id')) {
      context.handle(
          _sourceDrawingIdMeta,
          sourceDrawingId.isAcceptableOrUnknown(
              data['source_drawing_id']!, _sourceDrawingIdMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BackdropRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BackdropRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name']),
      baseJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}base_json'])!,
      itemsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}items_json'])!,
      flatDrawingId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}flat_drawing_id']),
      sourceDrawingId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}source_drawing_id']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $BackdropsTable createAlias(String alias) {
    return $BackdropsTable(attachedDatabase, alias);
  }
}

class BackdropRow extends DataClass implements Insertable<BackdropRow> {
  final String id;
  final String? name;
  final String baseJson;
  final String itemsJson;
  final String? flatDrawingId;
  final String? sourceDrawingId;
  final DateTime createdAt;
  final DateTime updatedAt;
  const BackdropRow(
      {required this.id,
      this.name,
      required this.baseJson,
      required this.itemsJson,
      this.flatDrawingId,
      this.sourceDrawingId,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    map['base_json'] = Variable<String>(baseJson);
    map['items_json'] = Variable<String>(itemsJson);
    if (!nullToAbsent || flatDrawingId != null) {
      map['flat_drawing_id'] = Variable<String>(flatDrawingId);
    }
    if (!nullToAbsent || sourceDrawingId != null) {
      map['source_drawing_id'] = Variable<String>(sourceDrawingId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  BackdropsCompanion toCompanion(bool nullToAbsent) {
    return BackdropsCompanion(
      id: Value(id),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      baseJson: Value(baseJson),
      itemsJson: Value(itemsJson),
      flatDrawingId: flatDrawingId == null && nullToAbsent
          ? const Value.absent()
          : Value(flatDrawingId),
      sourceDrawingId: sourceDrawingId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceDrawingId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory BackdropRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BackdropRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String?>(json['name']),
      baseJson: serializer.fromJson<String>(json['baseJson']),
      itemsJson: serializer.fromJson<String>(json['itemsJson']),
      flatDrawingId: serializer.fromJson<String?>(json['flatDrawingId']),
      sourceDrawingId: serializer.fromJson<String?>(json['sourceDrawingId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String?>(name),
      'baseJson': serializer.toJson<String>(baseJson),
      'itemsJson': serializer.toJson<String>(itemsJson),
      'flatDrawingId': serializer.toJson<String?>(flatDrawingId),
      'sourceDrawingId': serializer.toJson<String?>(sourceDrawingId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  BackdropRow copyWith(
          {String? id,
          Value<String?> name = const Value.absent(),
          String? baseJson,
          String? itemsJson,
          Value<String?> flatDrawingId = const Value.absent(),
          Value<String?> sourceDrawingId = const Value.absent(),
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      BackdropRow(
        id: id ?? this.id,
        name: name.present ? name.value : this.name,
        baseJson: baseJson ?? this.baseJson,
        itemsJson: itemsJson ?? this.itemsJson,
        flatDrawingId:
            flatDrawingId.present ? flatDrawingId.value : this.flatDrawingId,
        sourceDrawingId: sourceDrawingId.present
            ? sourceDrawingId.value
            : this.sourceDrawingId,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  BackdropRow copyWithCompanion(BackdropsCompanion data) {
    return BackdropRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      baseJson: data.baseJson.present ? data.baseJson.value : this.baseJson,
      itemsJson: data.itemsJson.present ? data.itemsJson.value : this.itemsJson,
      flatDrawingId: data.flatDrawingId.present
          ? data.flatDrawingId.value
          : this.flatDrawingId,
      sourceDrawingId: data.sourceDrawingId.present
          ? data.sourceDrawingId.value
          : this.sourceDrawingId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BackdropRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('baseJson: $baseJson, ')
          ..write('itemsJson: $itemsJson, ')
          ..write('flatDrawingId: $flatDrawingId, ')
          ..write('sourceDrawingId: $sourceDrawingId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, baseJson, itemsJson, flatDrawingId,
      sourceDrawingId, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BackdropRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.baseJson == this.baseJson &&
          other.itemsJson == this.itemsJson &&
          other.flatDrawingId == this.flatDrawingId &&
          other.sourceDrawingId == this.sourceDrawingId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class BackdropsCompanion extends UpdateCompanion<BackdropRow> {
  final Value<String> id;
  final Value<String?> name;
  final Value<String> baseJson;
  final Value<String> itemsJson;
  final Value<String?> flatDrawingId;
  final Value<String?> sourceDrawingId;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const BackdropsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.baseJson = const Value.absent(),
    this.itemsJson = const Value.absent(),
    this.flatDrawingId = const Value.absent(),
    this.sourceDrawingId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BackdropsCompanion.insert({
    required String id,
    this.name = const Value.absent(),
    required String baseJson,
    required String itemsJson,
    this.flatDrawingId = const Value.absent(),
    this.sourceDrawingId = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        baseJson = Value(baseJson),
        itemsJson = Value(itemsJson),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt);
  static Insertable<BackdropRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? baseJson,
    Expression<String>? itemsJson,
    Expression<String>? flatDrawingId,
    Expression<String>? sourceDrawingId,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (baseJson != null) 'base_json': baseJson,
      if (itemsJson != null) 'items_json': itemsJson,
      if (flatDrawingId != null) 'flat_drawing_id': flatDrawingId,
      if (sourceDrawingId != null) 'source_drawing_id': sourceDrawingId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BackdropsCompanion copyWith(
      {Value<String>? id,
      Value<String?>? name,
      Value<String>? baseJson,
      Value<String>? itemsJson,
      Value<String?>? flatDrawingId,
      Value<String?>? sourceDrawingId,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return BackdropsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      baseJson: baseJson ?? this.baseJson,
      itemsJson: itemsJson ?? this.itemsJson,
      flatDrawingId: flatDrawingId ?? this.flatDrawingId,
      sourceDrawingId: sourceDrawingId ?? this.sourceDrawingId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (baseJson.present) {
      map['base_json'] = Variable<String>(baseJson.value);
    }
    if (itemsJson.present) {
      map['items_json'] = Variable<String>(itemsJson.value);
    }
    if (flatDrawingId.present) {
      map['flat_drawing_id'] = Variable<String>(flatDrawingId.value);
    }
    if (sourceDrawingId.present) {
      map['source_drawing_id'] = Variable<String>(sourceDrawingId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BackdropsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('baseJson: $baseJson, ')
          ..write('itemsJson: $itemsJson, ')
          ..write('flatDrawingId: $flatDrawingId, ')
          ..write('sourceDrawingId: $sourceDrawingId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FigureTagsTable extends FigureTags
    with TableInfo<$FigureTagsTable, FigureTagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FigureTagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _figureIdMeta =
      const VerificationMeta('figureId');
  @override
  late final GeneratedColumn<String> figureId = GeneratedColumn<String>(
      'figure_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES figures (id) ON DELETE CASCADE'));
  static const VerificationMeta _tagMeta = const VerificationMeta('tag');
  @override
  late final GeneratedColumn<String> tag = GeneratedColumn<String>(
      'tag', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [figureId, tag];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'figure_tags';
  @override
  VerificationContext validateIntegrity(Insertable<FigureTagRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('figure_id')) {
      context.handle(_figureIdMeta,
          figureId.isAcceptableOrUnknown(data['figure_id']!, _figureIdMeta));
    } else if (isInserting) {
      context.missing(_figureIdMeta);
    }
    if (data.containsKey('tag')) {
      context.handle(
          _tagMeta, tag.isAcceptableOrUnknown(data['tag']!, _tagMeta));
    } else if (isInserting) {
      context.missing(_tagMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {figureId, tag};
  @override
  FigureTagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FigureTagRow(
      figureId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}figure_id'])!,
      tag: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tag'])!,
    );
  }

  @override
  $FigureTagsTable createAlias(String alias) {
    return $FigureTagsTable(attachedDatabase, alias);
  }
}

class FigureTagRow extends DataClass implements Insertable<FigureTagRow> {
  final String figureId;
  final String tag;
  const FigureTagRow({required this.figureId, required this.tag});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['figure_id'] = Variable<String>(figureId);
    map['tag'] = Variable<String>(tag);
    return map;
  }

  FigureTagsCompanion toCompanion(bool nullToAbsent) {
    return FigureTagsCompanion(
      figureId: Value(figureId),
      tag: Value(tag),
    );
  }

  factory FigureTagRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FigureTagRow(
      figureId: serializer.fromJson<String>(json['figureId']),
      tag: serializer.fromJson<String>(json['tag']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'figureId': serializer.toJson<String>(figureId),
      'tag': serializer.toJson<String>(tag),
    };
  }

  FigureTagRow copyWith({String? figureId, String? tag}) => FigureTagRow(
        figureId: figureId ?? this.figureId,
        tag: tag ?? this.tag,
      );
  FigureTagRow copyWithCompanion(FigureTagsCompanion data) {
    return FigureTagRow(
      figureId: data.figureId.present ? data.figureId.value : this.figureId,
      tag: data.tag.present ? data.tag.value : this.tag,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FigureTagRow(')
          ..write('figureId: $figureId, ')
          ..write('tag: $tag')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(figureId, tag);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FigureTagRow &&
          other.figureId == this.figureId &&
          other.tag == this.tag);
}

class FigureTagsCompanion extends UpdateCompanion<FigureTagRow> {
  final Value<String> figureId;
  final Value<String> tag;
  final Value<int> rowid;
  const FigureTagsCompanion({
    this.figureId = const Value.absent(),
    this.tag = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FigureTagsCompanion.insert({
    required String figureId,
    required String tag,
    this.rowid = const Value.absent(),
  })  : figureId = Value(figureId),
        tag = Value(tag);
  static Insertable<FigureTagRow> custom({
    Expression<String>? figureId,
    Expression<String>? tag,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (figureId != null) 'figure_id': figureId,
      if (tag != null) 'tag': tag,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FigureTagsCompanion copyWith(
      {Value<String>? figureId, Value<String>? tag, Value<int>? rowid}) {
    return FigureTagsCompanion(
      figureId: figureId ?? this.figureId,
      tag: tag ?? this.tag,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (figureId.present) {
      map['figure_id'] = Variable<String>(figureId.value);
    }
    if (tag.present) {
      map['tag'] = Variable<String>(tag.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FigureTagsCompanion(')
          ..write('figureId: $figureId, ')
          ..write('tag: $tag, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BackdropTagsTable extends BackdropTags
    with TableInfo<$BackdropTagsTable, BackdropTagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BackdropTagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _backdropIdMeta =
      const VerificationMeta('backdropId');
  @override
  late final GeneratedColumn<String> backdropId = GeneratedColumn<String>(
      'backdrop_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES backdrops (id) ON DELETE CASCADE'));
  static const VerificationMeta _tagMeta = const VerificationMeta('tag');
  @override
  late final GeneratedColumn<String> tag = GeneratedColumn<String>(
      'tag', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [backdropId, tag];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'backdrop_tags';
  @override
  VerificationContext validateIntegrity(Insertable<BackdropTagRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('backdrop_id')) {
      context.handle(
          _backdropIdMeta,
          backdropId.isAcceptableOrUnknown(
              data['backdrop_id']!, _backdropIdMeta));
    } else if (isInserting) {
      context.missing(_backdropIdMeta);
    }
    if (data.containsKey('tag')) {
      context.handle(
          _tagMeta, tag.isAcceptableOrUnknown(data['tag']!, _tagMeta));
    } else if (isInserting) {
      context.missing(_tagMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {backdropId, tag};
  @override
  BackdropTagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BackdropTagRow(
      backdropId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}backdrop_id'])!,
      tag: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tag'])!,
    );
  }

  @override
  $BackdropTagsTable createAlias(String alias) {
    return $BackdropTagsTable(attachedDatabase, alias);
  }
}

class BackdropTagRow extends DataClass implements Insertable<BackdropTagRow> {
  final String backdropId;
  final String tag;
  const BackdropTagRow({required this.backdropId, required this.tag});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['backdrop_id'] = Variable<String>(backdropId);
    map['tag'] = Variable<String>(tag);
    return map;
  }

  BackdropTagsCompanion toCompanion(bool nullToAbsent) {
    return BackdropTagsCompanion(
      backdropId: Value(backdropId),
      tag: Value(tag),
    );
  }

  factory BackdropTagRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BackdropTagRow(
      backdropId: serializer.fromJson<String>(json['backdropId']),
      tag: serializer.fromJson<String>(json['tag']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'backdropId': serializer.toJson<String>(backdropId),
      'tag': serializer.toJson<String>(tag),
    };
  }

  BackdropTagRow copyWith({String? backdropId, String? tag}) => BackdropTagRow(
        backdropId: backdropId ?? this.backdropId,
        tag: tag ?? this.tag,
      );
  BackdropTagRow copyWithCompanion(BackdropTagsCompanion data) {
    return BackdropTagRow(
      backdropId:
          data.backdropId.present ? data.backdropId.value : this.backdropId,
      tag: data.tag.present ? data.tag.value : this.tag,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BackdropTagRow(')
          ..write('backdropId: $backdropId, ')
          ..write('tag: $tag')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(backdropId, tag);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BackdropTagRow &&
          other.backdropId == this.backdropId &&
          other.tag == this.tag);
}

class BackdropTagsCompanion extends UpdateCompanion<BackdropTagRow> {
  final Value<String> backdropId;
  final Value<String> tag;
  final Value<int> rowid;
  const BackdropTagsCompanion({
    this.backdropId = const Value.absent(),
    this.tag = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BackdropTagsCompanion.insert({
    required String backdropId,
    required String tag,
    this.rowid = const Value.absent(),
  })  : backdropId = Value(backdropId),
        tag = Value(tag);
  static Insertable<BackdropTagRow> custom({
    Expression<String>? backdropId,
    Expression<String>? tag,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (backdropId != null) 'backdrop_id': backdropId,
      if (tag != null) 'tag': tag,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BackdropTagsCompanion copyWith(
      {Value<String>? backdropId, Value<String>? tag, Value<int>? rowid}) {
    return BackdropTagsCompanion(
      backdropId: backdropId ?? this.backdropId,
      tag: tag ?? this.tag,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (backdropId.present) {
      map['backdrop_id'] = Variable<String>(backdropId.value);
    }
    if (tag.present) {
      map['tag'] = Variable<String>(tag.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BackdropTagsCompanion(')
          ..write('backdropId: $backdropId, ')
          ..write('tag: $tag, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FigureMetadataEntriesTable extends FigureMetadataEntries
    with TableInfo<$FigureMetadataEntriesTable, FigureMetadataRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FigureMetadataEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _figureIdMeta =
      const VerificationMeta('figureId');
  @override
  late final GeneratedColumn<String> figureId = GeneratedColumn<String>(
      'figure_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES figures (id) ON DELETE CASCADE'));
  static const VerificationMeta _measuredJsonMeta =
      const VerificationMeta('measuredJson');
  @override
  late final GeneratedColumn<String> measuredJson = GeneratedColumn<String>(
      'measured_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _measuredVersionMeta =
      const VerificationMeta('measuredVersion');
  @override
  late final GeneratedColumn<int> measuredVersion = GeneratedColumn<int>(
      'measured_version', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _descriptionJsonMeta =
      const VerificationMeta('descriptionJson');
  @override
  late final GeneratedColumn<String> descriptionJson = GeneratedColumn<String>(
      'description_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _descriptionSourceMeta =
      const VerificationMeta('descriptionSource');
  @override
  late final GeneratedColumn<String> descriptionSource =
      GeneratedColumn<String>('description_source', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        figureId,
        measuredJson,
        measuredVersion,
        descriptionJson,
        descriptionSource,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'figure_metadata';
  @override
  VerificationContext validateIntegrity(Insertable<FigureMetadataRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('figure_id')) {
      context.handle(_figureIdMeta,
          figureId.isAcceptableOrUnknown(data['figure_id']!, _figureIdMeta));
    } else if (isInserting) {
      context.missing(_figureIdMeta);
    }
    if (data.containsKey('measured_json')) {
      context.handle(
          _measuredJsonMeta,
          measuredJson.isAcceptableOrUnknown(
              data['measured_json']!, _measuredJsonMeta));
    }
    if (data.containsKey('measured_version')) {
      context.handle(
          _measuredVersionMeta,
          measuredVersion.isAcceptableOrUnknown(
              data['measured_version']!, _measuredVersionMeta));
    }
    if (data.containsKey('description_json')) {
      context.handle(
          _descriptionJsonMeta,
          descriptionJson.isAcceptableOrUnknown(
              data['description_json']!, _descriptionJsonMeta));
    }
    if (data.containsKey('description_source')) {
      context.handle(
          _descriptionSourceMeta,
          descriptionSource.isAcceptableOrUnknown(
              data['description_source']!, _descriptionSourceMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {figureId};
  @override
  FigureMetadataRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FigureMetadataRow(
      figureId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}figure_id'])!,
      measuredJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measured_json']),
      measuredVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}measured_version']),
      descriptionJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}description_json']),
      descriptionSource: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}description_source']),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $FigureMetadataEntriesTable createAlias(String alias) {
    return $FigureMetadataEntriesTable(attachedDatabase, alias);
  }
}

class FigureMetadataRow extends DataClass
    implements Insertable<FigureMetadataRow> {
  final String figureId;
  final String? measuredJson;
  final int? measuredVersion;
  final String? descriptionJson;
  final String? descriptionSource;
  final DateTime updatedAt;
  const FigureMetadataRow(
      {required this.figureId,
      this.measuredJson,
      this.measuredVersion,
      this.descriptionJson,
      this.descriptionSource,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['figure_id'] = Variable<String>(figureId);
    if (!nullToAbsent || measuredJson != null) {
      map['measured_json'] = Variable<String>(measuredJson);
    }
    if (!nullToAbsent || measuredVersion != null) {
      map['measured_version'] = Variable<int>(measuredVersion);
    }
    if (!nullToAbsent || descriptionJson != null) {
      map['description_json'] = Variable<String>(descriptionJson);
    }
    if (!nullToAbsent || descriptionSource != null) {
      map['description_source'] = Variable<String>(descriptionSource);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  FigureMetadataEntriesCompanion toCompanion(bool nullToAbsent) {
    return FigureMetadataEntriesCompanion(
      figureId: Value(figureId),
      measuredJson: measuredJson == null && nullToAbsent
          ? const Value.absent()
          : Value(measuredJson),
      measuredVersion: measuredVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(measuredVersion),
      descriptionJson: descriptionJson == null && nullToAbsent
          ? const Value.absent()
          : Value(descriptionJson),
      descriptionSource: descriptionSource == null && nullToAbsent
          ? const Value.absent()
          : Value(descriptionSource),
      updatedAt: Value(updatedAt),
    );
  }

  factory FigureMetadataRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FigureMetadataRow(
      figureId: serializer.fromJson<String>(json['figureId']),
      measuredJson: serializer.fromJson<String?>(json['measuredJson']),
      measuredVersion: serializer.fromJson<int?>(json['measuredVersion']),
      descriptionJson: serializer.fromJson<String?>(json['descriptionJson']),
      descriptionSource:
          serializer.fromJson<String?>(json['descriptionSource']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'figureId': serializer.toJson<String>(figureId),
      'measuredJson': serializer.toJson<String?>(measuredJson),
      'measuredVersion': serializer.toJson<int?>(measuredVersion),
      'descriptionJson': serializer.toJson<String?>(descriptionJson),
      'descriptionSource': serializer.toJson<String?>(descriptionSource),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  FigureMetadataRow copyWith(
          {String? figureId,
          Value<String?> measuredJson = const Value.absent(),
          Value<int?> measuredVersion = const Value.absent(),
          Value<String?> descriptionJson = const Value.absent(),
          Value<String?> descriptionSource = const Value.absent(),
          DateTime? updatedAt}) =>
      FigureMetadataRow(
        figureId: figureId ?? this.figureId,
        measuredJson:
            measuredJson.present ? measuredJson.value : this.measuredJson,
        measuredVersion: measuredVersion.present
            ? measuredVersion.value
            : this.measuredVersion,
        descriptionJson: descriptionJson.present
            ? descriptionJson.value
            : this.descriptionJson,
        descriptionSource: descriptionSource.present
            ? descriptionSource.value
            : this.descriptionSource,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  FigureMetadataRow copyWithCompanion(FigureMetadataEntriesCompanion data) {
    return FigureMetadataRow(
      figureId: data.figureId.present ? data.figureId.value : this.figureId,
      measuredJson: data.measuredJson.present
          ? data.measuredJson.value
          : this.measuredJson,
      measuredVersion: data.measuredVersion.present
          ? data.measuredVersion.value
          : this.measuredVersion,
      descriptionJson: data.descriptionJson.present
          ? data.descriptionJson.value
          : this.descriptionJson,
      descriptionSource: data.descriptionSource.present
          ? data.descriptionSource.value
          : this.descriptionSource,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FigureMetadataRow(')
          ..write('figureId: $figureId, ')
          ..write('measuredJson: $measuredJson, ')
          ..write('measuredVersion: $measuredVersion, ')
          ..write('descriptionJson: $descriptionJson, ')
          ..write('descriptionSource: $descriptionSource, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(figureId, measuredJson, measuredVersion,
      descriptionJson, descriptionSource, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FigureMetadataRow &&
          other.figureId == this.figureId &&
          other.measuredJson == this.measuredJson &&
          other.measuredVersion == this.measuredVersion &&
          other.descriptionJson == this.descriptionJson &&
          other.descriptionSource == this.descriptionSource &&
          other.updatedAt == this.updatedAt);
}

class FigureMetadataEntriesCompanion
    extends UpdateCompanion<FigureMetadataRow> {
  final Value<String> figureId;
  final Value<String?> measuredJson;
  final Value<int?> measuredVersion;
  final Value<String?> descriptionJson;
  final Value<String?> descriptionSource;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const FigureMetadataEntriesCompanion({
    this.figureId = const Value.absent(),
    this.measuredJson = const Value.absent(),
    this.measuredVersion = const Value.absent(),
    this.descriptionJson = const Value.absent(),
    this.descriptionSource = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FigureMetadataEntriesCompanion.insert({
    required String figureId,
    this.measuredJson = const Value.absent(),
    this.measuredVersion = const Value.absent(),
    this.descriptionJson = const Value.absent(),
    this.descriptionSource = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : figureId = Value(figureId),
        updatedAt = Value(updatedAt);
  static Insertable<FigureMetadataRow> custom({
    Expression<String>? figureId,
    Expression<String>? measuredJson,
    Expression<int>? measuredVersion,
    Expression<String>? descriptionJson,
    Expression<String>? descriptionSource,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (figureId != null) 'figure_id': figureId,
      if (measuredJson != null) 'measured_json': measuredJson,
      if (measuredVersion != null) 'measured_version': measuredVersion,
      if (descriptionJson != null) 'description_json': descriptionJson,
      if (descriptionSource != null) 'description_source': descriptionSource,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FigureMetadataEntriesCompanion copyWith(
      {Value<String>? figureId,
      Value<String?>? measuredJson,
      Value<int?>? measuredVersion,
      Value<String?>? descriptionJson,
      Value<String?>? descriptionSource,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return FigureMetadataEntriesCompanion(
      figureId: figureId ?? this.figureId,
      measuredJson: measuredJson ?? this.measuredJson,
      measuredVersion: measuredVersion ?? this.measuredVersion,
      descriptionJson: descriptionJson ?? this.descriptionJson,
      descriptionSource: descriptionSource ?? this.descriptionSource,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (figureId.present) {
      map['figure_id'] = Variable<String>(figureId.value);
    }
    if (measuredJson.present) {
      map['measured_json'] = Variable<String>(measuredJson.value);
    }
    if (measuredVersion.present) {
      map['measured_version'] = Variable<int>(measuredVersion.value);
    }
    if (descriptionJson.present) {
      map['description_json'] = Variable<String>(descriptionJson.value);
    }
    if (descriptionSource.present) {
      map['description_source'] = Variable<String>(descriptionSource.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FigureMetadataEntriesCompanion(')
          ..write('figureId: $figureId, ')
          ..write('measuredJson: $measuredJson, ')
          ..write('measuredVersion: $measuredVersion, ')
          ..write('descriptionJson: $descriptionJson, ')
          ..write('descriptionSource: $descriptionSource, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DrawingMetadataEntriesTable extends DrawingMetadataEntries
    with TableInfo<$DrawingMetadataEntriesTable, DrawingMetadataRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DrawingMetadataEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _drawingIdMeta =
      const VerificationMeta('drawingId');
  @override
  late final GeneratedColumn<String> drawingId = GeneratedColumn<String>(
      'drawing_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES drawings (id) ON DELETE CASCADE'));
  static const VerificationMeta _measuredJsonMeta =
      const VerificationMeta('measuredJson');
  @override
  late final GeneratedColumn<String> measuredJson = GeneratedColumn<String>(
      'measured_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _measuredVersionMeta =
      const VerificationMeta('measuredVersion');
  @override
  late final GeneratedColumn<int> measuredVersion = GeneratedColumn<int>(
      'measured_version', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _descriptionJsonMeta =
      const VerificationMeta('descriptionJson');
  @override
  late final GeneratedColumn<String> descriptionJson = GeneratedColumn<String>(
      'description_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _descriptionSourceMeta =
      const VerificationMeta('descriptionSource');
  @override
  late final GeneratedColumn<String> descriptionSource =
      GeneratedColumn<String>('description_source', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        drawingId,
        measuredJson,
        measuredVersion,
        descriptionJson,
        descriptionSource,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'drawing_metadata';
  @override
  VerificationContext validateIntegrity(Insertable<DrawingMetadataRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('drawing_id')) {
      context.handle(_drawingIdMeta,
          drawingId.isAcceptableOrUnknown(data['drawing_id']!, _drawingIdMeta));
    } else if (isInserting) {
      context.missing(_drawingIdMeta);
    }
    if (data.containsKey('measured_json')) {
      context.handle(
          _measuredJsonMeta,
          measuredJson.isAcceptableOrUnknown(
              data['measured_json']!, _measuredJsonMeta));
    }
    if (data.containsKey('measured_version')) {
      context.handle(
          _measuredVersionMeta,
          measuredVersion.isAcceptableOrUnknown(
              data['measured_version']!, _measuredVersionMeta));
    }
    if (data.containsKey('description_json')) {
      context.handle(
          _descriptionJsonMeta,
          descriptionJson.isAcceptableOrUnknown(
              data['description_json']!, _descriptionJsonMeta));
    }
    if (data.containsKey('description_source')) {
      context.handle(
          _descriptionSourceMeta,
          descriptionSource.isAcceptableOrUnknown(
              data['description_source']!, _descriptionSourceMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {drawingId};
  @override
  DrawingMetadataRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DrawingMetadataRow(
      drawingId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}drawing_id'])!,
      measuredJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measured_json']),
      measuredVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}measured_version']),
      descriptionJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}description_json']),
      descriptionSource: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}description_source']),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $DrawingMetadataEntriesTable createAlias(String alias) {
    return $DrawingMetadataEntriesTable(attachedDatabase, alias);
  }
}

class DrawingMetadataRow extends DataClass
    implements Insertable<DrawingMetadataRow> {
  final String drawingId;
  final String? measuredJson;
  final int? measuredVersion;
  final String? descriptionJson;
  final String? descriptionSource;
  final DateTime updatedAt;
  const DrawingMetadataRow(
      {required this.drawingId,
      this.measuredJson,
      this.measuredVersion,
      this.descriptionJson,
      this.descriptionSource,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['drawing_id'] = Variable<String>(drawingId);
    if (!nullToAbsent || measuredJson != null) {
      map['measured_json'] = Variable<String>(measuredJson);
    }
    if (!nullToAbsent || measuredVersion != null) {
      map['measured_version'] = Variable<int>(measuredVersion);
    }
    if (!nullToAbsent || descriptionJson != null) {
      map['description_json'] = Variable<String>(descriptionJson);
    }
    if (!nullToAbsent || descriptionSource != null) {
      map['description_source'] = Variable<String>(descriptionSource);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  DrawingMetadataEntriesCompanion toCompanion(bool nullToAbsent) {
    return DrawingMetadataEntriesCompanion(
      drawingId: Value(drawingId),
      measuredJson: measuredJson == null && nullToAbsent
          ? const Value.absent()
          : Value(measuredJson),
      measuredVersion: measuredVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(measuredVersion),
      descriptionJson: descriptionJson == null && nullToAbsent
          ? const Value.absent()
          : Value(descriptionJson),
      descriptionSource: descriptionSource == null && nullToAbsent
          ? const Value.absent()
          : Value(descriptionSource),
      updatedAt: Value(updatedAt),
    );
  }

  factory DrawingMetadataRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DrawingMetadataRow(
      drawingId: serializer.fromJson<String>(json['drawingId']),
      measuredJson: serializer.fromJson<String?>(json['measuredJson']),
      measuredVersion: serializer.fromJson<int?>(json['measuredVersion']),
      descriptionJson: serializer.fromJson<String?>(json['descriptionJson']),
      descriptionSource:
          serializer.fromJson<String?>(json['descriptionSource']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'drawingId': serializer.toJson<String>(drawingId),
      'measuredJson': serializer.toJson<String?>(measuredJson),
      'measuredVersion': serializer.toJson<int?>(measuredVersion),
      'descriptionJson': serializer.toJson<String?>(descriptionJson),
      'descriptionSource': serializer.toJson<String?>(descriptionSource),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  DrawingMetadataRow copyWith(
          {String? drawingId,
          Value<String?> measuredJson = const Value.absent(),
          Value<int?> measuredVersion = const Value.absent(),
          Value<String?> descriptionJson = const Value.absent(),
          Value<String?> descriptionSource = const Value.absent(),
          DateTime? updatedAt}) =>
      DrawingMetadataRow(
        drawingId: drawingId ?? this.drawingId,
        measuredJson:
            measuredJson.present ? measuredJson.value : this.measuredJson,
        measuredVersion: measuredVersion.present
            ? measuredVersion.value
            : this.measuredVersion,
        descriptionJson: descriptionJson.present
            ? descriptionJson.value
            : this.descriptionJson,
        descriptionSource: descriptionSource.present
            ? descriptionSource.value
            : this.descriptionSource,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  DrawingMetadataRow copyWithCompanion(DrawingMetadataEntriesCompanion data) {
    return DrawingMetadataRow(
      drawingId: data.drawingId.present ? data.drawingId.value : this.drawingId,
      measuredJson: data.measuredJson.present
          ? data.measuredJson.value
          : this.measuredJson,
      measuredVersion: data.measuredVersion.present
          ? data.measuredVersion.value
          : this.measuredVersion,
      descriptionJson: data.descriptionJson.present
          ? data.descriptionJson.value
          : this.descriptionJson,
      descriptionSource: data.descriptionSource.present
          ? data.descriptionSource.value
          : this.descriptionSource,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DrawingMetadataRow(')
          ..write('drawingId: $drawingId, ')
          ..write('measuredJson: $measuredJson, ')
          ..write('measuredVersion: $measuredVersion, ')
          ..write('descriptionJson: $descriptionJson, ')
          ..write('descriptionSource: $descriptionSource, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(drawingId, measuredJson, measuredVersion,
      descriptionJson, descriptionSource, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DrawingMetadataRow &&
          other.drawingId == this.drawingId &&
          other.measuredJson == this.measuredJson &&
          other.measuredVersion == this.measuredVersion &&
          other.descriptionJson == this.descriptionJson &&
          other.descriptionSource == this.descriptionSource &&
          other.updatedAt == this.updatedAt);
}

class DrawingMetadataEntriesCompanion
    extends UpdateCompanion<DrawingMetadataRow> {
  final Value<String> drawingId;
  final Value<String?> measuredJson;
  final Value<int?> measuredVersion;
  final Value<String?> descriptionJson;
  final Value<String?> descriptionSource;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const DrawingMetadataEntriesCompanion({
    this.drawingId = const Value.absent(),
    this.measuredJson = const Value.absent(),
    this.measuredVersion = const Value.absent(),
    this.descriptionJson = const Value.absent(),
    this.descriptionSource = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DrawingMetadataEntriesCompanion.insert({
    required String drawingId,
    this.measuredJson = const Value.absent(),
    this.measuredVersion = const Value.absent(),
    this.descriptionJson = const Value.absent(),
    this.descriptionSource = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : drawingId = Value(drawingId),
        updatedAt = Value(updatedAt);
  static Insertable<DrawingMetadataRow> custom({
    Expression<String>? drawingId,
    Expression<String>? measuredJson,
    Expression<int>? measuredVersion,
    Expression<String>? descriptionJson,
    Expression<String>? descriptionSource,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (drawingId != null) 'drawing_id': drawingId,
      if (measuredJson != null) 'measured_json': measuredJson,
      if (measuredVersion != null) 'measured_version': measuredVersion,
      if (descriptionJson != null) 'description_json': descriptionJson,
      if (descriptionSource != null) 'description_source': descriptionSource,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DrawingMetadataEntriesCompanion copyWith(
      {Value<String>? drawingId,
      Value<String?>? measuredJson,
      Value<int?>? measuredVersion,
      Value<String?>? descriptionJson,
      Value<String?>? descriptionSource,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return DrawingMetadataEntriesCompanion(
      drawingId: drawingId ?? this.drawingId,
      measuredJson: measuredJson ?? this.measuredJson,
      measuredVersion: measuredVersion ?? this.measuredVersion,
      descriptionJson: descriptionJson ?? this.descriptionJson,
      descriptionSource: descriptionSource ?? this.descriptionSource,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (drawingId.present) {
      map['drawing_id'] = Variable<String>(drawingId.value);
    }
    if (measuredJson.present) {
      map['measured_json'] = Variable<String>(measuredJson.value);
    }
    if (measuredVersion.present) {
      map['measured_version'] = Variable<int>(measuredVersion.value);
    }
    if (descriptionJson.present) {
      map['description_json'] = Variable<String>(descriptionJson.value);
    }
    if (descriptionSource.present) {
      map['description_source'] = Variable<String>(descriptionSource.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DrawingMetadataEntriesCompanion(')
          ..write('drawingId: $drawingId, ')
          ..write('measuredJson: $measuredJson, ')
          ..write('measuredVersion: $measuredVersion, ')
          ..write('descriptionJson: $descriptionJson, ')
          ..write('descriptionSource: $descriptionSource, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DrawingAnalysesTable extends DrawingAnalyses
    with TableInfo<$DrawingAnalysesTable, DrawingAnalysisRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DrawingAnalysesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _drawingIdMeta =
      const VerificationMeta('drawingId');
  @override
  late final GeneratedColumn<String> drawingId = GeneratedColumn<String>(
      'drawing_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES drawings (id) ON DELETE CASCADE'));
  static const VerificationMeta _analysedAtMeta =
      const VerificationMeta('analysedAt');
  @override
  late final GeneratedColumn<DateTime> analysedAt = GeneratedColumn<DateTime>(
      'analysed_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
      'model', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _formatVersionMeta =
      const VerificationMeta('formatVersion');
  @override
  late final GeneratedColumn<int> formatVersion = GeneratedColumn<int>(
      'format_version', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _languageMeta =
      const VerificationMeta('language');
  @override
  late final GeneratedColumn<String> language = GeneratedColumn<String>(
      'language', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _resultJsonMeta =
      const VerificationMeta('resultJson');
  @override
  late final GeneratedColumn<String> resultJson = GeneratedColumn<String>(
      'result_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _appliedJsonMeta =
      const VerificationMeta('appliedJson');
  @override
  late final GeneratedColumn<String> appliedJson = GeneratedColumn<String>(
      'applied_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        drawingId,
        analysedAt,
        model,
        formatVersion,
        language,
        resultJson,
        appliedJson
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'drawing_analyses';
  @override
  VerificationContext validateIntegrity(Insertable<DrawingAnalysisRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('drawing_id')) {
      context.handle(_drawingIdMeta,
          drawingId.isAcceptableOrUnknown(data['drawing_id']!, _drawingIdMeta));
    } else if (isInserting) {
      context.missing(_drawingIdMeta);
    }
    if (data.containsKey('analysed_at')) {
      context.handle(
          _analysedAtMeta,
          analysedAt.isAcceptableOrUnknown(
              data['analysed_at']!, _analysedAtMeta));
    } else if (isInserting) {
      context.missing(_analysedAtMeta);
    }
    if (data.containsKey('model')) {
      context.handle(
          _modelMeta, model.isAcceptableOrUnknown(data['model']!, _modelMeta));
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    if (data.containsKey('format_version')) {
      context.handle(
          _formatVersionMeta,
          formatVersion.isAcceptableOrUnknown(
              data['format_version']!, _formatVersionMeta));
    } else if (isInserting) {
      context.missing(_formatVersionMeta);
    }
    if (data.containsKey('language')) {
      context.handle(_languageMeta,
          language.isAcceptableOrUnknown(data['language']!, _languageMeta));
    } else if (isInserting) {
      context.missing(_languageMeta);
    }
    if (data.containsKey('result_json')) {
      context.handle(
          _resultJsonMeta,
          resultJson.isAcceptableOrUnknown(
              data['result_json']!, _resultJsonMeta));
    } else if (isInserting) {
      context.missing(_resultJsonMeta);
    }
    if (data.containsKey('applied_json')) {
      context.handle(
          _appliedJsonMeta,
          appliedJson.isAcceptableOrUnknown(
              data['applied_json']!, _appliedJsonMeta));
    } else if (isInserting) {
      context.missing(_appliedJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {drawingId};
  @override
  DrawingAnalysisRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DrawingAnalysisRow(
      drawingId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}drawing_id'])!,
      analysedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}analysed_at'])!,
      model: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model'])!,
      formatVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}format_version'])!,
      language: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}language'])!,
      resultJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}result_json'])!,
      appliedJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}applied_json'])!,
    );
  }

  @override
  $DrawingAnalysesTable createAlias(String alias) {
    return $DrawingAnalysesTable(attachedDatabase, alias);
  }
}

class DrawingAnalysisRow extends DataClass
    implements Insertable<DrawingAnalysisRow> {
  final String drawingId;
  final DateTime analysedAt;
  final String model;
  final int formatVersion;
  final String language;
  final String resultJson;
  final String appliedJson;
  const DrawingAnalysisRow(
      {required this.drawingId,
      required this.analysedAt,
      required this.model,
      required this.formatVersion,
      required this.language,
      required this.resultJson,
      required this.appliedJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['drawing_id'] = Variable<String>(drawingId);
    map['analysed_at'] = Variable<DateTime>(analysedAt);
    map['model'] = Variable<String>(model);
    map['format_version'] = Variable<int>(formatVersion);
    map['language'] = Variable<String>(language);
    map['result_json'] = Variable<String>(resultJson);
    map['applied_json'] = Variable<String>(appliedJson);
    return map;
  }

  DrawingAnalysesCompanion toCompanion(bool nullToAbsent) {
    return DrawingAnalysesCompanion(
      drawingId: Value(drawingId),
      analysedAt: Value(analysedAt),
      model: Value(model),
      formatVersion: Value(formatVersion),
      language: Value(language),
      resultJson: Value(resultJson),
      appliedJson: Value(appliedJson),
    );
  }

  factory DrawingAnalysisRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DrawingAnalysisRow(
      drawingId: serializer.fromJson<String>(json['drawingId']),
      analysedAt: serializer.fromJson<DateTime>(json['analysedAt']),
      model: serializer.fromJson<String>(json['model']),
      formatVersion: serializer.fromJson<int>(json['formatVersion']),
      language: serializer.fromJson<String>(json['language']),
      resultJson: serializer.fromJson<String>(json['resultJson']),
      appliedJson: serializer.fromJson<String>(json['appliedJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'drawingId': serializer.toJson<String>(drawingId),
      'analysedAt': serializer.toJson<DateTime>(analysedAt),
      'model': serializer.toJson<String>(model),
      'formatVersion': serializer.toJson<int>(formatVersion),
      'language': serializer.toJson<String>(language),
      'resultJson': serializer.toJson<String>(resultJson),
      'appliedJson': serializer.toJson<String>(appliedJson),
    };
  }

  DrawingAnalysisRow copyWith(
          {String? drawingId,
          DateTime? analysedAt,
          String? model,
          int? formatVersion,
          String? language,
          String? resultJson,
          String? appliedJson}) =>
      DrawingAnalysisRow(
        drawingId: drawingId ?? this.drawingId,
        analysedAt: analysedAt ?? this.analysedAt,
        model: model ?? this.model,
        formatVersion: formatVersion ?? this.formatVersion,
        language: language ?? this.language,
        resultJson: resultJson ?? this.resultJson,
        appliedJson: appliedJson ?? this.appliedJson,
      );
  DrawingAnalysisRow copyWithCompanion(DrawingAnalysesCompanion data) {
    return DrawingAnalysisRow(
      drawingId: data.drawingId.present ? data.drawingId.value : this.drawingId,
      analysedAt:
          data.analysedAt.present ? data.analysedAt.value : this.analysedAt,
      model: data.model.present ? data.model.value : this.model,
      formatVersion: data.formatVersion.present
          ? data.formatVersion.value
          : this.formatVersion,
      language: data.language.present ? data.language.value : this.language,
      resultJson:
          data.resultJson.present ? data.resultJson.value : this.resultJson,
      appliedJson:
          data.appliedJson.present ? data.appliedJson.value : this.appliedJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DrawingAnalysisRow(')
          ..write('drawingId: $drawingId, ')
          ..write('analysedAt: $analysedAt, ')
          ..write('model: $model, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('language: $language, ')
          ..write('resultJson: $resultJson, ')
          ..write('appliedJson: $appliedJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(drawingId, analysedAt, model, formatVersion,
      language, resultJson, appliedJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DrawingAnalysisRow &&
          other.drawingId == this.drawingId &&
          other.analysedAt == this.analysedAt &&
          other.model == this.model &&
          other.formatVersion == this.formatVersion &&
          other.language == this.language &&
          other.resultJson == this.resultJson &&
          other.appliedJson == this.appliedJson);
}

class DrawingAnalysesCompanion extends UpdateCompanion<DrawingAnalysisRow> {
  final Value<String> drawingId;
  final Value<DateTime> analysedAt;
  final Value<String> model;
  final Value<int> formatVersion;
  final Value<String> language;
  final Value<String> resultJson;
  final Value<String> appliedJson;
  final Value<int> rowid;
  const DrawingAnalysesCompanion({
    this.drawingId = const Value.absent(),
    this.analysedAt = const Value.absent(),
    this.model = const Value.absent(),
    this.formatVersion = const Value.absent(),
    this.language = const Value.absent(),
    this.resultJson = const Value.absent(),
    this.appliedJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DrawingAnalysesCompanion.insert({
    required String drawingId,
    required DateTime analysedAt,
    required String model,
    required int formatVersion,
    required String language,
    required String resultJson,
    required String appliedJson,
    this.rowid = const Value.absent(),
  })  : drawingId = Value(drawingId),
        analysedAt = Value(analysedAt),
        model = Value(model),
        formatVersion = Value(formatVersion),
        language = Value(language),
        resultJson = Value(resultJson),
        appliedJson = Value(appliedJson);
  static Insertable<DrawingAnalysisRow> custom({
    Expression<String>? drawingId,
    Expression<DateTime>? analysedAt,
    Expression<String>? model,
    Expression<int>? formatVersion,
    Expression<String>? language,
    Expression<String>? resultJson,
    Expression<String>? appliedJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (drawingId != null) 'drawing_id': drawingId,
      if (analysedAt != null) 'analysed_at': analysedAt,
      if (model != null) 'model': model,
      if (formatVersion != null) 'format_version': formatVersion,
      if (language != null) 'language': language,
      if (resultJson != null) 'result_json': resultJson,
      if (appliedJson != null) 'applied_json': appliedJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DrawingAnalysesCompanion copyWith(
      {Value<String>? drawingId,
      Value<DateTime>? analysedAt,
      Value<String>? model,
      Value<int>? formatVersion,
      Value<String>? language,
      Value<String>? resultJson,
      Value<String>? appliedJson,
      Value<int>? rowid}) {
    return DrawingAnalysesCompanion(
      drawingId: drawingId ?? this.drawingId,
      analysedAt: analysedAt ?? this.analysedAt,
      model: model ?? this.model,
      formatVersion: formatVersion ?? this.formatVersion,
      language: language ?? this.language,
      resultJson: resultJson ?? this.resultJson,
      appliedJson: appliedJson ?? this.appliedJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (drawingId.present) {
      map['drawing_id'] = Variable<String>(drawingId.value);
    }
    if (analysedAt.present) {
      map['analysed_at'] = Variable<DateTime>(analysedAt.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (formatVersion.present) {
      map['format_version'] = Variable<int>(formatVersion.value);
    }
    if (language.present) {
      map['language'] = Variable<String>(language.value);
    }
    if (resultJson.present) {
      map['result_json'] = Variable<String>(resultJson.value);
    }
    if (appliedJson.present) {
      map['applied_json'] = Variable<String>(appliedJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DrawingAnalysesCompanion(')
          ..write('drawingId: $drawingId, ')
          ..write('analysedAt: $analysedAt, ')
          ..write('model: $model, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('language: $language, ')
          ..write('resultJson: $resultJson, ')
          ..write('appliedJson: $appliedJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FigurePartAnalysesTable extends FigurePartAnalyses
    with TableInfo<$FigurePartAnalysesTable, FigurePartAnalysisRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FigurePartAnalysesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _figureIdMeta =
      const VerificationMeta('figureId');
  @override
  late final GeneratedColumn<String> figureId = GeneratedColumn<String>(
      'figure_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES figures (id) ON DELETE CASCADE'));
  static const VerificationMeta _analysedAtMeta =
      const VerificationMeta('analysedAt');
  @override
  late final GeneratedColumn<DateTime> analysedAt = GeneratedColumn<DateTime>(
      'analysed_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
      'model', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _formatVersionMeta =
      const VerificationMeta('formatVersion');
  @override
  late final GeneratedColumn<int> formatVersion = GeneratedColumn<int>(
      'format_version', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _languageMeta =
      const VerificationMeta('language');
  @override
  late final GeneratedColumn<String> language = GeneratedColumn<String>(
      'language', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _resultJsonMeta =
      const VerificationMeta('resultJson');
  @override
  late final GeneratedColumn<String> resultJson = GeneratedColumn<String>(
      'result_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _beforeJsonMeta =
      const VerificationMeta('beforeJson');
  @override
  late final GeneratedColumn<String> beforeJson = GeneratedColumn<String>(
      'before_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        figureId,
        analysedAt,
        model,
        formatVersion,
        language,
        resultJson,
        beforeJson
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'figure_part_analyses';
  @override
  VerificationContext validateIntegrity(
      Insertable<FigurePartAnalysisRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('figure_id')) {
      context.handle(_figureIdMeta,
          figureId.isAcceptableOrUnknown(data['figure_id']!, _figureIdMeta));
    } else if (isInserting) {
      context.missing(_figureIdMeta);
    }
    if (data.containsKey('analysed_at')) {
      context.handle(
          _analysedAtMeta,
          analysedAt.isAcceptableOrUnknown(
              data['analysed_at']!, _analysedAtMeta));
    } else if (isInserting) {
      context.missing(_analysedAtMeta);
    }
    if (data.containsKey('model')) {
      context.handle(
          _modelMeta, model.isAcceptableOrUnknown(data['model']!, _modelMeta));
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    if (data.containsKey('format_version')) {
      context.handle(
          _formatVersionMeta,
          formatVersion.isAcceptableOrUnknown(
              data['format_version']!, _formatVersionMeta));
    } else if (isInserting) {
      context.missing(_formatVersionMeta);
    }
    if (data.containsKey('language')) {
      context.handle(_languageMeta,
          language.isAcceptableOrUnknown(data['language']!, _languageMeta));
    } else if (isInserting) {
      context.missing(_languageMeta);
    }
    if (data.containsKey('result_json')) {
      context.handle(
          _resultJsonMeta,
          resultJson.isAcceptableOrUnknown(
              data['result_json']!, _resultJsonMeta));
    } else if (isInserting) {
      context.missing(_resultJsonMeta);
    }
    if (data.containsKey('before_json')) {
      context.handle(
          _beforeJsonMeta,
          beforeJson.isAcceptableOrUnknown(
              data['before_json']!, _beforeJsonMeta));
    } else if (isInserting) {
      context.missing(_beforeJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {figureId};
  @override
  FigurePartAnalysisRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FigurePartAnalysisRow(
      figureId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}figure_id'])!,
      analysedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}analysed_at'])!,
      model: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model'])!,
      formatVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}format_version'])!,
      language: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}language'])!,
      resultJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}result_json'])!,
      beforeJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}before_json'])!,
    );
  }

  @override
  $FigurePartAnalysesTable createAlias(String alias) {
    return $FigurePartAnalysesTable(attachedDatabase, alias);
  }
}

class FigurePartAnalysisRow extends DataClass
    implements Insertable<FigurePartAnalysisRow> {
  final String figureId;
  final DateTime analysedAt;
  final String model;
  final int formatVersion;
  final String language;
  final String resultJson;
  final String beforeJson;
  const FigurePartAnalysisRow(
      {required this.figureId,
      required this.analysedAt,
      required this.model,
      required this.formatVersion,
      required this.language,
      required this.resultJson,
      required this.beforeJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['figure_id'] = Variable<String>(figureId);
    map['analysed_at'] = Variable<DateTime>(analysedAt);
    map['model'] = Variable<String>(model);
    map['format_version'] = Variable<int>(formatVersion);
    map['language'] = Variable<String>(language);
    map['result_json'] = Variable<String>(resultJson);
    map['before_json'] = Variable<String>(beforeJson);
    return map;
  }

  FigurePartAnalysesCompanion toCompanion(bool nullToAbsent) {
    return FigurePartAnalysesCompanion(
      figureId: Value(figureId),
      analysedAt: Value(analysedAt),
      model: Value(model),
      formatVersion: Value(formatVersion),
      language: Value(language),
      resultJson: Value(resultJson),
      beforeJson: Value(beforeJson),
    );
  }

  factory FigurePartAnalysisRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FigurePartAnalysisRow(
      figureId: serializer.fromJson<String>(json['figureId']),
      analysedAt: serializer.fromJson<DateTime>(json['analysedAt']),
      model: serializer.fromJson<String>(json['model']),
      formatVersion: serializer.fromJson<int>(json['formatVersion']),
      language: serializer.fromJson<String>(json['language']),
      resultJson: serializer.fromJson<String>(json['resultJson']),
      beforeJson: serializer.fromJson<String>(json['beforeJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'figureId': serializer.toJson<String>(figureId),
      'analysedAt': serializer.toJson<DateTime>(analysedAt),
      'model': serializer.toJson<String>(model),
      'formatVersion': serializer.toJson<int>(formatVersion),
      'language': serializer.toJson<String>(language),
      'resultJson': serializer.toJson<String>(resultJson),
      'beforeJson': serializer.toJson<String>(beforeJson),
    };
  }

  FigurePartAnalysisRow copyWith(
          {String? figureId,
          DateTime? analysedAt,
          String? model,
          int? formatVersion,
          String? language,
          String? resultJson,
          String? beforeJson}) =>
      FigurePartAnalysisRow(
        figureId: figureId ?? this.figureId,
        analysedAt: analysedAt ?? this.analysedAt,
        model: model ?? this.model,
        formatVersion: formatVersion ?? this.formatVersion,
        language: language ?? this.language,
        resultJson: resultJson ?? this.resultJson,
        beforeJson: beforeJson ?? this.beforeJson,
      );
  FigurePartAnalysisRow copyWithCompanion(FigurePartAnalysesCompanion data) {
    return FigurePartAnalysisRow(
      figureId: data.figureId.present ? data.figureId.value : this.figureId,
      analysedAt:
          data.analysedAt.present ? data.analysedAt.value : this.analysedAt,
      model: data.model.present ? data.model.value : this.model,
      formatVersion: data.formatVersion.present
          ? data.formatVersion.value
          : this.formatVersion,
      language: data.language.present ? data.language.value : this.language,
      resultJson:
          data.resultJson.present ? data.resultJson.value : this.resultJson,
      beforeJson:
          data.beforeJson.present ? data.beforeJson.value : this.beforeJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FigurePartAnalysisRow(')
          ..write('figureId: $figureId, ')
          ..write('analysedAt: $analysedAt, ')
          ..write('model: $model, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('language: $language, ')
          ..write('resultJson: $resultJson, ')
          ..write('beforeJson: $beforeJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(figureId, analysedAt, model, formatVersion,
      language, resultJson, beforeJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FigurePartAnalysisRow &&
          other.figureId == this.figureId &&
          other.analysedAt == this.analysedAt &&
          other.model == this.model &&
          other.formatVersion == this.formatVersion &&
          other.language == this.language &&
          other.resultJson == this.resultJson &&
          other.beforeJson == this.beforeJson);
}

class FigurePartAnalysesCompanion
    extends UpdateCompanion<FigurePartAnalysisRow> {
  final Value<String> figureId;
  final Value<DateTime> analysedAt;
  final Value<String> model;
  final Value<int> formatVersion;
  final Value<String> language;
  final Value<String> resultJson;
  final Value<String> beforeJson;
  final Value<int> rowid;
  const FigurePartAnalysesCompanion({
    this.figureId = const Value.absent(),
    this.analysedAt = const Value.absent(),
    this.model = const Value.absent(),
    this.formatVersion = const Value.absent(),
    this.language = const Value.absent(),
    this.resultJson = const Value.absent(),
    this.beforeJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FigurePartAnalysesCompanion.insert({
    required String figureId,
    required DateTime analysedAt,
    required String model,
    required int formatVersion,
    required String language,
    required String resultJson,
    required String beforeJson,
    this.rowid = const Value.absent(),
  })  : figureId = Value(figureId),
        analysedAt = Value(analysedAt),
        model = Value(model),
        formatVersion = Value(formatVersion),
        language = Value(language),
        resultJson = Value(resultJson),
        beforeJson = Value(beforeJson);
  static Insertable<FigurePartAnalysisRow> custom({
    Expression<String>? figureId,
    Expression<DateTime>? analysedAt,
    Expression<String>? model,
    Expression<int>? formatVersion,
    Expression<String>? language,
    Expression<String>? resultJson,
    Expression<String>? beforeJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (figureId != null) 'figure_id': figureId,
      if (analysedAt != null) 'analysed_at': analysedAt,
      if (model != null) 'model': model,
      if (formatVersion != null) 'format_version': formatVersion,
      if (language != null) 'language': language,
      if (resultJson != null) 'result_json': resultJson,
      if (beforeJson != null) 'before_json': beforeJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FigurePartAnalysesCompanion copyWith(
      {Value<String>? figureId,
      Value<DateTime>? analysedAt,
      Value<String>? model,
      Value<int>? formatVersion,
      Value<String>? language,
      Value<String>? resultJson,
      Value<String>? beforeJson,
      Value<int>? rowid}) {
    return FigurePartAnalysesCompanion(
      figureId: figureId ?? this.figureId,
      analysedAt: analysedAt ?? this.analysedAt,
      model: model ?? this.model,
      formatVersion: formatVersion ?? this.formatVersion,
      language: language ?? this.language,
      resultJson: resultJson ?? this.resultJson,
      beforeJson: beforeJson ?? this.beforeJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (figureId.present) {
      map['figure_id'] = Variable<String>(figureId.value);
    }
    if (analysedAt.present) {
      map['analysed_at'] = Variable<DateTime>(analysedAt.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (formatVersion.present) {
      map['format_version'] = Variable<int>(formatVersion.value);
    }
    if (language.present) {
      map['language'] = Variable<String>(language.value);
    }
    if (resultJson.present) {
      map['result_json'] = Variable<String>(resultJson.value);
    }
    if (beforeJson.present) {
      map['before_json'] = Variable<String>(beforeJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FigurePartAnalysesCompanion(')
          ..write('figureId: $figureId, ')
          ..write('analysedAt: $analysedAt, ')
          ..write('model: $model, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('language: $language, ')
          ..write('resultJson: $resultJson, ')
          ..write('beforeJson: $beforeJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FigureAssessmentsTable extends FigureAssessments
    with TableInfo<$FigureAssessmentsTable, FigureAssessmentRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FigureAssessmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _figureIdMeta =
      const VerificationMeta('figureId');
  @override
  late final GeneratedColumn<String> figureId = GeneratedColumn<String>(
      'figure_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES figures (id) ON DELETE CASCADE'));
  static const VerificationMeta _assessedAtMeta =
      const VerificationMeta('assessedAt');
  @override
  late final GeneratedColumn<DateTime> assessedAt = GeneratedColumn<DateTime>(
      'assessed_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
      'model', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _formatVersionMeta =
      const VerificationMeta('formatVersion');
  @override
  late final GeneratedColumn<int> formatVersion = GeneratedColumn<int>(
      'format_version', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _languageMeta =
      const VerificationMeta('language');
  @override
  late final GeneratedColumn<String> language = GeneratedColumn<String>(
      'language', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _resultJsonMeta =
      const VerificationMeta('resultJson');
  @override
  late final GeneratedColumn<String> resultJson = GeneratedColumn<String>(
      'result_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _appliedJsonMeta =
      const VerificationMeta('appliedJson');
  @override
  late final GeneratedColumn<String> appliedJson = GeneratedColumn<String>(
      'applied_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        figureId,
        assessedAt,
        model,
        formatVersion,
        language,
        resultJson,
        appliedJson
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'figure_assessments';
  @override
  VerificationContext validateIntegrity(
      Insertable<FigureAssessmentRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('figure_id')) {
      context.handle(_figureIdMeta,
          figureId.isAcceptableOrUnknown(data['figure_id']!, _figureIdMeta));
    } else if (isInserting) {
      context.missing(_figureIdMeta);
    }
    if (data.containsKey('assessed_at')) {
      context.handle(
          _assessedAtMeta,
          assessedAt.isAcceptableOrUnknown(
              data['assessed_at']!, _assessedAtMeta));
    } else if (isInserting) {
      context.missing(_assessedAtMeta);
    }
    if (data.containsKey('model')) {
      context.handle(
          _modelMeta, model.isAcceptableOrUnknown(data['model']!, _modelMeta));
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    if (data.containsKey('format_version')) {
      context.handle(
          _formatVersionMeta,
          formatVersion.isAcceptableOrUnknown(
              data['format_version']!, _formatVersionMeta));
    } else if (isInserting) {
      context.missing(_formatVersionMeta);
    }
    if (data.containsKey('language')) {
      context.handle(_languageMeta,
          language.isAcceptableOrUnknown(data['language']!, _languageMeta));
    } else if (isInserting) {
      context.missing(_languageMeta);
    }
    if (data.containsKey('result_json')) {
      context.handle(
          _resultJsonMeta,
          resultJson.isAcceptableOrUnknown(
              data['result_json']!, _resultJsonMeta));
    } else if (isInserting) {
      context.missing(_resultJsonMeta);
    }
    if (data.containsKey('applied_json')) {
      context.handle(
          _appliedJsonMeta,
          appliedJson.isAcceptableOrUnknown(
              data['applied_json']!, _appliedJsonMeta));
    } else if (isInserting) {
      context.missing(_appliedJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {figureId};
  @override
  FigureAssessmentRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FigureAssessmentRow(
      figureId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}figure_id'])!,
      assessedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}assessed_at'])!,
      model: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model'])!,
      formatVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}format_version'])!,
      language: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}language'])!,
      resultJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}result_json'])!,
      appliedJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}applied_json'])!,
    );
  }

  @override
  $FigureAssessmentsTable createAlias(String alias) {
    return $FigureAssessmentsTable(attachedDatabase, alias);
  }
}

class FigureAssessmentRow extends DataClass
    implements Insertable<FigureAssessmentRow> {
  final String figureId;
  final DateTime assessedAt;
  final String model;
  final int formatVersion;
  final String language;
  final String resultJson;
  final String appliedJson;
  const FigureAssessmentRow(
      {required this.figureId,
      required this.assessedAt,
      required this.model,
      required this.formatVersion,
      required this.language,
      required this.resultJson,
      required this.appliedJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['figure_id'] = Variable<String>(figureId);
    map['assessed_at'] = Variable<DateTime>(assessedAt);
    map['model'] = Variable<String>(model);
    map['format_version'] = Variable<int>(formatVersion);
    map['language'] = Variable<String>(language);
    map['result_json'] = Variable<String>(resultJson);
    map['applied_json'] = Variable<String>(appliedJson);
    return map;
  }

  FigureAssessmentsCompanion toCompanion(bool nullToAbsent) {
    return FigureAssessmentsCompanion(
      figureId: Value(figureId),
      assessedAt: Value(assessedAt),
      model: Value(model),
      formatVersion: Value(formatVersion),
      language: Value(language),
      resultJson: Value(resultJson),
      appliedJson: Value(appliedJson),
    );
  }

  factory FigureAssessmentRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FigureAssessmentRow(
      figureId: serializer.fromJson<String>(json['figureId']),
      assessedAt: serializer.fromJson<DateTime>(json['assessedAt']),
      model: serializer.fromJson<String>(json['model']),
      formatVersion: serializer.fromJson<int>(json['formatVersion']),
      language: serializer.fromJson<String>(json['language']),
      resultJson: serializer.fromJson<String>(json['resultJson']),
      appliedJson: serializer.fromJson<String>(json['appliedJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'figureId': serializer.toJson<String>(figureId),
      'assessedAt': serializer.toJson<DateTime>(assessedAt),
      'model': serializer.toJson<String>(model),
      'formatVersion': serializer.toJson<int>(formatVersion),
      'language': serializer.toJson<String>(language),
      'resultJson': serializer.toJson<String>(resultJson),
      'appliedJson': serializer.toJson<String>(appliedJson),
    };
  }

  FigureAssessmentRow copyWith(
          {String? figureId,
          DateTime? assessedAt,
          String? model,
          int? formatVersion,
          String? language,
          String? resultJson,
          String? appliedJson}) =>
      FigureAssessmentRow(
        figureId: figureId ?? this.figureId,
        assessedAt: assessedAt ?? this.assessedAt,
        model: model ?? this.model,
        formatVersion: formatVersion ?? this.formatVersion,
        language: language ?? this.language,
        resultJson: resultJson ?? this.resultJson,
        appliedJson: appliedJson ?? this.appliedJson,
      );
  FigureAssessmentRow copyWithCompanion(FigureAssessmentsCompanion data) {
    return FigureAssessmentRow(
      figureId: data.figureId.present ? data.figureId.value : this.figureId,
      assessedAt:
          data.assessedAt.present ? data.assessedAt.value : this.assessedAt,
      model: data.model.present ? data.model.value : this.model,
      formatVersion: data.formatVersion.present
          ? data.formatVersion.value
          : this.formatVersion,
      language: data.language.present ? data.language.value : this.language,
      resultJson:
          data.resultJson.present ? data.resultJson.value : this.resultJson,
      appliedJson:
          data.appliedJson.present ? data.appliedJson.value : this.appliedJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FigureAssessmentRow(')
          ..write('figureId: $figureId, ')
          ..write('assessedAt: $assessedAt, ')
          ..write('model: $model, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('language: $language, ')
          ..write('resultJson: $resultJson, ')
          ..write('appliedJson: $appliedJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(figureId, assessedAt, model, formatVersion,
      language, resultJson, appliedJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FigureAssessmentRow &&
          other.figureId == this.figureId &&
          other.assessedAt == this.assessedAt &&
          other.model == this.model &&
          other.formatVersion == this.formatVersion &&
          other.language == this.language &&
          other.resultJson == this.resultJson &&
          other.appliedJson == this.appliedJson);
}

class FigureAssessmentsCompanion extends UpdateCompanion<FigureAssessmentRow> {
  final Value<String> figureId;
  final Value<DateTime> assessedAt;
  final Value<String> model;
  final Value<int> formatVersion;
  final Value<String> language;
  final Value<String> resultJson;
  final Value<String> appliedJson;
  final Value<int> rowid;
  const FigureAssessmentsCompanion({
    this.figureId = const Value.absent(),
    this.assessedAt = const Value.absent(),
    this.model = const Value.absent(),
    this.formatVersion = const Value.absent(),
    this.language = const Value.absent(),
    this.resultJson = const Value.absent(),
    this.appliedJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FigureAssessmentsCompanion.insert({
    required String figureId,
    required DateTime assessedAt,
    required String model,
    required int formatVersion,
    required String language,
    required String resultJson,
    required String appliedJson,
    this.rowid = const Value.absent(),
  })  : figureId = Value(figureId),
        assessedAt = Value(assessedAt),
        model = Value(model),
        formatVersion = Value(formatVersion),
        language = Value(language),
        resultJson = Value(resultJson),
        appliedJson = Value(appliedJson);
  static Insertable<FigureAssessmentRow> custom({
    Expression<String>? figureId,
    Expression<DateTime>? assessedAt,
    Expression<String>? model,
    Expression<int>? formatVersion,
    Expression<String>? language,
    Expression<String>? resultJson,
    Expression<String>? appliedJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (figureId != null) 'figure_id': figureId,
      if (assessedAt != null) 'assessed_at': assessedAt,
      if (model != null) 'model': model,
      if (formatVersion != null) 'format_version': formatVersion,
      if (language != null) 'language': language,
      if (resultJson != null) 'result_json': resultJson,
      if (appliedJson != null) 'applied_json': appliedJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FigureAssessmentsCompanion copyWith(
      {Value<String>? figureId,
      Value<DateTime>? assessedAt,
      Value<String>? model,
      Value<int>? formatVersion,
      Value<String>? language,
      Value<String>? resultJson,
      Value<String>? appliedJson,
      Value<int>? rowid}) {
    return FigureAssessmentsCompanion(
      figureId: figureId ?? this.figureId,
      assessedAt: assessedAt ?? this.assessedAt,
      model: model ?? this.model,
      formatVersion: formatVersion ?? this.formatVersion,
      language: language ?? this.language,
      resultJson: resultJson ?? this.resultJson,
      appliedJson: appliedJson ?? this.appliedJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (figureId.present) {
      map['figure_id'] = Variable<String>(figureId.value);
    }
    if (assessedAt.present) {
      map['assessed_at'] = Variable<DateTime>(assessedAt.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (formatVersion.present) {
      map['format_version'] = Variable<int>(formatVersion.value);
    }
    if (language.present) {
      map['language'] = Variable<String>(language.value);
    }
    if (resultJson.present) {
      map['result_json'] = Variable<String>(resultJson.value);
    }
    if (appliedJson.present) {
      map['applied_json'] = Variable<String>(appliedJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FigureAssessmentsCompanion(')
          ..write('figureId: $figureId, ')
          ..write('assessedAt: $assessedAt, ')
          ..write('model: $model, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('language: $language, ')
          ..write('resultJson: $resultJson, ')
          ..write('appliedJson: $appliedJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$DrawingsDatabase extends GeneratedDatabase {
  _$DrawingsDatabase(QueryExecutor e) : super(e);
  $DrawingsDatabaseManager get managers => $DrawingsDatabaseManager(this);
  late final $DrawingsTable drawings = $DrawingsTable(this);
  late final $FiguresTable figures = $FiguresTable(this);
  late final $BackdropsTable backdrops = $BackdropsTable(this);
  late final $FigureTagsTable figureTags = $FigureTagsTable(this);
  late final $BackdropTagsTable backdropTags = $BackdropTagsTable(this);
  late final $FigureMetadataEntriesTable figureMetadataEntries =
      $FigureMetadataEntriesTable(this);
  late final $DrawingMetadataEntriesTable drawingMetadataEntries =
      $DrawingMetadataEntriesTable(this);
  late final $DrawingAnalysesTable drawingAnalyses =
      $DrawingAnalysesTable(this);
  late final $FigurePartAnalysesTable figurePartAnalyses =
      $FigurePartAnalysesTable(this);
  late final $FigureAssessmentsTable figureAssessments =
      $FigureAssessmentsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        drawings,
        figures,
        backdrops,
        figureTags,
        backdropTags,
        figureMetadataEntries,
        drawingMetadataEntries,
        drawingAnalyses,
        figurePartAnalyses,
        figureAssessments
      ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules(
        [
          WritePropagation(
            on: TableUpdateQuery.onTableName('drawings',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('drawings', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('drawings',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('figures', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('drawings',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('backdrops', kind: UpdateKind.update),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('drawings',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('backdrops', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('figures',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('figure_tags', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('backdrops',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('backdrop_tags', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('figures',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('figure_metadata', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('drawings',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('drawing_metadata', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('drawings',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('drawing_analyses', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('figures',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('figure_part_analyses', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('figures',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('figure_assessments', kind: UpdateKind.delete),
            ],
          ),
        ],
      );
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$DrawingsTableCreateCompanionBuilder = DrawingsCompanion Function({
  required String id,
  required int widthPx,
  required int heightPx,
  required String origin,
  Value<String?> sourceId,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$DrawingsTableUpdateCompanionBuilder = DrawingsCompanion Function({
  Value<String> id,
  Value<int> widthPx,
  Value<int> heightPx,
  Value<String> origin,
  Value<String?> sourceId,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$DrawingsTableReferences
    extends BaseReferences<_$DrawingsDatabase, $DrawingsTable, DrawingRow> {
  $$DrawingsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DrawingsTable _sourceIdTable(_$DrawingsDatabase db) =>
      db.drawings.createAlias('drawings__source_id__drawings__id');

  $$DrawingsTableProcessedTableManager? get sourceId {
    final $_column = $_itemColumn<String>('source_id');
    if ($_column == null) return null;
    final manager = $$DrawingsTableTableManager($_db, $_db.drawings)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourceIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$FiguresTable, List<FigureRow>> _figuresRefsTable(
          _$DrawingsDatabase db) =>
      MultiTypedResultKey.fromTable(db.figures,
          aliasName: 'drawings__id__figures__drawing_id');

  $$FiguresTableProcessedTableManager get figuresRefs {
    final manager = $$FiguresTableTableManager($_db, $_db.figures)
        .filter((f) => f.drawingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_figuresRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$BackdropsTable, List<BackdropRow>>
      _flatOfBackdropsTable(_$DrawingsDatabase db) =>
          MultiTypedResultKey.fromTable(db.backdrops,
              aliasName: 'drawings__id__backdrops__flat_drawing_id');

  $$BackdropsTableProcessedTableManager get flatOfBackdrops {
    final manager = $$BackdropsTableTableManager($_db, $_db.backdrops).filter(
        (f) => f.flatDrawingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_flatOfBackdropsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$BackdropsTable, List<BackdropRow>>
      _basedBackdropsTable(_$DrawingsDatabase db) =>
          MultiTypedResultKey.fromTable(db.backdrops,
              aliasName: 'drawings__id__backdrops__source_drawing_id');

  $$BackdropsTableProcessedTableManager get basedBackdrops {
    final manager = $$BackdropsTableTableManager($_db, $_db.backdrops).filter(
        (f) => f.sourceDrawingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_basedBackdropsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$DrawingMetadataEntriesTable,
      List<DrawingMetadataRow>> _drawingMetadataEntriesRefsTable(
          _$DrawingsDatabase db) =>
      MultiTypedResultKey.fromTable(db.drawingMetadataEntries,
          aliasName: 'drawings__id__drawing_metadata__drawing_id');

  $$DrawingMetadataEntriesTableProcessedTableManager
      get drawingMetadataEntriesRefs {
    final manager = $$DrawingMetadataEntriesTableTableManager(
            $_db, $_db.drawingMetadataEntries)
        .filter((f) => f.drawingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_drawingMetadataEntriesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$DrawingAnalysesTable, List<DrawingAnalysisRow>>
      _drawingAnalysesRefsTable(_$DrawingsDatabase db) =>
          MultiTypedResultKey.fromTable(db.drawingAnalyses,
              aliasName: 'drawings__id__drawing_analyses__drawing_id');

  $$DrawingAnalysesTableProcessedTableManager get drawingAnalysesRefs {
    final manager = $$DrawingAnalysesTableTableManager(
            $_db, $_db.drawingAnalyses)
        .filter((f) => f.drawingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_drawingAnalysesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$DrawingsTableFilterComposer
    extends Composer<_$DrawingsDatabase, $DrawingsTable> {
  $$DrawingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get widthPx => $composableBuilder(
      column: $table.widthPx, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get heightPx => $composableBuilder(
      column: $table.heightPx, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get origin => $composableBuilder(
      column: $table.origin, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  $$DrawingsTableFilterComposer get sourceId {
    final $$DrawingsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableFilterComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> figuresRefs(
      Expression<bool> Function($$FiguresTableFilterComposer f) f) {
    final $$FiguresTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.drawingId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableFilterComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> flatOfBackdrops(
      Expression<bool> Function($$BackdropsTableFilterComposer f) f) {
    final $$BackdropsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.backdrops,
        getReferencedColumn: (t) => t.flatDrawingId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BackdropsTableFilterComposer(
              $db: $db,
              $table: $db.backdrops,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> basedBackdrops(
      Expression<bool> Function($$BackdropsTableFilterComposer f) f) {
    final $$BackdropsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.backdrops,
        getReferencedColumn: (t) => t.sourceDrawingId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BackdropsTableFilterComposer(
              $db: $db,
              $table: $db.backdrops,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> drawingMetadataEntriesRefs(
      Expression<bool> Function($$DrawingMetadataEntriesTableFilterComposer f)
          f) {
    final $$DrawingMetadataEntriesTableFilterComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.drawingMetadataEntries,
            getReferencedColumn: (t) => t.drawingId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$DrawingMetadataEntriesTableFilterComposer(
                  $db: $db,
                  $table: $db.drawingMetadataEntries,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }

  Expression<bool> drawingAnalysesRefs(
      Expression<bool> Function($$DrawingAnalysesTableFilterComposer f) f) {
    final $$DrawingAnalysesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.drawingAnalyses,
        getReferencedColumn: (t) => t.drawingId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingAnalysesTableFilterComposer(
              $db: $db,
              $table: $db.drawingAnalyses,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$DrawingsTableOrderingComposer
    extends Composer<_$DrawingsDatabase, $DrawingsTable> {
  $$DrawingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get widthPx => $composableBuilder(
      column: $table.widthPx, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get heightPx => $composableBuilder(
      column: $table.heightPx, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get origin => $composableBuilder(
      column: $table.origin, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  $$DrawingsTableOrderingComposer get sourceId {
    final $$DrawingsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableOrderingComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$DrawingsTableAnnotationComposer
    extends Composer<_$DrawingsDatabase, $DrawingsTable> {
  $$DrawingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get widthPx =>
      $composableBuilder(column: $table.widthPx, builder: (column) => column);

  GeneratedColumn<int> get heightPx =>
      $composableBuilder(column: $table.heightPx, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$DrawingsTableAnnotationComposer get sourceId {
    final $$DrawingsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableAnnotationComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> figuresRefs<T extends Object>(
      Expression<T> Function($$FiguresTableAnnotationComposer a) f) {
    final $$FiguresTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.drawingId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableAnnotationComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> flatOfBackdrops<T extends Object>(
      Expression<T> Function($$BackdropsTableAnnotationComposer a) f) {
    final $$BackdropsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.backdrops,
        getReferencedColumn: (t) => t.flatDrawingId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BackdropsTableAnnotationComposer(
              $db: $db,
              $table: $db.backdrops,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> basedBackdrops<T extends Object>(
      Expression<T> Function($$BackdropsTableAnnotationComposer a) f) {
    final $$BackdropsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.backdrops,
        getReferencedColumn: (t) => t.sourceDrawingId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BackdropsTableAnnotationComposer(
              $db: $db,
              $table: $db.backdrops,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> drawingMetadataEntriesRefs<T extends Object>(
      Expression<T> Function($$DrawingMetadataEntriesTableAnnotationComposer a)
          f) {
    final $$DrawingMetadataEntriesTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.drawingMetadataEntries,
            getReferencedColumn: (t) => t.drawingId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$DrawingMetadataEntriesTableAnnotationComposer(
                  $db: $db,
                  $table: $db.drawingMetadataEntries,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }

  Expression<T> drawingAnalysesRefs<T extends Object>(
      Expression<T> Function($$DrawingAnalysesTableAnnotationComposer a) f) {
    final $$DrawingAnalysesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.drawingAnalyses,
        getReferencedColumn: (t) => t.drawingId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingAnalysesTableAnnotationComposer(
              $db: $db,
              $table: $db.drawingAnalyses,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$DrawingsTableTableManager extends RootTableManager<
    _$DrawingsDatabase,
    $DrawingsTable,
    DrawingRow,
    $$DrawingsTableFilterComposer,
    $$DrawingsTableOrderingComposer,
    $$DrawingsTableAnnotationComposer,
    $$DrawingsTableCreateCompanionBuilder,
    $$DrawingsTableUpdateCompanionBuilder,
    (DrawingRow, $$DrawingsTableReferences),
    DrawingRow,
    PrefetchHooks Function(
        {bool sourceId,
        bool figuresRefs,
        bool flatOfBackdrops,
        bool basedBackdrops,
        bool drawingMetadataEntriesRefs,
        bool drawingAnalysesRefs})> {
  $$DrawingsTableTableManager(_$DrawingsDatabase db, $DrawingsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DrawingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DrawingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DrawingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<int> widthPx = const Value.absent(),
            Value<int> heightPx = const Value.absent(),
            Value<String> origin = const Value.absent(),
            Value<String?> sourceId = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              DrawingsCompanion(
            id: id,
            widthPx: widthPx,
            heightPx: heightPx,
            origin: origin,
            sourceId: sourceId,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required int widthPx,
            required int heightPx,
            required String origin,
            Value<String?> sourceId = const Value.absent(),
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              DrawingsCompanion.insert(
            id: id,
            widthPx: widthPx,
            heightPx: heightPx,
            origin: origin,
            sourceId: sourceId,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$DrawingsTable, DrawingRow>(table),
                    $$DrawingsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {sourceId = false,
              figuresRefs = false,
              flatOfBackdrops = false,
              basedBackdrops = false,
              drawingMetadataEntriesRefs = false,
              drawingAnalysesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (figuresRefs) db.figures,
                if (flatOfBackdrops) db.backdrops,
                if (basedBackdrops) db.backdrops,
                if (drawingMetadataEntriesRefs) db.drawingMetadataEntries,
                if (drawingAnalysesRefs) db.drawingAnalyses
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (sourceId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sourceId,
                    referencedTable:
                        $$DrawingsTableReferences._sourceIdTable(db),
                    referencedColumn:
                        $$DrawingsTableReferences._sourceIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (figuresRefs)
                    await $_getPrefetchedDataByColumns<DrawingRow,
                            $DrawingsTable, FigureRow, $FiguresTable>(
                        currentTable: table,
                        referencedTable:
                            $$DrawingsTableReferences._figuresRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$DrawingsTableReferences(db, table, p0)
                                .figuresRefs,
                        currentColumn: 'id',
                        referencedColumn: 'drawing_id',
                        typedResults: items),
                  if (flatOfBackdrops)
                    await $_getPrefetchedDataByColumns<DrawingRow,
                            $DrawingsTable, BackdropRow, $BackdropsTable>(
                        currentTable: table,
                        referencedTable:
                            $$DrawingsTableReferences._flatOfBackdropsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$DrawingsTableReferences(db, table, p0)
                                .flatOfBackdrops,
                        currentColumn: 'id',
                        referencedColumn: 'flat_drawing_id',
                        typedResults: items),
                  if (basedBackdrops)
                    await $_getPrefetchedDataByColumns<DrawingRow,
                            $DrawingsTable, BackdropRow, $BackdropsTable>(
                        currentTable: table,
                        referencedTable:
                            $$DrawingsTableReferences._basedBackdropsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$DrawingsTableReferences(db, table, p0)
                                .basedBackdrops,
                        currentColumn: 'id',
                        referencedColumn: 'source_drawing_id',
                        typedResults: items),
                  if (drawingMetadataEntriesRefs)
                    await $_getPrefetchedDataByColumns<
                            DrawingRow,
                            $DrawingsTable,
                            DrawingMetadataRow,
                            $DrawingMetadataEntriesTable>(
                        currentTable: table,
                        referencedTable: $$DrawingsTableReferences
                            ._drawingMetadataEntriesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$DrawingsTableReferences(db, table, p0)
                                .drawingMetadataEntriesRefs,
                        currentColumn: 'id',
                        referencedColumn: 'drawing_id',
                        typedResults: items),
                  if (drawingAnalysesRefs)
                    await $_getPrefetchedDataByColumns<
                            DrawingRow,
                            $DrawingsTable,
                            DrawingAnalysisRow,
                            $DrawingAnalysesTable>(
                        currentTable: table,
                        referencedTable: $$DrawingsTableReferences
                            ._drawingAnalysesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$DrawingsTableReferences(db, table, p0)
                                .drawingAnalysesRefs,
                        currentColumn: 'id',
                        referencedColumn: 'drawing_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$DrawingsTableProcessedTableManager = ProcessedTableManager<
    _$DrawingsDatabase,
    $DrawingsTable,
    DrawingRow,
    $$DrawingsTableFilterComposer,
    $$DrawingsTableOrderingComposer,
    $$DrawingsTableAnnotationComposer,
    $$DrawingsTableCreateCompanionBuilder,
    $$DrawingsTableUpdateCompanionBuilder,
    (DrawingRow, $$DrawingsTableReferences),
    DrawingRow,
    PrefetchHooks Function(
        {bool sourceId,
        bool figuresRefs,
        bool flatOfBackdrops,
        bool basedBackdrops,
        bool drawingMetadataEntriesRefs,
        bool drawingAnalysesRefs})>;
typedef $$FiguresTableCreateCompanionBuilder = FiguresCompanion Function({
  required String id,
  required String drawingId,
  required String defaultRole,
  Value<String?> name,
  required bool makesSounds,
  required String view,
  Value<int?> headingDeg,
  required int boxX,
  required int boxY,
  required int boxW,
  required int boxH,
  required DateTime createdAt,
  Value<String?> plate,
  Value<String?> plateRemovedJson,
  Value<String> familyEdited,
  Value<bool> foundByAi,
  required int saveOrder,
  Value<int> rowid,
});
typedef $$FiguresTableUpdateCompanionBuilder = FiguresCompanion Function({
  Value<String> id,
  Value<String> drawingId,
  Value<String> defaultRole,
  Value<String?> name,
  Value<bool> makesSounds,
  Value<String> view,
  Value<int?> headingDeg,
  Value<int> boxX,
  Value<int> boxY,
  Value<int> boxW,
  Value<int> boxH,
  Value<DateTime> createdAt,
  Value<String?> plate,
  Value<String?> plateRemovedJson,
  Value<String> familyEdited,
  Value<bool> foundByAi,
  Value<int> saveOrder,
  Value<int> rowid,
});

final class $$FiguresTableReferences
    extends BaseReferences<_$DrawingsDatabase, $FiguresTable, FigureRow> {
  $$FiguresTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DrawingsTable _drawingIdTable(_$DrawingsDatabase db) =>
      db.drawings.createAlias('figures__drawing_id__drawings__id');

  $$DrawingsTableProcessedTableManager get drawingId {
    final $_column = $_itemColumn<String>('drawing_id')!;

    final manager = $$DrawingsTableTableManager($_db, $_db.drawings)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_drawingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$FigureTagsTable, List<FigureTagRow>>
      _figureTagsRefsTable(_$DrawingsDatabase db) =>
          MultiTypedResultKey.fromTable(db.figureTags,
              aliasName: 'figures__id__figure_tags__figure_id');

  $$FigureTagsTableProcessedTableManager get figureTagsRefs {
    final manager = $$FigureTagsTableTableManager($_db, $_db.figureTags)
        .filter((f) => f.figureId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_figureTagsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$FigureMetadataEntriesTable,
      List<FigureMetadataRow>> _figureMetadataEntriesRefsTable(
          _$DrawingsDatabase db) =>
      MultiTypedResultKey.fromTable(db.figureMetadataEntries,
          aliasName: 'figures__id__figure_metadata__figure_id');

  $$FigureMetadataEntriesTableProcessedTableManager
      get figureMetadataEntriesRefs {
    final manager = $$FigureMetadataEntriesTableTableManager(
            $_db, $_db.figureMetadataEntries)
        .filter((f) => f.figureId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_figureMetadataEntriesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$FigurePartAnalysesTable,
      List<FigurePartAnalysisRow>> _figurePartAnalysesRefsTable(
          _$DrawingsDatabase db) =>
      MultiTypedResultKey.fromTable(db.figurePartAnalyses,
          aliasName: 'figures__id__figure_part_analyses__figure_id');

  $$FigurePartAnalysesTableProcessedTableManager get figurePartAnalysesRefs {
    final manager = $$FigurePartAnalysesTableTableManager(
            $_db, $_db.figurePartAnalyses)
        .filter((f) => f.figureId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_figurePartAnalysesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$FigureAssessmentsTable, List<FigureAssessmentRow>>
      _figureAssessmentsRefsTable(_$DrawingsDatabase db) =>
          MultiTypedResultKey.fromTable(db.figureAssessments,
              aliasName: 'figures__id__figure_assessments__figure_id');

  $$FigureAssessmentsTableProcessedTableManager get figureAssessmentsRefs {
    final manager = $$FigureAssessmentsTableTableManager(
            $_db, $_db.figureAssessments)
        .filter((f) => f.figureId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_figureAssessmentsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$FiguresTableFilterComposer
    extends Composer<_$DrawingsDatabase, $FiguresTable> {
  $$FiguresTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get defaultRole => $composableBuilder(
      column: $table.defaultRole, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get makesSounds => $composableBuilder(
      column: $table.makesSounds, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get view => $composableBuilder(
      column: $table.view, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get headingDeg => $composableBuilder(
      column: $table.headingDeg, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get boxX => $composableBuilder(
      column: $table.boxX, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get boxY => $composableBuilder(
      column: $table.boxY, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get boxW => $composableBuilder(
      column: $table.boxW, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get boxH => $composableBuilder(
      column: $table.boxH, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get plate => $composableBuilder(
      column: $table.plate, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get plateRemovedJson => $composableBuilder(
      column: $table.plateRemovedJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get familyEdited => $composableBuilder(
      column: $table.familyEdited, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get foundByAi => $composableBuilder(
      column: $table.foundByAi, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get saveOrder => $composableBuilder(
      column: $table.saveOrder, builder: (column) => ColumnFilters(column));

  $$DrawingsTableFilterComposer get drawingId {
    final $$DrawingsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.drawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableFilterComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> figureTagsRefs(
      Expression<bool> Function($$FigureTagsTableFilterComposer f) f) {
    final $$FigureTagsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.figureTags,
        getReferencedColumn: (t) => t.figureId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FigureTagsTableFilterComposer(
              $db: $db,
              $table: $db.figureTags,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> figureMetadataEntriesRefs(
      Expression<bool> Function($$FigureMetadataEntriesTableFilterComposer f)
          f) {
    final $$FigureMetadataEntriesTableFilterComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.figureMetadataEntries,
            getReferencedColumn: (t) => t.figureId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$FigureMetadataEntriesTableFilterComposer(
                  $db: $db,
                  $table: $db.figureMetadataEntries,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }

  Expression<bool> figurePartAnalysesRefs(
      Expression<bool> Function($$FigurePartAnalysesTableFilterComposer f) f) {
    final $$FigurePartAnalysesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.figurePartAnalyses,
        getReferencedColumn: (t) => t.figureId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FigurePartAnalysesTableFilterComposer(
              $db: $db,
              $table: $db.figurePartAnalyses,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> figureAssessmentsRefs(
      Expression<bool> Function($$FigureAssessmentsTableFilterComposer f) f) {
    final $$FigureAssessmentsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.figureAssessments,
        getReferencedColumn: (t) => t.figureId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FigureAssessmentsTableFilterComposer(
              $db: $db,
              $table: $db.figureAssessments,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$FiguresTableOrderingComposer
    extends Composer<_$DrawingsDatabase, $FiguresTable> {
  $$FiguresTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get defaultRole => $composableBuilder(
      column: $table.defaultRole, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get makesSounds => $composableBuilder(
      column: $table.makesSounds, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get view => $composableBuilder(
      column: $table.view, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get headingDeg => $composableBuilder(
      column: $table.headingDeg, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get boxX => $composableBuilder(
      column: $table.boxX, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get boxY => $composableBuilder(
      column: $table.boxY, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get boxW => $composableBuilder(
      column: $table.boxW, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get boxH => $composableBuilder(
      column: $table.boxH, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get plate => $composableBuilder(
      column: $table.plate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get plateRemovedJson => $composableBuilder(
      column: $table.plateRemovedJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get familyEdited => $composableBuilder(
      column: $table.familyEdited,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get foundByAi => $composableBuilder(
      column: $table.foundByAi, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get saveOrder => $composableBuilder(
      column: $table.saveOrder, builder: (column) => ColumnOrderings(column));

  $$DrawingsTableOrderingComposer get drawingId {
    final $$DrawingsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.drawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableOrderingComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FiguresTableAnnotationComposer
    extends Composer<_$DrawingsDatabase, $FiguresTable> {
  $$FiguresTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get defaultRole => $composableBuilder(
      column: $table.defaultRole, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<bool> get makesSounds => $composableBuilder(
      column: $table.makesSounds, builder: (column) => column);

  GeneratedColumn<String> get view =>
      $composableBuilder(column: $table.view, builder: (column) => column);

  GeneratedColumn<int> get headingDeg => $composableBuilder(
      column: $table.headingDeg, builder: (column) => column);

  GeneratedColumn<int> get boxX =>
      $composableBuilder(column: $table.boxX, builder: (column) => column);

  GeneratedColumn<int> get boxY =>
      $composableBuilder(column: $table.boxY, builder: (column) => column);

  GeneratedColumn<int> get boxW =>
      $composableBuilder(column: $table.boxW, builder: (column) => column);

  GeneratedColumn<int> get boxH =>
      $composableBuilder(column: $table.boxH, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get plate =>
      $composableBuilder(column: $table.plate, builder: (column) => column);

  GeneratedColumn<String> get plateRemovedJson => $composableBuilder(
      column: $table.plateRemovedJson, builder: (column) => column);

  GeneratedColumn<String> get familyEdited => $composableBuilder(
      column: $table.familyEdited, builder: (column) => column);

  GeneratedColumn<bool> get foundByAi =>
      $composableBuilder(column: $table.foundByAi, builder: (column) => column);

  GeneratedColumn<int> get saveOrder =>
      $composableBuilder(column: $table.saveOrder, builder: (column) => column);

  $$DrawingsTableAnnotationComposer get drawingId {
    final $$DrawingsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.drawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableAnnotationComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> figureTagsRefs<T extends Object>(
      Expression<T> Function($$FigureTagsTableAnnotationComposer a) f) {
    final $$FigureTagsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.figureTags,
        getReferencedColumn: (t) => t.figureId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FigureTagsTableAnnotationComposer(
              $db: $db,
              $table: $db.figureTags,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> figureMetadataEntriesRefs<T extends Object>(
      Expression<T> Function($$FigureMetadataEntriesTableAnnotationComposer a)
          f) {
    final $$FigureMetadataEntriesTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.figureMetadataEntries,
            getReferencedColumn: (t) => t.figureId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$FigureMetadataEntriesTableAnnotationComposer(
                  $db: $db,
                  $table: $db.figureMetadataEntries,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }

  Expression<T> figurePartAnalysesRefs<T extends Object>(
      Expression<T> Function($$FigurePartAnalysesTableAnnotationComposer a) f) {
    final $$FigurePartAnalysesTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.figurePartAnalyses,
            getReferencedColumn: (t) => t.figureId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$FigurePartAnalysesTableAnnotationComposer(
                  $db: $db,
                  $table: $db.figurePartAnalyses,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }

  Expression<T> figureAssessmentsRefs<T extends Object>(
      Expression<T> Function($$FigureAssessmentsTableAnnotationComposer a) f) {
    final $$FigureAssessmentsTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.figureAssessments,
            getReferencedColumn: (t) => t.figureId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$FigureAssessmentsTableAnnotationComposer(
                  $db: $db,
                  $table: $db.figureAssessments,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }
}

class $$FiguresTableTableManager extends RootTableManager<
    _$DrawingsDatabase,
    $FiguresTable,
    FigureRow,
    $$FiguresTableFilterComposer,
    $$FiguresTableOrderingComposer,
    $$FiguresTableAnnotationComposer,
    $$FiguresTableCreateCompanionBuilder,
    $$FiguresTableUpdateCompanionBuilder,
    (FigureRow, $$FiguresTableReferences),
    FigureRow,
    PrefetchHooks Function(
        {bool drawingId,
        bool figureTagsRefs,
        bool figureMetadataEntriesRefs,
        bool figurePartAnalysesRefs,
        bool figureAssessmentsRefs})> {
  $$FiguresTableTableManager(_$DrawingsDatabase db, $FiguresTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FiguresTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FiguresTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FiguresTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> drawingId = const Value.absent(),
            Value<String> defaultRole = const Value.absent(),
            Value<String?> name = const Value.absent(),
            Value<bool> makesSounds = const Value.absent(),
            Value<String> view = const Value.absent(),
            Value<int?> headingDeg = const Value.absent(),
            Value<int> boxX = const Value.absent(),
            Value<int> boxY = const Value.absent(),
            Value<int> boxW = const Value.absent(),
            Value<int> boxH = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<String?> plate = const Value.absent(),
            Value<String?> plateRemovedJson = const Value.absent(),
            Value<String> familyEdited = const Value.absent(),
            Value<bool> foundByAi = const Value.absent(),
            Value<int> saveOrder = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              FiguresCompanion(
            id: id,
            drawingId: drawingId,
            defaultRole: defaultRole,
            name: name,
            makesSounds: makesSounds,
            view: view,
            headingDeg: headingDeg,
            boxX: boxX,
            boxY: boxY,
            boxW: boxW,
            boxH: boxH,
            createdAt: createdAt,
            plate: plate,
            plateRemovedJson: plateRemovedJson,
            familyEdited: familyEdited,
            foundByAi: foundByAi,
            saveOrder: saveOrder,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String drawingId,
            required String defaultRole,
            Value<String?> name = const Value.absent(),
            required bool makesSounds,
            required String view,
            Value<int?> headingDeg = const Value.absent(),
            required int boxX,
            required int boxY,
            required int boxW,
            required int boxH,
            required DateTime createdAt,
            Value<String?> plate = const Value.absent(),
            Value<String?> plateRemovedJson = const Value.absent(),
            Value<String> familyEdited = const Value.absent(),
            Value<bool> foundByAi = const Value.absent(),
            required int saveOrder,
            Value<int> rowid = const Value.absent(),
          }) =>
              FiguresCompanion.insert(
            id: id,
            drawingId: drawingId,
            defaultRole: defaultRole,
            name: name,
            makesSounds: makesSounds,
            view: view,
            headingDeg: headingDeg,
            boxX: boxX,
            boxY: boxY,
            boxW: boxW,
            boxH: boxH,
            createdAt: createdAt,
            plate: plate,
            plateRemovedJson: plateRemovedJson,
            familyEdited: familyEdited,
            foundByAi: foundByAi,
            saveOrder: saveOrder,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$FiguresTable, FigureRow>(table),
                    $$FiguresTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {drawingId = false,
              figureTagsRefs = false,
              figureMetadataEntriesRefs = false,
              figurePartAnalysesRefs = false,
              figureAssessmentsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (figureTagsRefs) db.figureTags,
                if (figureMetadataEntriesRefs) db.figureMetadataEntries,
                if (figurePartAnalysesRefs) db.figurePartAnalyses,
                if (figureAssessmentsRefs) db.figureAssessments
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (drawingId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.drawingId,
                    referencedTable:
                        $$FiguresTableReferences._drawingIdTable(db),
                    referencedColumn:
                        $$FiguresTableReferences._drawingIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (figureTagsRefs)
                    await $_getPrefetchedDataByColumns<FigureRow, $FiguresTable,
                            FigureTagRow, $FigureTagsTable>(
                        currentTable: table,
                        referencedTable:
                            $$FiguresTableReferences._figureTagsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$FiguresTableReferences(db, table, p0)
                                .figureTagsRefs,
                        currentColumn: 'id',
                        referencedColumn: 'figure_id',
                        typedResults: items),
                  if (figureMetadataEntriesRefs)
                    await $_getPrefetchedDataByColumns<FigureRow, $FiguresTable,
                            FigureMetadataRow, $FigureMetadataEntriesTable>(
                        currentTable: table,
                        referencedTable: $$FiguresTableReferences
                            ._figureMetadataEntriesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$FiguresTableReferences(db, table, p0)
                                .figureMetadataEntriesRefs,
                        currentColumn: 'id',
                        referencedColumn: 'figure_id',
                        typedResults: items),
                  if (figurePartAnalysesRefs)
                    await $_getPrefetchedDataByColumns<FigureRow, $FiguresTable,
                            FigurePartAnalysisRow, $FigurePartAnalysesTable>(
                        currentTable: table,
                        referencedTable: $$FiguresTableReferences
                            ._figurePartAnalysesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$FiguresTableReferences(db, table, p0)
                                .figurePartAnalysesRefs,
                        currentColumn: 'id',
                        referencedColumn: 'figure_id',
                        typedResults: items),
                  if (figureAssessmentsRefs)
                    await $_getPrefetchedDataByColumns<FigureRow, $FiguresTable,
                            FigureAssessmentRow, $FigureAssessmentsTable>(
                        currentTable: table,
                        referencedTable: $$FiguresTableReferences
                            ._figureAssessmentsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$FiguresTableReferences(db, table, p0)
                                .figureAssessmentsRefs,
                        currentColumn: 'id',
                        referencedColumn: 'figure_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$FiguresTableProcessedTableManager = ProcessedTableManager<
    _$DrawingsDatabase,
    $FiguresTable,
    FigureRow,
    $$FiguresTableFilterComposer,
    $$FiguresTableOrderingComposer,
    $$FiguresTableAnnotationComposer,
    $$FiguresTableCreateCompanionBuilder,
    $$FiguresTableUpdateCompanionBuilder,
    (FigureRow, $$FiguresTableReferences),
    FigureRow,
    PrefetchHooks Function(
        {bool drawingId,
        bool figureTagsRefs,
        bool figureMetadataEntriesRefs,
        bool figurePartAnalysesRefs,
        bool figureAssessmentsRefs})>;
typedef $$BackdropsTableCreateCompanionBuilder = BackdropsCompanion Function({
  required String id,
  Value<String?> name,
  required String baseJson,
  required String itemsJson,
  Value<String?> flatDrawingId,
  Value<String?> sourceDrawingId,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$BackdropsTableUpdateCompanionBuilder = BackdropsCompanion Function({
  Value<String> id,
  Value<String?> name,
  Value<String> baseJson,
  Value<String> itemsJson,
  Value<String?> flatDrawingId,
  Value<String?> sourceDrawingId,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$BackdropsTableReferences
    extends BaseReferences<_$DrawingsDatabase, $BackdropsTable, BackdropRow> {
  $$BackdropsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DrawingsTable _flatDrawingIdTable(_$DrawingsDatabase db) =>
      db.drawings.createAlias('backdrops__flat_drawing_id__drawings__id');

  $$DrawingsTableProcessedTableManager? get flatDrawingId {
    final $_column = $_itemColumn<String>('flat_drawing_id');
    if ($_column == null) return null;
    final manager = $$DrawingsTableTableManager($_db, $_db.drawings)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_flatDrawingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $DrawingsTable _sourceDrawingIdTable(_$DrawingsDatabase db) =>
      db.drawings.createAlias('backdrops__source_drawing_id__drawings__id');

  $$DrawingsTableProcessedTableManager? get sourceDrawingId {
    final $_column = $_itemColumn<String>('source_drawing_id');
    if ($_column == null) return null;
    final manager = $$DrawingsTableTableManager($_db, $_db.drawings)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourceDrawingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$BackdropTagsTable, List<BackdropTagRow>>
      _backdropTagsRefsTable(_$DrawingsDatabase db) =>
          MultiTypedResultKey.fromTable(db.backdropTags,
              aliasName: 'backdrops__id__backdrop_tags__backdrop_id');

  $$BackdropTagsTableProcessedTableManager get backdropTagsRefs {
    final manager = $$BackdropTagsTableTableManager($_db, $_db.backdropTags)
        .filter((f) => f.backdropId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_backdropTagsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$BackdropsTableFilterComposer
    extends Composer<_$DrawingsDatabase, $BackdropsTable> {
  $$BackdropsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get baseJson => $composableBuilder(
      column: $table.baseJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get itemsJson => $composableBuilder(
      column: $table.itemsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  $$DrawingsTableFilterComposer get flatDrawingId {
    final $$DrawingsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.flatDrawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableFilterComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$DrawingsTableFilterComposer get sourceDrawingId {
    final $$DrawingsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceDrawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableFilterComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> backdropTagsRefs(
      Expression<bool> Function($$BackdropTagsTableFilterComposer f) f) {
    final $$BackdropTagsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.backdropTags,
        getReferencedColumn: (t) => t.backdropId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BackdropTagsTableFilterComposer(
              $db: $db,
              $table: $db.backdropTags,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$BackdropsTableOrderingComposer
    extends Composer<_$DrawingsDatabase, $BackdropsTable> {
  $$BackdropsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get baseJson => $composableBuilder(
      column: $table.baseJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get itemsJson => $composableBuilder(
      column: $table.itemsJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  $$DrawingsTableOrderingComposer get flatDrawingId {
    final $$DrawingsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.flatDrawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableOrderingComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$DrawingsTableOrderingComposer get sourceDrawingId {
    final $$DrawingsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceDrawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableOrderingComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BackdropsTableAnnotationComposer
    extends Composer<_$DrawingsDatabase, $BackdropsTable> {
  $$BackdropsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get baseJson =>
      $composableBuilder(column: $table.baseJson, builder: (column) => column);

  GeneratedColumn<String> get itemsJson =>
      $composableBuilder(column: $table.itemsJson, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$DrawingsTableAnnotationComposer get flatDrawingId {
    final $$DrawingsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.flatDrawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableAnnotationComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$DrawingsTableAnnotationComposer get sourceDrawingId {
    final $$DrawingsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceDrawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableAnnotationComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> backdropTagsRefs<T extends Object>(
      Expression<T> Function($$BackdropTagsTableAnnotationComposer a) f) {
    final $$BackdropTagsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.backdropTags,
        getReferencedColumn: (t) => t.backdropId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BackdropTagsTableAnnotationComposer(
              $db: $db,
              $table: $db.backdropTags,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$BackdropsTableTableManager extends RootTableManager<
    _$DrawingsDatabase,
    $BackdropsTable,
    BackdropRow,
    $$BackdropsTableFilterComposer,
    $$BackdropsTableOrderingComposer,
    $$BackdropsTableAnnotationComposer,
    $$BackdropsTableCreateCompanionBuilder,
    $$BackdropsTableUpdateCompanionBuilder,
    (BackdropRow, $$BackdropsTableReferences),
    BackdropRow,
    PrefetchHooks Function(
        {bool flatDrawingId, bool sourceDrawingId, bool backdropTagsRefs})> {
  $$BackdropsTableTableManager(_$DrawingsDatabase db, $BackdropsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BackdropsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BackdropsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BackdropsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> name = const Value.absent(),
            Value<String> baseJson = const Value.absent(),
            Value<String> itemsJson = const Value.absent(),
            Value<String?> flatDrawingId = const Value.absent(),
            Value<String?> sourceDrawingId = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              BackdropsCompanion(
            id: id,
            name: name,
            baseJson: baseJson,
            itemsJson: itemsJson,
            flatDrawingId: flatDrawingId,
            sourceDrawingId: sourceDrawingId,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> name = const Value.absent(),
            required String baseJson,
            required String itemsJson,
            Value<String?> flatDrawingId = const Value.absent(),
            Value<String?> sourceDrawingId = const Value.absent(),
            required DateTime createdAt,
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              BackdropsCompanion.insert(
            id: id,
            name: name,
            baseJson: baseJson,
            itemsJson: itemsJson,
            flatDrawingId: flatDrawingId,
            sourceDrawingId: sourceDrawingId,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$BackdropsTable, BackdropRow>(table),
                    $$BackdropsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {flatDrawingId = false,
              sourceDrawingId = false,
              backdropTagsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (backdropTagsRefs) db.backdropTags],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (flatDrawingId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.flatDrawingId,
                    referencedTable:
                        $$BackdropsTableReferences._flatDrawingIdTable(db),
                    referencedColumn:
                        $$BackdropsTableReferences._flatDrawingIdTable(db).id,
                  ) as T;
                }
                if (sourceDrawingId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sourceDrawingId,
                    referencedTable:
                        $$BackdropsTableReferences._sourceDrawingIdTable(db),
                    referencedColumn:
                        $$BackdropsTableReferences._sourceDrawingIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (backdropTagsRefs)
                    await $_getPrefetchedDataByColumns<
                            BackdropRow,
                            $BackdropsTable,
                            BackdropTagRow,
                            $BackdropTagsTable>(
                        currentTable: table,
                        referencedTable: $$BackdropsTableReferences
                            ._backdropTagsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$BackdropsTableReferences(db, table, p0)
                                .backdropTagsRefs,
                        currentColumn: 'id',
                        referencedColumn: 'backdrop_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$BackdropsTableProcessedTableManager = ProcessedTableManager<
    _$DrawingsDatabase,
    $BackdropsTable,
    BackdropRow,
    $$BackdropsTableFilterComposer,
    $$BackdropsTableOrderingComposer,
    $$BackdropsTableAnnotationComposer,
    $$BackdropsTableCreateCompanionBuilder,
    $$BackdropsTableUpdateCompanionBuilder,
    (BackdropRow, $$BackdropsTableReferences),
    BackdropRow,
    PrefetchHooks Function(
        {bool flatDrawingId, bool sourceDrawingId, bool backdropTagsRefs})>;
typedef $$FigureTagsTableCreateCompanionBuilder = FigureTagsCompanion Function({
  required String figureId,
  required String tag,
  Value<int> rowid,
});
typedef $$FigureTagsTableUpdateCompanionBuilder = FigureTagsCompanion Function({
  Value<String> figureId,
  Value<String> tag,
  Value<int> rowid,
});

final class $$FigureTagsTableReferences
    extends BaseReferences<_$DrawingsDatabase, $FigureTagsTable, FigureTagRow> {
  $$FigureTagsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $FiguresTable _figureIdTable(_$DrawingsDatabase db) =>
      db.figures.createAlias('figure_tags__figure_id__figures__id');

  $$FiguresTableProcessedTableManager get figureId {
    final $_column = $_itemColumn<String>('figure_id')!;

    final manager = $$FiguresTableTableManager($_db, $_db.figures)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_figureIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$FigureTagsTableFilterComposer
    extends Composer<_$DrawingsDatabase, $FigureTagsTable> {
  $$FigureTagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get tag => $composableBuilder(
      column: $table.tag, builder: (column) => ColumnFilters(column));

  $$FiguresTableFilterComposer get figureId {
    final $$FiguresTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableFilterComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigureTagsTableOrderingComposer
    extends Composer<_$DrawingsDatabase, $FigureTagsTable> {
  $$FigureTagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get tag => $composableBuilder(
      column: $table.tag, builder: (column) => ColumnOrderings(column));

  $$FiguresTableOrderingComposer get figureId {
    final $$FiguresTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableOrderingComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigureTagsTableAnnotationComposer
    extends Composer<_$DrawingsDatabase, $FigureTagsTable> {
  $$FigureTagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get tag =>
      $composableBuilder(column: $table.tag, builder: (column) => column);

  $$FiguresTableAnnotationComposer get figureId {
    final $$FiguresTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableAnnotationComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigureTagsTableTableManager extends RootTableManager<
    _$DrawingsDatabase,
    $FigureTagsTable,
    FigureTagRow,
    $$FigureTagsTableFilterComposer,
    $$FigureTagsTableOrderingComposer,
    $$FigureTagsTableAnnotationComposer,
    $$FigureTagsTableCreateCompanionBuilder,
    $$FigureTagsTableUpdateCompanionBuilder,
    (FigureTagRow, $$FigureTagsTableReferences),
    FigureTagRow,
    PrefetchHooks Function({bool figureId})> {
  $$FigureTagsTableTableManager(_$DrawingsDatabase db, $FigureTagsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FigureTagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FigureTagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FigureTagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> figureId = const Value.absent(),
            Value<String> tag = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              FigureTagsCompanion(
            figureId: figureId,
            tag: tag,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String figureId,
            required String tag,
            Value<int> rowid = const Value.absent(),
          }) =>
              FigureTagsCompanion.insert(
            figureId: figureId,
            tag: tag,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$FigureTagsTable, FigureTagRow>(table),
                    $$FigureTagsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({figureId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (figureId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.figureId,
                    referencedTable:
                        $$FigureTagsTableReferences._figureIdTable(db),
                    referencedColumn:
                        $$FigureTagsTableReferences._figureIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$FigureTagsTableProcessedTableManager = ProcessedTableManager<
    _$DrawingsDatabase,
    $FigureTagsTable,
    FigureTagRow,
    $$FigureTagsTableFilterComposer,
    $$FigureTagsTableOrderingComposer,
    $$FigureTagsTableAnnotationComposer,
    $$FigureTagsTableCreateCompanionBuilder,
    $$FigureTagsTableUpdateCompanionBuilder,
    (FigureTagRow, $$FigureTagsTableReferences),
    FigureTagRow,
    PrefetchHooks Function({bool figureId})>;
typedef $$BackdropTagsTableCreateCompanionBuilder = BackdropTagsCompanion
    Function({
  required String backdropId,
  required String tag,
  Value<int> rowid,
});
typedef $$BackdropTagsTableUpdateCompanionBuilder = BackdropTagsCompanion
    Function({
  Value<String> backdropId,
  Value<String> tag,
  Value<int> rowid,
});

final class $$BackdropTagsTableReferences extends BaseReferences<
    _$DrawingsDatabase, $BackdropTagsTable, BackdropTagRow> {
  $$BackdropTagsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $BackdropsTable _backdropIdTable(_$DrawingsDatabase db) =>
      db.backdrops.createAlias('backdrop_tags__backdrop_id__backdrops__id');

  $$BackdropsTableProcessedTableManager get backdropId {
    final $_column = $_itemColumn<String>('backdrop_id')!;

    final manager = $$BackdropsTableTableManager($_db, $_db.backdrops)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_backdropIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$BackdropTagsTableFilterComposer
    extends Composer<_$DrawingsDatabase, $BackdropTagsTable> {
  $$BackdropTagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get tag => $composableBuilder(
      column: $table.tag, builder: (column) => ColumnFilters(column));

  $$BackdropsTableFilterComposer get backdropId {
    final $$BackdropsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.backdropId,
        referencedTable: $db.backdrops,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BackdropsTableFilterComposer(
              $db: $db,
              $table: $db.backdrops,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BackdropTagsTableOrderingComposer
    extends Composer<_$DrawingsDatabase, $BackdropTagsTable> {
  $$BackdropTagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get tag => $composableBuilder(
      column: $table.tag, builder: (column) => ColumnOrderings(column));

  $$BackdropsTableOrderingComposer get backdropId {
    final $$BackdropsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.backdropId,
        referencedTable: $db.backdrops,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BackdropsTableOrderingComposer(
              $db: $db,
              $table: $db.backdrops,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BackdropTagsTableAnnotationComposer
    extends Composer<_$DrawingsDatabase, $BackdropTagsTable> {
  $$BackdropTagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get tag =>
      $composableBuilder(column: $table.tag, builder: (column) => column);

  $$BackdropsTableAnnotationComposer get backdropId {
    final $$BackdropsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.backdropId,
        referencedTable: $db.backdrops,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BackdropsTableAnnotationComposer(
              $db: $db,
              $table: $db.backdrops,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BackdropTagsTableTableManager extends RootTableManager<
    _$DrawingsDatabase,
    $BackdropTagsTable,
    BackdropTagRow,
    $$BackdropTagsTableFilterComposer,
    $$BackdropTagsTableOrderingComposer,
    $$BackdropTagsTableAnnotationComposer,
    $$BackdropTagsTableCreateCompanionBuilder,
    $$BackdropTagsTableUpdateCompanionBuilder,
    (BackdropTagRow, $$BackdropTagsTableReferences),
    BackdropTagRow,
    PrefetchHooks Function({bool backdropId})> {
  $$BackdropTagsTableTableManager(
      _$DrawingsDatabase db, $BackdropTagsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BackdropTagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BackdropTagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BackdropTagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> backdropId = const Value.absent(),
            Value<String> tag = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              BackdropTagsCompanion(
            backdropId: backdropId,
            tag: tag,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String backdropId,
            required String tag,
            Value<int> rowid = const Value.absent(),
          }) =>
              BackdropTagsCompanion.insert(
            backdropId: backdropId,
            tag: tag,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$BackdropTagsTable, BackdropTagRow>(table),
                    $$BackdropTagsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({backdropId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (backdropId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.backdropId,
                    referencedTable:
                        $$BackdropTagsTableReferences._backdropIdTable(db),
                    referencedColumn:
                        $$BackdropTagsTableReferences._backdropIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$BackdropTagsTableProcessedTableManager = ProcessedTableManager<
    _$DrawingsDatabase,
    $BackdropTagsTable,
    BackdropTagRow,
    $$BackdropTagsTableFilterComposer,
    $$BackdropTagsTableOrderingComposer,
    $$BackdropTagsTableAnnotationComposer,
    $$BackdropTagsTableCreateCompanionBuilder,
    $$BackdropTagsTableUpdateCompanionBuilder,
    (BackdropTagRow, $$BackdropTagsTableReferences),
    BackdropTagRow,
    PrefetchHooks Function({bool backdropId})>;
typedef $$FigureMetadataEntriesTableCreateCompanionBuilder
    = FigureMetadataEntriesCompanion Function({
  required String figureId,
  Value<String?> measuredJson,
  Value<int?> measuredVersion,
  Value<String?> descriptionJson,
  Value<String?> descriptionSource,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$FigureMetadataEntriesTableUpdateCompanionBuilder
    = FigureMetadataEntriesCompanion Function({
  Value<String> figureId,
  Value<String?> measuredJson,
  Value<int?> measuredVersion,
  Value<String?> descriptionJson,
  Value<String?> descriptionSource,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$FigureMetadataEntriesTableReferences extends BaseReferences<
    _$DrawingsDatabase, $FigureMetadataEntriesTable, FigureMetadataRow> {
  $$FigureMetadataEntriesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $FiguresTable _figureIdTable(_$DrawingsDatabase db) =>
      db.figures.createAlias('figure_metadata__figure_id__figures__id');

  $$FiguresTableProcessedTableManager get figureId {
    final $_column = $_itemColumn<String>('figure_id')!;

    final manager = $$FiguresTableTableManager($_db, $_db.figures)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_figureIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$FigureMetadataEntriesTableFilterComposer
    extends Composer<_$DrawingsDatabase, $FigureMetadataEntriesTable> {
  $$FigureMetadataEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get measuredJson => $composableBuilder(
      column: $table.measuredJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get measuredVersion => $composableBuilder(
      column: $table.measuredVersion,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get descriptionJson => $composableBuilder(
      column: $table.descriptionJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get descriptionSource => $composableBuilder(
      column: $table.descriptionSource,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  $$FiguresTableFilterComposer get figureId {
    final $$FiguresTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableFilterComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigureMetadataEntriesTableOrderingComposer
    extends Composer<_$DrawingsDatabase, $FigureMetadataEntriesTable> {
  $$FigureMetadataEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get measuredJson => $composableBuilder(
      column: $table.measuredJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get measuredVersion => $composableBuilder(
      column: $table.measuredVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get descriptionJson => $composableBuilder(
      column: $table.descriptionJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get descriptionSource => $composableBuilder(
      column: $table.descriptionSource,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  $$FiguresTableOrderingComposer get figureId {
    final $$FiguresTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableOrderingComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigureMetadataEntriesTableAnnotationComposer
    extends Composer<_$DrawingsDatabase, $FigureMetadataEntriesTable> {
  $$FigureMetadataEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get measuredJson => $composableBuilder(
      column: $table.measuredJson, builder: (column) => column);

  GeneratedColumn<int> get measuredVersion => $composableBuilder(
      column: $table.measuredVersion, builder: (column) => column);

  GeneratedColumn<String> get descriptionJson => $composableBuilder(
      column: $table.descriptionJson, builder: (column) => column);

  GeneratedColumn<String> get descriptionSource => $composableBuilder(
      column: $table.descriptionSource, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$FiguresTableAnnotationComposer get figureId {
    final $$FiguresTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableAnnotationComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigureMetadataEntriesTableTableManager extends RootTableManager<
    _$DrawingsDatabase,
    $FigureMetadataEntriesTable,
    FigureMetadataRow,
    $$FigureMetadataEntriesTableFilterComposer,
    $$FigureMetadataEntriesTableOrderingComposer,
    $$FigureMetadataEntriesTableAnnotationComposer,
    $$FigureMetadataEntriesTableCreateCompanionBuilder,
    $$FigureMetadataEntriesTableUpdateCompanionBuilder,
    (FigureMetadataRow, $$FigureMetadataEntriesTableReferences),
    FigureMetadataRow,
    PrefetchHooks Function({bool figureId})> {
  $$FigureMetadataEntriesTableTableManager(
      _$DrawingsDatabase db, $FigureMetadataEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FigureMetadataEntriesTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$FigureMetadataEntriesTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FigureMetadataEntriesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> figureId = const Value.absent(),
            Value<String?> measuredJson = const Value.absent(),
            Value<int?> measuredVersion = const Value.absent(),
            Value<String?> descriptionJson = const Value.absent(),
            Value<String?> descriptionSource = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              FigureMetadataEntriesCompanion(
            figureId: figureId,
            measuredJson: measuredJson,
            measuredVersion: measuredVersion,
            descriptionJson: descriptionJson,
            descriptionSource: descriptionSource,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String figureId,
            Value<String?> measuredJson = const Value.absent(),
            Value<int?> measuredVersion = const Value.absent(),
            Value<String?> descriptionJson = const Value.absent(),
            Value<String?> descriptionSource = const Value.absent(),
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              FigureMetadataEntriesCompanion.insert(
            figureId: figureId,
            measuredJson: measuredJson,
            measuredVersion: measuredVersion,
            descriptionJson: descriptionJson,
            descriptionSource: descriptionSource,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$FigureMetadataEntriesTable, FigureMetadataRow>(
                        table),
                    $$FigureMetadataEntriesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({figureId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (figureId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.figureId,
                    referencedTable: $$FigureMetadataEntriesTableReferences
                        ._figureIdTable(db),
                    referencedColumn: $$FigureMetadataEntriesTableReferences
                        ._figureIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$FigureMetadataEntriesTableProcessedTableManager
    = ProcessedTableManager<
        _$DrawingsDatabase,
        $FigureMetadataEntriesTable,
        FigureMetadataRow,
        $$FigureMetadataEntriesTableFilterComposer,
        $$FigureMetadataEntriesTableOrderingComposer,
        $$FigureMetadataEntriesTableAnnotationComposer,
        $$FigureMetadataEntriesTableCreateCompanionBuilder,
        $$FigureMetadataEntriesTableUpdateCompanionBuilder,
        (FigureMetadataRow, $$FigureMetadataEntriesTableReferences),
        FigureMetadataRow,
        PrefetchHooks Function({bool figureId})>;
typedef $$DrawingMetadataEntriesTableCreateCompanionBuilder
    = DrawingMetadataEntriesCompanion Function({
  required String drawingId,
  Value<String?> measuredJson,
  Value<int?> measuredVersion,
  Value<String?> descriptionJson,
  Value<String?> descriptionSource,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$DrawingMetadataEntriesTableUpdateCompanionBuilder
    = DrawingMetadataEntriesCompanion Function({
  Value<String> drawingId,
  Value<String?> measuredJson,
  Value<int?> measuredVersion,
  Value<String?> descriptionJson,
  Value<String?> descriptionSource,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$DrawingMetadataEntriesTableReferences extends BaseReferences<
    _$DrawingsDatabase, $DrawingMetadataEntriesTable, DrawingMetadataRow> {
  $$DrawingMetadataEntriesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $DrawingsTable _drawingIdTable(_$DrawingsDatabase db) =>
      db.drawings.createAlias('drawing_metadata__drawing_id__drawings__id');

  $$DrawingsTableProcessedTableManager get drawingId {
    final $_column = $_itemColumn<String>('drawing_id')!;

    final manager = $$DrawingsTableTableManager($_db, $_db.drawings)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_drawingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$DrawingMetadataEntriesTableFilterComposer
    extends Composer<_$DrawingsDatabase, $DrawingMetadataEntriesTable> {
  $$DrawingMetadataEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get measuredJson => $composableBuilder(
      column: $table.measuredJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get measuredVersion => $composableBuilder(
      column: $table.measuredVersion,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get descriptionJson => $composableBuilder(
      column: $table.descriptionJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get descriptionSource => $composableBuilder(
      column: $table.descriptionSource,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  $$DrawingsTableFilterComposer get drawingId {
    final $$DrawingsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.drawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableFilterComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$DrawingMetadataEntriesTableOrderingComposer
    extends Composer<_$DrawingsDatabase, $DrawingMetadataEntriesTable> {
  $$DrawingMetadataEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get measuredJson => $composableBuilder(
      column: $table.measuredJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get measuredVersion => $composableBuilder(
      column: $table.measuredVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get descriptionJson => $composableBuilder(
      column: $table.descriptionJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get descriptionSource => $composableBuilder(
      column: $table.descriptionSource,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  $$DrawingsTableOrderingComposer get drawingId {
    final $$DrawingsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.drawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableOrderingComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$DrawingMetadataEntriesTableAnnotationComposer
    extends Composer<_$DrawingsDatabase, $DrawingMetadataEntriesTable> {
  $$DrawingMetadataEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get measuredJson => $composableBuilder(
      column: $table.measuredJson, builder: (column) => column);

  GeneratedColumn<int> get measuredVersion => $composableBuilder(
      column: $table.measuredVersion, builder: (column) => column);

  GeneratedColumn<String> get descriptionJson => $composableBuilder(
      column: $table.descriptionJson, builder: (column) => column);

  GeneratedColumn<String> get descriptionSource => $composableBuilder(
      column: $table.descriptionSource, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$DrawingsTableAnnotationComposer get drawingId {
    final $$DrawingsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.drawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableAnnotationComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$DrawingMetadataEntriesTableTableManager extends RootTableManager<
    _$DrawingsDatabase,
    $DrawingMetadataEntriesTable,
    DrawingMetadataRow,
    $$DrawingMetadataEntriesTableFilterComposer,
    $$DrawingMetadataEntriesTableOrderingComposer,
    $$DrawingMetadataEntriesTableAnnotationComposer,
    $$DrawingMetadataEntriesTableCreateCompanionBuilder,
    $$DrawingMetadataEntriesTableUpdateCompanionBuilder,
    (DrawingMetadataRow, $$DrawingMetadataEntriesTableReferences),
    DrawingMetadataRow,
    PrefetchHooks Function({bool drawingId})> {
  $$DrawingMetadataEntriesTableTableManager(
      _$DrawingsDatabase db, $DrawingMetadataEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DrawingMetadataEntriesTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$DrawingMetadataEntriesTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DrawingMetadataEntriesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> drawingId = const Value.absent(),
            Value<String?> measuredJson = const Value.absent(),
            Value<int?> measuredVersion = const Value.absent(),
            Value<String?> descriptionJson = const Value.absent(),
            Value<String?> descriptionSource = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              DrawingMetadataEntriesCompanion(
            drawingId: drawingId,
            measuredJson: measuredJson,
            measuredVersion: measuredVersion,
            descriptionJson: descriptionJson,
            descriptionSource: descriptionSource,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String drawingId,
            Value<String?> measuredJson = const Value.absent(),
            Value<int?> measuredVersion = const Value.absent(),
            Value<String?> descriptionJson = const Value.absent(),
            Value<String?> descriptionSource = const Value.absent(),
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              DrawingMetadataEntriesCompanion.insert(
            drawingId: drawingId,
            measuredJson: measuredJson,
            measuredVersion: measuredVersion,
            descriptionJson: descriptionJson,
            descriptionSource: descriptionSource,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$DrawingMetadataEntriesTable,
                        DrawingMetadataRow>(table),
                    $$DrawingMetadataEntriesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({drawingId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (drawingId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.drawingId,
                    referencedTable: $$DrawingMetadataEntriesTableReferences
                        ._drawingIdTable(db),
                    referencedColumn: $$DrawingMetadataEntriesTableReferences
                        ._drawingIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$DrawingMetadataEntriesTableProcessedTableManager
    = ProcessedTableManager<
        _$DrawingsDatabase,
        $DrawingMetadataEntriesTable,
        DrawingMetadataRow,
        $$DrawingMetadataEntriesTableFilterComposer,
        $$DrawingMetadataEntriesTableOrderingComposer,
        $$DrawingMetadataEntriesTableAnnotationComposer,
        $$DrawingMetadataEntriesTableCreateCompanionBuilder,
        $$DrawingMetadataEntriesTableUpdateCompanionBuilder,
        (DrawingMetadataRow, $$DrawingMetadataEntriesTableReferences),
        DrawingMetadataRow,
        PrefetchHooks Function({bool drawingId})>;
typedef $$DrawingAnalysesTableCreateCompanionBuilder = DrawingAnalysesCompanion
    Function({
  required String drawingId,
  required DateTime analysedAt,
  required String model,
  required int formatVersion,
  required String language,
  required String resultJson,
  required String appliedJson,
  Value<int> rowid,
});
typedef $$DrawingAnalysesTableUpdateCompanionBuilder = DrawingAnalysesCompanion
    Function({
  Value<String> drawingId,
  Value<DateTime> analysedAt,
  Value<String> model,
  Value<int> formatVersion,
  Value<String> language,
  Value<String> resultJson,
  Value<String> appliedJson,
  Value<int> rowid,
});

final class $$DrawingAnalysesTableReferences extends BaseReferences<
    _$DrawingsDatabase, $DrawingAnalysesTable, DrawingAnalysisRow> {
  $$DrawingAnalysesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $DrawingsTable _drawingIdTable(_$DrawingsDatabase db) =>
      db.drawings.createAlias('drawing_analyses__drawing_id__drawings__id');

  $$DrawingsTableProcessedTableManager get drawingId {
    final $_column = $_itemColumn<String>('drawing_id')!;

    final manager = $$DrawingsTableTableManager($_db, $_db.drawings)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_drawingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$DrawingAnalysesTableFilterComposer
    extends Composer<_$DrawingsDatabase, $DrawingAnalysesTable> {
  $$DrawingAnalysesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get analysedAt => $composableBuilder(
      column: $table.analysedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get language => $composableBuilder(
      column: $table.language, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get appliedJson => $composableBuilder(
      column: $table.appliedJson, builder: (column) => ColumnFilters(column));

  $$DrawingsTableFilterComposer get drawingId {
    final $$DrawingsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.drawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableFilterComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$DrawingAnalysesTableOrderingComposer
    extends Composer<_$DrawingsDatabase, $DrawingAnalysesTable> {
  $$DrawingAnalysesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get analysedAt => $composableBuilder(
      column: $table.analysedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get language => $composableBuilder(
      column: $table.language, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get appliedJson => $composableBuilder(
      column: $table.appliedJson, builder: (column) => ColumnOrderings(column));

  $$DrawingsTableOrderingComposer get drawingId {
    final $$DrawingsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.drawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableOrderingComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$DrawingAnalysesTableAnnotationComposer
    extends Composer<_$DrawingsDatabase, $DrawingAnalysesTable> {
  $$DrawingAnalysesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get analysedAt => $composableBuilder(
      column: $table.analysedAt, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion, builder: (column) => column);

  GeneratedColumn<String> get language =>
      $composableBuilder(column: $table.language, builder: (column) => column);

  GeneratedColumn<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => column);

  GeneratedColumn<String> get appliedJson => $composableBuilder(
      column: $table.appliedJson, builder: (column) => column);

  $$DrawingsTableAnnotationComposer get drawingId {
    final $$DrawingsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.drawingId,
        referencedTable: $db.drawings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DrawingsTableAnnotationComposer(
              $db: $db,
              $table: $db.drawings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$DrawingAnalysesTableTableManager extends RootTableManager<
    _$DrawingsDatabase,
    $DrawingAnalysesTable,
    DrawingAnalysisRow,
    $$DrawingAnalysesTableFilterComposer,
    $$DrawingAnalysesTableOrderingComposer,
    $$DrawingAnalysesTableAnnotationComposer,
    $$DrawingAnalysesTableCreateCompanionBuilder,
    $$DrawingAnalysesTableUpdateCompanionBuilder,
    (DrawingAnalysisRow, $$DrawingAnalysesTableReferences),
    DrawingAnalysisRow,
    PrefetchHooks Function({bool drawingId})> {
  $$DrawingAnalysesTableTableManager(
      _$DrawingsDatabase db, $DrawingAnalysesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DrawingAnalysesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DrawingAnalysesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DrawingAnalysesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> drawingId = const Value.absent(),
            Value<DateTime> analysedAt = const Value.absent(),
            Value<String> model = const Value.absent(),
            Value<int> formatVersion = const Value.absent(),
            Value<String> language = const Value.absent(),
            Value<String> resultJson = const Value.absent(),
            Value<String> appliedJson = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              DrawingAnalysesCompanion(
            drawingId: drawingId,
            analysedAt: analysedAt,
            model: model,
            formatVersion: formatVersion,
            language: language,
            resultJson: resultJson,
            appliedJson: appliedJson,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String drawingId,
            required DateTime analysedAt,
            required String model,
            required int formatVersion,
            required String language,
            required String resultJson,
            required String appliedJson,
            Value<int> rowid = const Value.absent(),
          }) =>
              DrawingAnalysesCompanion.insert(
            drawingId: drawingId,
            analysedAt: analysedAt,
            model: model,
            formatVersion: formatVersion,
            language: language,
            resultJson: resultJson,
            appliedJson: appliedJson,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$DrawingAnalysesTable, DrawingAnalysisRow>(
                        table),
                    $$DrawingAnalysesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({drawingId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (drawingId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.drawingId,
                    referencedTable:
                        $$DrawingAnalysesTableReferences._drawingIdTable(db),
                    referencedColumn:
                        $$DrawingAnalysesTableReferences._drawingIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$DrawingAnalysesTableProcessedTableManager = ProcessedTableManager<
    _$DrawingsDatabase,
    $DrawingAnalysesTable,
    DrawingAnalysisRow,
    $$DrawingAnalysesTableFilterComposer,
    $$DrawingAnalysesTableOrderingComposer,
    $$DrawingAnalysesTableAnnotationComposer,
    $$DrawingAnalysesTableCreateCompanionBuilder,
    $$DrawingAnalysesTableUpdateCompanionBuilder,
    (DrawingAnalysisRow, $$DrawingAnalysesTableReferences),
    DrawingAnalysisRow,
    PrefetchHooks Function({bool drawingId})>;
typedef $$FigurePartAnalysesTableCreateCompanionBuilder
    = FigurePartAnalysesCompanion Function({
  required String figureId,
  required DateTime analysedAt,
  required String model,
  required int formatVersion,
  required String language,
  required String resultJson,
  required String beforeJson,
  Value<int> rowid,
});
typedef $$FigurePartAnalysesTableUpdateCompanionBuilder
    = FigurePartAnalysesCompanion Function({
  Value<String> figureId,
  Value<DateTime> analysedAt,
  Value<String> model,
  Value<int> formatVersion,
  Value<String> language,
  Value<String> resultJson,
  Value<String> beforeJson,
  Value<int> rowid,
});

final class $$FigurePartAnalysesTableReferences extends BaseReferences<
    _$DrawingsDatabase, $FigurePartAnalysesTable, FigurePartAnalysisRow> {
  $$FigurePartAnalysesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $FiguresTable _figureIdTable(_$DrawingsDatabase db) =>
      db.figures.createAlias('figure_part_analyses__figure_id__figures__id');

  $$FiguresTableProcessedTableManager get figureId {
    final $_column = $_itemColumn<String>('figure_id')!;

    final manager = $$FiguresTableTableManager($_db, $_db.figures)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_figureIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$FigurePartAnalysesTableFilterComposer
    extends Composer<_$DrawingsDatabase, $FigurePartAnalysesTable> {
  $$FigurePartAnalysesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get analysedAt => $composableBuilder(
      column: $table.analysedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get language => $composableBuilder(
      column: $table.language, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get beforeJson => $composableBuilder(
      column: $table.beforeJson, builder: (column) => ColumnFilters(column));

  $$FiguresTableFilterComposer get figureId {
    final $$FiguresTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableFilterComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigurePartAnalysesTableOrderingComposer
    extends Composer<_$DrawingsDatabase, $FigurePartAnalysesTable> {
  $$FigurePartAnalysesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get analysedAt => $composableBuilder(
      column: $table.analysedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get language => $composableBuilder(
      column: $table.language, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get beforeJson => $composableBuilder(
      column: $table.beforeJson, builder: (column) => ColumnOrderings(column));

  $$FiguresTableOrderingComposer get figureId {
    final $$FiguresTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableOrderingComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigurePartAnalysesTableAnnotationComposer
    extends Composer<_$DrawingsDatabase, $FigurePartAnalysesTable> {
  $$FigurePartAnalysesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get analysedAt => $composableBuilder(
      column: $table.analysedAt, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion, builder: (column) => column);

  GeneratedColumn<String> get language =>
      $composableBuilder(column: $table.language, builder: (column) => column);

  GeneratedColumn<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => column);

  GeneratedColumn<String> get beforeJson => $composableBuilder(
      column: $table.beforeJson, builder: (column) => column);

  $$FiguresTableAnnotationComposer get figureId {
    final $$FiguresTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableAnnotationComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigurePartAnalysesTableTableManager extends RootTableManager<
    _$DrawingsDatabase,
    $FigurePartAnalysesTable,
    FigurePartAnalysisRow,
    $$FigurePartAnalysesTableFilterComposer,
    $$FigurePartAnalysesTableOrderingComposer,
    $$FigurePartAnalysesTableAnnotationComposer,
    $$FigurePartAnalysesTableCreateCompanionBuilder,
    $$FigurePartAnalysesTableUpdateCompanionBuilder,
    (FigurePartAnalysisRow, $$FigurePartAnalysesTableReferences),
    FigurePartAnalysisRow,
    PrefetchHooks Function({bool figureId})> {
  $$FigurePartAnalysesTableTableManager(
      _$DrawingsDatabase db, $FigurePartAnalysesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FigurePartAnalysesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FigurePartAnalysesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FigurePartAnalysesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> figureId = const Value.absent(),
            Value<DateTime> analysedAt = const Value.absent(),
            Value<String> model = const Value.absent(),
            Value<int> formatVersion = const Value.absent(),
            Value<String> language = const Value.absent(),
            Value<String> resultJson = const Value.absent(),
            Value<String> beforeJson = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              FigurePartAnalysesCompanion(
            figureId: figureId,
            analysedAt: analysedAt,
            model: model,
            formatVersion: formatVersion,
            language: language,
            resultJson: resultJson,
            beforeJson: beforeJson,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String figureId,
            required DateTime analysedAt,
            required String model,
            required int formatVersion,
            required String language,
            required String resultJson,
            required String beforeJson,
            Value<int> rowid = const Value.absent(),
          }) =>
              FigurePartAnalysesCompanion.insert(
            figureId: figureId,
            analysedAt: analysedAt,
            model: model,
            formatVersion: formatVersion,
            language: language,
            resultJson: resultJson,
            beforeJson: beforeJson,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$FigurePartAnalysesTable,
                        FigurePartAnalysisRow>(table),
                    $$FigurePartAnalysesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({figureId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (figureId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.figureId,
                    referencedTable:
                        $$FigurePartAnalysesTableReferences._figureIdTable(db),
                    referencedColumn: $$FigurePartAnalysesTableReferences
                        ._figureIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$FigurePartAnalysesTableProcessedTableManager = ProcessedTableManager<
    _$DrawingsDatabase,
    $FigurePartAnalysesTable,
    FigurePartAnalysisRow,
    $$FigurePartAnalysesTableFilterComposer,
    $$FigurePartAnalysesTableOrderingComposer,
    $$FigurePartAnalysesTableAnnotationComposer,
    $$FigurePartAnalysesTableCreateCompanionBuilder,
    $$FigurePartAnalysesTableUpdateCompanionBuilder,
    (FigurePartAnalysisRow, $$FigurePartAnalysesTableReferences),
    FigurePartAnalysisRow,
    PrefetchHooks Function({bool figureId})>;
typedef $$FigureAssessmentsTableCreateCompanionBuilder
    = FigureAssessmentsCompanion Function({
  required String figureId,
  required DateTime assessedAt,
  required String model,
  required int formatVersion,
  required String language,
  required String resultJson,
  required String appliedJson,
  Value<int> rowid,
});
typedef $$FigureAssessmentsTableUpdateCompanionBuilder
    = FigureAssessmentsCompanion Function({
  Value<String> figureId,
  Value<DateTime> assessedAt,
  Value<String> model,
  Value<int> formatVersion,
  Value<String> language,
  Value<String> resultJson,
  Value<String> appliedJson,
  Value<int> rowid,
});

final class $$FigureAssessmentsTableReferences extends BaseReferences<
    _$DrawingsDatabase, $FigureAssessmentsTable, FigureAssessmentRow> {
  $$FigureAssessmentsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $FiguresTable _figureIdTable(_$DrawingsDatabase db) =>
      db.figures.createAlias('figure_assessments__figure_id__figures__id');

  $$FiguresTableProcessedTableManager get figureId {
    final $_column = $_itemColumn<String>('figure_id')!;

    final manager = $$FiguresTableTableManager($_db, $_db.figures)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_figureIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$FigureAssessmentsTableFilterComposer
    extends Composer<_$DrawingsDatabase, $FigureAssessmentsTable> {
  $$FigureAssessmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get assessedAt => $composableBuilder(
      column: $table.assessedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get language => $composableBuilder(
      column: $table.language, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get appliedJson => $composableBuilder(
      column: $table.appliedJson, builder: (column) => ColumnFilters(column));

  $$FiguresTableFilterComposer get figureId {
    final $$FiguresTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableFilterComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigureAssessmentsTableOrderingComposer
    extends Composer<_$DrawingsDatabase, $FigureAssessmentsTable> {
  $$FigureAssessmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get assessedAt => $composableBuilder(
      column: $table.assessedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get language => $composableBuilder(
      column: $table.language, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get appliedJson => $composableBuilder(
      column: $table.appliedJson, builder: (column) => ColumnOrderings(column));

  $$FiguresTableOrderingComposer get figureId {
    final $$FiguresTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableOrderingComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigureAssessmentsTableAnnotationComposer
    extends Composer<_$DrawingsDatabase, $FigureAssessmentsTable> {
  $$FigureAssessmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get assessedAt => $composableBuilder(
      column: $table.assessedAt, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion, builder: (column) => column);

  GeneratedColumn<String> get language =>
      $composableBuilder(column: $table.language, builder: (column) => column);

  GeneratedColumn<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => column);

  GeneratedColumn<String> get appliedJson => $composableBuilder(
      column: $table.appliedJson, builder: (column) => column);

  $$FiguresTableAnnotationComposer get figureId {
    final $$FiguresTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.figureId,
        referencedTable: $db.figures,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FiguresTableAnnotationComposer(
              $db: $db,
              $table: $db.figures,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FigureAssessmentsTableTableManager extends RootTableManager<
    _$DrawingsDatabase,
    $FigureAssessmentsTable,
    FigureAssessmentRow,
    $$FigureAssessmentsTableFilterComposer,
    $$FigureAssessmentsTableOrderingComposer,
    $$FigureAssessmentsTableAnnotationComposer,
    $$FigureAssessmentsTableCreateCompanionBuilder,
    $$FigureAssessmentsTableUpdateCompanionBuilder,
    (FigureAssessmentRow, $$FigureAssessmentsTableReferences),
    FigureAssessmentRow,
    PrefetchHooks Function({bool figureId})> {
  $$FigureAssessmentsTableTableManager(
      _$DrawingsDatabase db, $FigureAssessmentsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FigureAssessmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FigureAssessmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FigureAssessmentsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> figureId = const Value.absent(),
            Value<DateTime> assessedAt = const Value.absent(),
            Value<String> model = const Value.absent(),
            Value<int> formatVersion = const Value.absent(),
            Value<String> language = const Value.absent(),
            Value<String> resultJson = const Value.absent(),
            Value<String> appliedJson = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              FigureAssessmentsCompanion(
            figureId: figureId,
            assessedAt: assessedAt,
            model: model,
            formatVersion: formatVersion,
            language: language,
            resultJson: resultJson,
            appliedJson: appliedJson,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String figureId,
            required DateTime assessedAt,
            required String model,
            required int formatVersion,
            required String language,
            required String resultJson,
            required String appliedJson,
            Value<int> rowid = const Value.absent(),
          }) =>
              FigureAssessmentsCompanion.insert(
            figureId: figureId,
            assessedAt: assessedAt,
            model: model,
            formatVersion: formatVersion,
            language: language,
            resultJson: resultJson,
            appliedJson: appliedJson,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$FigureAssessmentsTable, FigureAssessmentRow>(
                        table),
                    $$FigureAssessmentsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({figureId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (figureId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.figureId,
                    referencedTable:
                        $$FigureAssessmentsTableReferences._figureIdTable(db),
                    referencedColumn: $$FigureAssessmentsTableReferences
                        ._figureIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$FigureAssessmentsTableProcessedTableManager = ProcessedTableManager<
    _$DrawingsDatabase,
    $FigureAssessmentsTable,
    FigureAssessmentRow,
    $$FigureAssessmentsTableFilterComposer,
    $$FigureAssessmentsTableOrderingComposer,
    $$FigureAssessmentsTableAnnotationComposer,
    $$FigureAssessmentsTableCreateCompanionBuilder,
    $$FigureAssessmentsTableUpdateCompanionBuilder,
    (FigureAssessmentRow, $$FigureAssessmentsTableReferences),
    FigureAssessmentRow,
    PrefetchHooks Function({bool figureId})>;

class $DrawingsDatabaseManager {
  final _$DrawingsDatabase _db;
  $DrawingsDatabaseManager(this._db);
  $$DrawingsTableTableManager get drawings =>
      $$DrawingsTableTableManager(_db, _db.drawings);
  $$FiguresTableTableManager get figures =>
      $$FiguresTableTableManager(_db, _db.figures);
  $$BackdropsTableTableManager get backdrops =>
      $$BackdropsTableTableManager(_db, _db.backdrops);
  $$FigureTagsTableTableManager get figureTags =>
      $$FigureTagsTableTableManager(_db, _db.figureTags);
  $$BackdropTagsTableTableManager get backdropTags =>
      $$BackdropTagsTableTableManager(_db, _db.backdropTags);
  $$FigureMetadataEntriesTableTableManager get figureMetadataEntries =>
      $$FigureMetadataEntriesTableTableManager(_db, _db.figureMetadataEntries);
  $$DrawingMetadataEntriesTableTableManager get drawingMetadataEntries =>
      $$DrawingMetadataEntriesTableTableManager(
          _db, _db.drawingMetadataEntries);
  $$DrawingAnalysesTableTableManager get drawingAnalyses =>
      $$DrawingAnalysesTableTableManager(_db, _db.drawingAnalyses);
  $$FigurePartAnalysesTableTableManager get figurePartAnalyses =>
      $$FigurePartAnalysesTableTableManager(_db, _db.figurePartAnalyses);
  $$FigureAssessmentsTableTableManager get figureAssessments =>
      $$FigureAssessmentsTableTableManager(_db, _db.figureAssessments);
}
