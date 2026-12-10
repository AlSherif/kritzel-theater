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
  static const VerificationMeta _suggestedRoleMeta =
      const VerificationMeta('suggestedRole');
  @override
  late final GeneratedColumn<String> suggestedRole = GeneratedColumn<String>(
      'suggested_role', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _speaksMeta = const VerificationMeta('speaks');
  @override
  late final GeneratedColumn<bool> speaks = GeneratedColumn<bool>(
      'speaks', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("speaks" IN (0, 1))'));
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
  @override
  List<GeneratedColumn> get $columns => [
        id,
        drawingId,
        suggestedRole,
        name,
        speaks,
        view,
        headingDeg,
        boxX,
        boxY,
        boxW,
        boxH,
        createdAt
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
    if (data.containsKey('suggested_role')) {
      context.handle(
          _suggestedRoleMeta,
          suggestedRole.isAcceptableOrUnknown(
              data['suggested_role']!, _suggestedRoleMeta));
    } else if (isInserting) {
      context.missing(_suggestedRoleMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    }
    if (data.containsKey('speaks')) {
      context.handle(_speaksMeta,
          speaks.isAcceptableOrUnknown(data['speaks']!, _speaksMeta));
    } else if (isInserting) {
      context.missing(_speaksMeta);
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
      suggestedRole: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}suggested_role'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name']),
      speaks: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}speaks'])!,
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
  final String suggestedRole;
  final String? name;
  final bool speaks;
  final String view;
  final int? headingDeg;
  final int boxX;
  final int boxY;
  final int boxW;
  final int boxH;
  final DateTime createdAt;
  const FigureRow(
      {required this.id,
      required this.drawingId,
      required this.suggestedRole,
      this.name,
      required this.speaks,
      required this.view,
      this.headingDeg,
      required this.boxX,
      required this.boxY,
      required this.boxW,
      required this.boxH,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['drawing_id'] = Variable<String>(drawingId);
    map['suggested_role'] = Variable<String>(suggestedRole);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    map['speaks'] = Variable<bool>(speaks);
    map['view'] = Variable<String>(view);
    if (!nullToAbsent || headingDeg != null) {
      map['heading_deg'] = Variable<int>(headingDeg);
    }
    map['box_x'] = Variable<int>(boxX);
    map['box_y'] = Variable<int>(boxY);
    map['box_w'] = Variable<int>(boxW);
    map['box_h'] = Variable<int>(boxH);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  FiguresCompanion toCompanion(bool nullToAbsent) {
    return FiguresCompanion(
      id: Value(id),
      drawingId: Value(drawingId),
      suggestedRole: Value(suggestedRole),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      speaks: Value(speaks),
      view: Value(view),
      headingDeg: headingDeg == null && nullToAbsent
          ? const Value.absent()
          : Value(headingDeg),
      boxX: Value(boxX),
      boxY: Value(boxY),
      boxW: Value(boxW),
      boxH: Value(boxH),
      createdAt: Value(createdAt),
    );
  }

  factory FigureRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FigureRow(
      id: serializer.fromJson<String>(json['id']),
      drawingId: serializer.fromJson<String>(json['drawingId']),
      suggestedRole: serializer.fromJson<String>(json['suggestedRole']),
      name: serializer.fromJson<String?>(json['name']),
      speaks: serializer.fromJson<bool>(json['speaks']),
      view: serializer.fromJson<String>(json['view']),
      headingDeg: serializer.fromJson<int?>(json['headingDeg']),
      boxX: serializer.fromJson<int>(json['boxX']),
      boxY: serializer.fromJson<int>(json['boxY']),
      boxW: serializer.fromJson<int>(json['boxW']),
      boxH: serializer.fromJson<int>(json['boxH']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'drawingId': serializer.toJson<String>(drawingId),
      'suggestedRole': serializer.toJson<String>(suggestedRole),
      'name': serializer.toJson<String?>(name),
      'speaks': serializer.toJson<bool>(speaks),
      'view': serializer.toJson<String>(view),
      'headingDeg': serializer.toJson<int?>(headingDeg),
      'boxX': serializer.toJson<int>(boxX),
      'boxY': serializer.toJson<int>(boxY),
      'boxW': serializer.toJson<int>(boxW),
      'boxH': serializer.toJson<int>(boxH),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  FigureRow copyWith(
          {String? id,
          String? drawingId,
          String? suggestedRole,
          Value<String?> name = const Value.absent(),
          bool? speaks,
          String? view,
          Value<int?> headingDeg = const Value.absent(),
          int? boxX,
          int? boxY,
          int? boxW,
          int? boxH,
          DateTime? createdAt}) =>
      FigureRow(
        id: id ?? this.id,
        drawingId: drawingId ?? this.drawingId,
        suggestedRole: suggestedRole ?? this.suggestedRole,
        name: name.present ? name.value : this.name,
        speaks: speaks ?? this.speaks,
        view: view ?? this.view,
        headingDeg: headingDeg.present ? headingDeg.value : this.headingDeg,
        boxX: boxX ?? this.boxX,
        boxY: boxY ?? this.boxY,
        boxW: boxW ?? this.boxW,
        boxH: boxH ?? this.boxH,
        createdAt: createdAt ?? this.createdAt,
      );
  FigureRow copyWithCompanion(FiguresCompanion data) {
    return FigureRow(
      id: data.id.present ? data.id.value : this.id,
      drawingId: data.drawingId.present ? data.drawingId.value : this.drawingId,
      suggestedRole: data.suggestedRole.present
          ? data.suggestedRole.value
          : this.suggestedRole,
      name: data.name.present ? data.name.value : this.name,
      speaks: data.speaks.present ? data.speaks.value : this.speaks,
      view: data.view.present ? data.view.value : this.view,
      headingDeg:
          data.headingDeg.present ? data.headingDeg.value : this.headingDeg,
      boxX: data.boxX.present ? data.boxX.value : this.boxX,
      boxY: data.boxY.present ? data.boxY.value : this.boxY,
      boxW: data.boxW.present ? data.boxW.value : this.boxW,
      boxH: data.boxH.present ? data.boxH.value : this.boxH,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FigureRow(')
          ..write('id: $id, ')
          ..write('drawingId: $drawingId, ')
          ..write('suggestedRole: $suggestedRole, ')
          ..write('name: $name, ')
          ..write('speaks: $speaks, ')
          ..write('view: $view, ')
          ..write('headingDeg: $headingDeg, ')
          ..write('boxX: $boxX, ')
          ..write('boxY: $boxY, ')
          ..write('boxW: $boxW, ')
          ..write('boxH: $boxH, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, drawingId, suggestedRole, name, speaks,
      view, headingDeg, boxX, boxY, boxW, boxH, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FigureRow &&
          other.id == this.id &&
          other.drawingId == this.drawingId &&
          other.suggestedRole == this.suggestedRole &&
          other.name == this.name &&
          other.speaks == this.speaks &&
          other.view == this.view &&
          other.headingDeg == this.headingDeg &&
          other.boxX == this.boxX &&
          other.boxY == this.boxY &&
          other.boxW == this.boxW &&
          other.boxH == this.boxH &&
          other.createdAt == this.createdAt);
}

class FiguresCompanion extends UpdateCompanion<FigureRow> {
  final Value<String> id;
  final Value<String> drawingId;
  final Value<String> suggestedRole;
  final Value<String?> name;
  final Value<bool> speaks;
  final Value<String> view;
  final Value<int?> headingDeg;
  final Value<int> boxX;
  final Value<int> boxY;
  final Value<int> boxW;
  final Value<int> boxH;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const FiguresCompanion({
    this.id = const Value.absent(),
    this.drawingId = const Value.absent(),
    this.suggestedRole = const Value.absent(),
    this.name = const Value.absent(),
    this.speaks = const Value.absent(),
    this.view = const Value.absent(),
    this.headingDeg = const Value.absent(),
    this.boxX = const Value.absent(),
    this.boxY = const Value.absent(),
    this.boxW = const Value.absent(),
    this.boxH = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FiguresCompanion.insert({
    required String id,
    required String drawingId,
    required String suggestedRole,
    this.name = const Value.absent(),
    required bool speaks,
    required String view,
    this.headingDeg = const Value.absent(),
    required int boxX,
    required int boxY,
    required int boxW,
    required int boxH,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        drawingId = Value(drawingId),
        suggestedRole = Value(suggestedRole),
        speaks = Value(speaks),
        view = Value(view),
        boxX = Value(boxX),
        boxY = Value(boxY),
        boxW = Value(boxW),
        boxH = Value(boxH),
        createdAt = Value(createdAt);
  static Insertable<FigureRow> custom({
    Expression<String>? id,
    Expression<String>? drawingId,
    Expression<String>? suggestedRole,
    Expression<String>? name,
    Expression<bool>? speaks,
    Expression<String>? view,
    Expression<int>? headingDeg,
    Expression<int>? boxX,
    Expression<int>? boxY,
    Expression<int>? boxW,
    Expression<int>? boxH,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (drawingId != null) 'drawing_id': drawingId,
      if (suggestedRole != null) 'suggested_role': suggestedRole,
      if (name != null) 'name': name,
      if (speaks != null) 'speaks': speaks,
      if (view != null) 'view': view,
      if (headingDeg != null) 'heading_deg': headingDeg,
      if (boxX != null) 'box_x': boxX,
      if (boxY != null) 'box_y': boxY,
      if (boxW != null) 'box_w': boxW,
      if (boxH != null) 'box_h': boxH,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FiguresCompanion copyWith(
      {Value<String>? id,
      Value<String>? drawingId,
      Value<String>? suggestedRole,
      Value<String?>? name,
      Value<bool>? speaks,
      Value<String>? view,
      Value<int?>? headingDeg,
      Value<int>? boxX,
      Value<int>? boxY,
      Value<int>? boxW,
      Value<int>? boxH,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return FiguresCompanion(
      id: id ?? this.id,
      drawingId: drawingId ?? this.drawingId,
      suggestedRole: suggestedRole ?? this.suggestedRole,
      name: name ?? this.name,
      speaks: speaks ?? this.speaks,
      view: view ?? this.view,
      headingDeg: headingDeg ?? this.headingDeg,
      boxX: boxX ?? this.boxX,
      boxY: boxY ?? this.boxY,
      boxW: boxW ?? this.boxW,
      boxH: boxH ?? this.boxH,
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
    if (drawingId.present) {
      map['drawing_id'] = Variable<String>(drawingId.value);
    }
    if (suggestedRole.present) {
      map['suggested_role'] = Variable<String>(suggestedRole.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (speaks.present) {
      map['speaks'] = Variable<bool>(speaks.value);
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
          ..write('suggestedRole: $suggestedRole, ')
          ..write('name: $name, ')
          ..write('speaks: $speaks, ')
          ..write('view: $view, ')
          ..write('headingDeg: $headingDeg, ')
          ..write('boxX: $boxX, ')
          ..write('boxY: $boxY, ')
          ..write('boxW: $boxW, ')
          ..write('boxH: $boxH, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SceneryLayoutsTable extends SceneryLayouts
    with TableInfo<$SceneryLayoutsTable, LayoutRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SceneryLayoutsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _fillJsonMeta =
      const VerificationMeta('fillJson');
  @override
  late final GeneratedColumn<String> fillJson = GeneratedColumn<String>(
      'fill_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _itemsJsonMeta =
      const VerificationMeta('itemsJson');
  @override
  late final GeneratedColumn<String> itemsJson = GeneratedColumn<String>(
      'items_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, name, fillJson, itemsJson, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scenery_layouts';
  @override
  VerificationContext validateIntegrity(Insertable<LayoutRow> instance,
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
    if (data.containsKey('fill_json')) {
      context.handle(_fillJsonMeta,
          fillJson.isAcceptableOrUnknown(data['fill_json']!, _fillJsonMeta));
    } else if (isInserting) {
      context.missing(_fillJsonMeta);
    }
    if (data.containsKey('items_json')) {
      context.handle(_itemsJsonMeta,
          itemsJson.isAcceptableOrUnknown(data['items_json']!, _itemsJsonMeta));
    } else if (isInserting) {
      context.missing(_itemsJsonMeta);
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
  LayoutRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LayoutRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name']),
      fillJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}fill_json'])!,
      itemsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}items_json'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $SceneryLayoutsTable createAlias(String alias) {
    return $SceneryLayoutsTable(attachedDatabase, alias);
  }
}

class LayoutRow extends DataClass implements Insertable<LayoutRow> {
  final String id;
  final String? name;
  final String fillJson;
  final String itemsJson;
  final DateTime createdAt;
  const LayoutRow(
      {required this.id,
      this.name,
      required this.fillJson,
      required this.itemsJson,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    map['fill_json'] = Variable<String>(fillJson);
    map['items_json'] = Variable<String>(itemsJson);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  SceneryLayoutsCompanion toCompanion(bool nullToAbsent) {
    return SceneryLayoutsCompanion(
      id: Value(id),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      fillJson: Value(fillJson),
      itemsJson: Value(itemsJson),
      createdAt: Value(createdAt),
    );
  }

  factory LayoutRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LayoutRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String?>(json['name']),
      fillJson: serializer.fromJson<String>(json['fillJson']),
      itemsJson: serializer.fromJson<String>(json['itemsJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String?>(name),
      'fillJson': serializer.toJson<String>(fillJson),
      'itemsJson': serializer.toJson<String>(itemsJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  LayoutRow copyWith(
          {String? id,
          Value<String?> name = const Value.absent(),
          String? fillJson,
          String? itemsJson,
          DateTime? createdAt}) =>
      LayoutRow(
        id: id ?? this.id,
        name: name.present ? name.value : this.name,
        fillJson: fillJson ?? this.fillJson,
        itemsJson: itemsJson ?? this.itemsJson,
        createdAt: createdAt ?? this.createdAt,
      );
  LayoutRow copyWithCompanion(SceneryLayoutsCompanion data) {
    return LayoutRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      fillJson: data.fillJson.present ? data.fillJson.value : this.fillJson,
      itemsJson: data.itemsJson.present ? data.itemsJson.value : this.itemsJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LayoutRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('fillJson: $fillJson, ')
          ..write('itemsJson: $itemsJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, fillJson, itemsJson, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LayoutRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.fillJson == this.fillJson &&
          other.itemsJson == this.itemsJson &&
          other.createdAt == this.createdAt);
}

class SceneryLayoutsCompanion extends UpdateCompanion<LayoutRow> {
  final Value<String> id;
  final Value<String?> name;
  final Value<String> fillJson;
  final Value<String> itemsJson;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const SceneryLayoutsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.fillJson = const Value.absent(),
    this.itemsJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SceneryLayoutsCompanion.insert({
    required String id,
    this.name = const Value.absent(),
    required String fillJson,
    required String itemsJson,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        fillJson = Value(fillJson),
        itemsJson = Value(itemsJson),
        createdAt = Value(createdAt);
  static Insertable<LayoutRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? fillJson,
    Expression<String>? itemsJson,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (fillJson != null) 'fill_json': fillJson,
      if (itemsJson != null) 'items_json': itemsJson,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SceneryLayoutsCompanion copyWith(
      {Value<String>? id,
      Value<String?>? name,
      Value<String>? fillJson,
      Value<String>? itemsJson,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return SceneryLayoutsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      fillJson: fillJson ?? this.fillJson,
      itemsJson: itemsJson ?? this.itemsJson,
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
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (fillJson.present) {
      map['fill_json'] = Variable<String>(fillJson.value);
    }
    if (itemsJson.present) {
      map['items_json'] = Variable<String>(itemsJson.value);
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
    return (StringBuffer('SceneryLayoutsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('fillJson: $fillJson, ')
          ..write('itemsJson: $itemsJson, ')
          ..write('createdAt: $createdAt, ')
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
  late final $SceneryLayoutsTable sceneryLayouts = $SceneryLayoutsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities =>
      [drawings, figures, sceneryLayouts];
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
    PrefetchHooks Function({bool sourceId, bool figuresRefs})> {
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
          prefetchHooksCallback: ({sourceId = false, figuresRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (figuresRefs) db.figures],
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
    PrefetchHooks Function({bool sourceId, bool figuresRefs})>;
typedef $$FiguresTableCreateCompanionBuilder = FiguresCompanion Function({
  required String id,
  required String drawingId,
  required String suggestedRole,
  Value<String?> name,
  required bool speaks,
  required String view,
  Value<int?> headingDeg,
  required int boxX,
  required int boxY,
  required int boxW,
  required int boxH,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$FiguresTableUpdateCompanionBuilder = FiguresCompanion Function({
  Value<String> id,
  Value<String> drawingId,
  Value<String> suggestedRole,
  Value<String?> name,
  Value<bool> speaks,
  Value<String> view,
  Value<int?> headingDeg,
  Value<int> boxX,
  Value<int> boxY,
  Value<int> boxW,
  Value<int> boxH,
  Value<DateTime> createdAt,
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

  ColumnFilters<String> get suggestedRole => $composableBuilder(
      column: $table.suggestedRole, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get speaks => $composableBuilder(
      column: $table.speaks, builder: (column) => ColumnFilters(column));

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

  ColumnOrderings<String> get suggestedRole => $composableBuilder(
      column: $table.suggestedRole,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get speaks => $composableBuilder(
      column: $table.speaks, builder: (column) => ColumnOrderings(column));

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

  GeneratedColumn<String> get suggestedRole => $composableBuilder(
      column: $table.suggestedRole, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<bool> get speaks =>
      $composableBuilder(column: $table.speaks, builder: (column) => column);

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
    PrefetchHooks Function({bool drawingId})> {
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
            Value<String> suggestedRole = const Value.absent(),
            Value<String?> name = const Value.absent(),
            Value<bool> speaks = const Value.absent(),
            Value<String> view = const Value.absent(),
            Value<int?> headingDeg = const Value.absent(),
            Value<int> boxX = const Value.absent(),
            Value<int> boxY = const Value.absent(),
            Value<int> boxW = const Value.absent(),
            Value<int> boxH = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              FiguresCompanion(
            id: id,
            drawingId: drawingId,
            suggestedRole: suggestedRole,
            name: name,
            speaks: speaks,
            view: view,
            headingDeg: headingDeg,
            boxX: boxX,
            boxY: boxY,
            boxW: boxW,
            boxH: boxH,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String drawingId,
            required String suggestedRole,
            Value<String?> name = const Value.absent(),
            required bool speaks,
            required String view,
            Value<int?> headingDeg = const Value.absent(),
            required int boxX,
            required int boxY,
            required int boxW,
            required int boxH,
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              FiguresCompanion.insert(
            id: id,
            drawingId: drawingId,
            suggestedRole: suggestedRole,
            name: name,
            speaks: speaks,
            view: view,
            headingDeg: headingDeg,
            boxX: boxX,
            boxY: boxY,
            boxW: boxW,
            boxH: boxH,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$FiguresTable, FigureRow>(table),
                    $$FiguresTableReferences(db, table, e)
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
                        $$FiguresTableReferences._drawingIdTable(db),
                    referencedColumn:
                        $$FiguresTableReferences._drawingIdTable(db).id,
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
    PrefetchHooks Function({bool drawingId})>;
typedef $$SceneryLayoutsTableCreateCompanionBuilder = SceneryLayoutsCompanion
    Function({
  required String id,
  Value<String?> name,
  required String fillJson,
  required String itemsJson,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$SceneryLayoutsTableUpdateCompanionBuilder = SceneryLayoutsCompanion
    Function({
  Value<String> id,
  Value<String?> name,
  Value<String> fillJson,
  Value<String> itemsJson,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$SceneryLayoutsTableFilterComposer
    extends Composer<_$DrawingsDatabase, $SceneryLayoutsTable> {
  $$SceneryLayoutsTableFilterComposer({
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

  ColumnFilters<String> get fillJson => $composableBuilder(
      column: $table.fillJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get itemsJson => $composableBuilder(
      column: $table.itemsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$SceneryLayoutsTableOrderingComposer
    extends Composer<_$DrawingsDatabase, $SceneryLayoutsTable> {
  $$SceneryLayoutsTableOrderingComposer({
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

  ColumnOrderings<String> get fillJson => $composableBuilder(
      column: $table.fillJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get itemsJson => $composableBuilder(
      column: $table.itemsJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$SceneryLayoutsTableAnnotationComposer
    extends Composer<_$DrawingsDatabase, $SceneryLayoutsTable> {
  $$SceneryLayoutsTableAnnotationComposer({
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

  GeneratedColumn<String> get fillJson =>
      $composableBuilder(column: $table.fillJson, builder: (column) => column);

  GeneratedColumn<String> get itemsJson =>
      $composableBuilder(column: $table.itemsJson, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$SceneryLayoutsTableTableManager extends RootTableManager<
    _$DrawingsDatabase,
    $SceneryLayoutsTable,
    LayoutRow,
    $$SceneryLayoutsTableFilterComposer,
    $$SceneryLayoutsTableOrderingComposer,
    $$SceneryLayoutsTableAnnotationComposer,
    $$SceneryLayoutsTableCreateCompanionBuilder,
    $$SceneryLayoutsTableUpdateCompanionBuilder,
    (
      LayoutRow,
      BaseReferences<_$DrawingsDatabase, $SceneryLayoutsTable, LayoutRow>
    ),
    LayoutRow,
    PrefetchHooks Function()> {
  $$SceneryLayoutsTableTableManager(
      _$DrawingsDatabase db, $SceneryLayoutsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SceneryLayoutsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SceneryLayoutsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SceneryLayoutsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> name = const Value.absent(),
            Value<String> fillJson = const Value.absent(),
            Value<String> itemsJson = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SceneryLayoutsCompanion(
            id: id,
            name: name,
            fillJson: fillJson,
            itemsJson: itemsJson,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> name = const Value.absent(),
            required String fillJson,
            required String itemsJson,
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              SceneryLayoutsCompanion.insert(
            id: id,
            name: name,
            fillJson: fillJson,
            itemsJson: itemsJson,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$SceneryLayoutsTable, LayoutRow>(table),
                    BaseReferences<_$DrawingsDatabase, $SceneryLayoutsTable,
                        LayoutRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SceneryLayoutsTableProcessedTableManager = ProcessedTableManager<
    _$DrawingsDatabase,
    $SceneryLayoutsTable,
    LayoutRow,
    $$SceneryLayoutsTableFilterComposer,
    $$SceneryLayoutsTableOrderingComposer,
    $$SceneryLayoutsTableAnnotationComposer,
    $$SceneryLayoutsTableCreateCompanionBuilder,
    $$SceneryLayoutsTableUpdateCompanionBuilder,
    (
      LayoutRow,
      BaseReferences<_$DrawingsDatabase, $SceneryLayoutsTable, LayoutRow>
    ),
    LayoutRow,
    PrefetchHooks Function()>;

class $DrawingsDatabaseManager {
  final _$DrawingsDatabase _db;
  $DrawingsDatabaseManager(this._db);
  $$DrawingsTableTableManager get drawings =>
      $$DrawingsTableTableManager(_db, _db.drawings);
  $$FiguresTableTableManager get figures =>
      $$FiguresTableTableManager(_db, _db.figures);
  $$SceneryLayoutsTableTableManager get sceneryLayouts =>
      $$SceneryLayoutsTableTableManager(_db, _db.sceneryLayouts);
}
