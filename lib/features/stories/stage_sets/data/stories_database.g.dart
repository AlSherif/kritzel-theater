// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'stories_database.dart';

// ignore_for_file: type=lint
class $StageSetsTable extends StageSets
    with TableInfo<$StageSetsTable, StageSetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StageSetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _settingMeta =
      const VerificationMeta('setting');
  @override
  late final GeneratedColumn<String> setting = GeneratedColumn<String>(
      'setting', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _screensJsonMeta =
      const VerificationMeta('screensJson');
  @override
  late final GeneratedColumn<String> screensJson = GeneratedColumn<String>(
      'screens_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _screensVersionMeta =
      const VerificationMeta('screensVersion');
  @override
  late final GeneratedColumn<int> screensVersion = GeneratedColumn<int>(
      'screens_version', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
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
  List<GeneratedColumn> get $columns =>
      [id, title, setting, screensJson, screensVersion, createdAt, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stage_sets';
  @override
  VerificationContext validateIntegrity(Insertable<StageSetRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    }
    if (data.containsKey('setting')) {
      context.handle(_settingMeta,
          setting.isAcceptableOrUnknown(data['setting']!, _settingMeta));
    }
    if (data.containsKey('screens_json')) {
      context.handle(
          _screensJsonMeta,
          screensJson.isAcceptableOrUnknown(
              data['screens_json']!, _screensJsonMeta));
    } else if (isInserting) {
      context.missing(_screensJsonMeta);
    }
    if (data.containsKey('screens_version')) {
      context.handle(
          _screensVersionMeta,
          screensVersion.isAcceptableOrUnknown(
              data['screens_version']!, _screensVersionMeta));
    } else if (isInserting) {
      context.missing(_screensVersionMeta);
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
  StageSetRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StageSetRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title']),
      setting: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}setting']),
      screensJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}screens_json'])!,
      screensVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}screens_version'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $StageSetsTable createAlias(String alias) {
    return $StageSetsTable(attachedDatabase, alias);
  }
}

class StageSetRow extends DataClass implements Insertable<StageSetRow> {
  final String id;
  final String? title;
  final String? setting;
  final String screensJson;
  final int screensVersion;
  final DateTime createdAt;
  final DateTime updatedAt;
  const StageSetRow(
      {required this.id,
      this.title,
      this.setting,
      required this.screensJson,
      required this.screensVersion,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    if (!nullToAbsent || setting != null) {
      map['setting'] = Variable<String>(setting);
    }
    map['screens_json'] = Variable<String>(screensJson);
    map['screens_version'] = Variable<int>(screensVersion);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StageSetsCompanion toCompanion(bool nullToAbsent) {
    return StageSetsCompanion(
      id: Value(id),
      title:
          title == null && nullToAbsent ? const Value.absent() : Value(title),
      setting: setting == null && nullToAbsent
          ? const Value.absent()
          : Value(setting),
      screensJson: Value(screensJson),
      screensVersion: Value(screensVersion),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory StageSetRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StageSetRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String?>(json['title']),
      setting: serializer.fromJson<String?>(json['setting']),
      screensJson: serializer.fromJson<String>(json['screensJson']),
      screensVersion: serializer.fromJson<int>(json['screensVersion']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String?>(title),
      'setting': serializer.toJson<String?>(setting),
      'screensJson': serializer.toJson<String>(screensJson),
      'screensVersion': serializer.toJson<int>(screensVersion),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StageSetRow copyWith(
          {String? id,
          Value<String?> title = const Value.absent(),
          Value<String?> setting = const Value.absent(),
          String? screensJson,
          int? screensVersion,
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      StageSetRow(
        id: id ?? this.id,
        title: title.present ? title.value : this.title,
        setting: setting.present ? setting.value : this.setting,
        screensJson: screensJson ?? this.screensJson,
        screensVersion: screensVersion ?? this.screensVersion,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  StageSetRow copyWithCompanion(StageSetsCompanion data) {
    return StageSetRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      setting: data.setting.present ? data.setting.value : this.setting,
      screensJson:
          data.screensJson.present ? data.screensJson.value : this.screensJson,
      screensVersion: data.screensVersion.present
          ? data.screensVersion.value
          : this.screensVersion,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StageSetRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('setting: $setting, ')
          ..write('screensJson: $screensJson, ')
          ..write('screensVersion: $screensVersion, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, title, setting, screensJson, screensVersion, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StageSetRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.setting == this.setting &&
          other.screensJson == this.screensJson &&
          other.screensVersion == this.screensVersion &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class StageSetsCompanion extends UpdateCompanion<StageSetRow> {
  final Value<String> id;
  final Value<String?> title;
  final Value<String?> setting;
  final Value<String> screensJson;
  final Value<int> screensVersion;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StageSetsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.setting = const Value.absent(),
    this.screensJson = const Value.absent(),
    this.screensVersion = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StageSetsCompanion.insert({
    required String id,
    this.title = const Value.absent(),
    this.setting = const Value.absent(),
    required String screensJson,
    required int screensVersion,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        screensJson = Value(screensJson),
        screensVersion = Value(screensVersion),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt);
  static Insertable<StageSetRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? setting,
    Expression<String>? screensJson,
    Expression<int>? screensVersion,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (setting != null) 'setting': setting,
      if (screensJson != null) 'screens_json': screensJson,
      if (screensVersion != null) 'screens_version': screensVersion,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StageSetsCompanion copyWith(
      {Value<String>? id,
      Value<String?>? title,
      Value<String?>? setting,
      Value<String>? screensJson,
      Value<int>? screensVersion,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return StageSetsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      setting: setting ?? this.setting,
      screensJson: screensJson ?? this.screensJson,
      screensVersion: screensVersion ?? this.screensVersion,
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
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (setting.present) {
      map['setting'] = Variable<String>(setting.value);
    }
    if (screensJson.present) {
      map['screens_json'] = Variable<String>(screensJson.value);
    }
    if (screensVersion.present) {
      map['screens_version'] = Variable<int>(screensVersion.value);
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
    return (StringBuffer('StageSetsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('setting: $setting, ')
          ..write('screensJson: $screensJson, ')
          ..write('screensVersion: $screensVersion, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StageSetTagsTable extends StageSetTags
    with TableInfo<$StageSetTagsTable, StageSetTagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StageSetTagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _stageSetIdMeta =
      const VerificationMeta('stageSetId');
  @override
  late final GeneratedColumn<String> stageSetId = GeneratedColumn<String>(
      'stage_set_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES stage_sets (id) ON DELETE CASCADE'));
  static const VerificationMeta _tagMeta = const VerificationMeta('tag');
  @override
  late final GeneratedColumn<String> tag = GeneratedColumn<String>(
      'tag', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [stageSetId, tag];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stage_set_tags';
  @override
  VerificationContext validateIntegrity(Insertable<StageSetTagRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('stage_set_id')) {
      context.handle(
          _stageSetIdMeta,
          stageSetId.isAcceptableOrUnknown(
              data['stage_set_id']!, _stageSetIdMeta));
    } else if (isInserting) {
      context.missing(_stageSetIdMeta);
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
  Set<GeneratedColumn> get $primaryKey => {stageSetId, tag};
  @override
  StageSetTagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StageSetTagRow(
      stageSetId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}stage_set_id'])!,
      tag: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tag'])!,
    );
  }

  @override
  $StageSetTagsTable createAlias(String alias) {
    return $StageSetTagsTable(attachedDatabase, alias);
  }
}

class StageSetTagRow extends DataClass implements Insertable<StageSetTagRow> {
  final String stageSetId;
  final String tag;
  const StageSetTagRow({required this.stageSetId, required this.tag});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['stage_set_id'] = Variable<String>(stageSetId);
    map['tag'] = Variable<String>(tag);
    return map;
  }

  StageSetTagsCompanion toCompanion(bool nullToAbsent) {
    return StageSetTagsCompanion(
      stageSetId: Value(stageSetId),
      tag: Value(tag),
    );
  }

  factory StageSetTagRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StageSetTagRow(
      stageSetId: serializer.fromJson<String>(json['stageSetId']),
      tag: serializer.fromJson<String>(json['tag']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'stageSetId': serializer.toJson<String>(stageSetId),
      'tag': serializer.toJson<String>(tag),
    };
  }

  StageSetTagRow copyWith({String? stageSetId, String? tag}) => StageSetTagRow(
        stageSetId: stageSetId ?? this.stageSetId,
        tag: tag ?? this.tag,
      );
  StageSetTagRow copyWithCompanion(StageSetTagsCompanion data) {
    return StageSetTagRow(
      stageSetId:
          data.stageSetId.present ? data.stageSetId.value : this.stageSetId,
      tag: data.tag.present ? data.tag.value : this.tag,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StageSetTagRow(')
          ..write('stageSetId: $stageSetId, ')
          ..write('tag: $tag')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(stageSetId, tag);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StageSetTagRow &&
          other.stageSetId == this.stageSetId &&
          other.tag == this.tag);
}

class StageSetTagsCompanion extends UpdateCompanion<StageSetTagRow> {
  final Value<String> stageSetId;
  final Value<String> tag;
  final Value<int> rowid;
  const StageSetTagsCompanion({
    this.stageSetId = const Value.absent(),
    this.tag = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StageSetTagsCompanion.insert({
    required String stageSetId,
    required String tag,
    this.rowid = const Value.absent(),
  })  : stageSetId = Value(stageSetId),
        tag = Value(tag);
  static Insertable<StageSetTagRow> custom({
    Expression<String>? stageSetId,
    Expression<String>? tag,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (stageSetId != null) 'stage_set_id': stageSetId,
      if (tag != null) 'tag': tag,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StageSetTagsCompanion copyWith(
      {Value<String>? stageSetId, Value<String>? tag, Value<int>? rowid}) {
    return StageSetTagsCompanion(
      stageSetId: stageSetId ?? this.stageSetId,
      tag: tag ?? this.tag,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (stageSetId.present) {
      map['stage_set_id'] = Variable<String>(stageSetId.value);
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
    return (StringBuffer('StageSetTagsCompanion(')
          ..write('stageSetId: $stageSetId, ')
          ..write('tag: $tag, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StageSetFlatEntriesTable extends StageSetFlatEntries
    with TableInfo<$StageSetFlatEntriesTable, StageSetFlatRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StageSetFlatEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _stageSetIdMeta =
      const VerificationMeta('stageSetId');
  @override
  late final GeneratedColumn<String> stageSetId = GeneratedColumn<String>(
      'stage_set_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES stage_sets (id) ON DELETE CASCADE'));
  static const VerificationMeta _screenIdMeta =
      const VerificationMeta('screenId');
  @override
  late final GeneratedColumn<String> screenId = GeneratedColumn<String>(
      'screen_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _slotMeta = const VerificationMeta('slot');
  @override
  late final GeneratedColumn<String> slot = GeneratedColumn<String>(
      'slot', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _recipeJsonMeta =
      const VerificationMeta('recipeJson');
  @override
  late final GeneratedColumn<String> recipeJson = GeneratedColumn<String>(
      'recipe_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, stageSetId, screenId, slot, recipeJson];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stage_set_flats';
  @override
  VerificationContext validateIntegrity(Insertable<StageSetFlatRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('stage_set_id')) {
      context.handle(
          _stageSetIdMeta,
          stageSetId.isAcceptableOrUnknown(
              data['stage_set_id']!, _stageSetIdMeta));
    } else if (isInserting) {
      context.missing(_stageSetIdMeta);
    }
    if (data.containsKey('screen_id')) {
      context.handle(_screenIdMeta,
          screenId.isAcceptableOrUnknown(data['screen_id']!, _screenIdMeta));
    } else if (isInserting) {
      context.missing(_screenIdMeta);
    }
    if (data.containsKey('slot')) {
      context.handle(
          _slotMeta, slot.isAcceptableOrUnknown(data['slot']!, _slotMeta));
    } else if (isInserting) {
      context.missing(_slotMeta);
    }
    if (data.containsKey('recipe_json')) {
      context.handle(
          _recipeJsonMeta,
          recipeJson.isAcceptableOrUnknown(
              data['recipe_json']!, _recipeJsonMeta));
    } else if (isInserting) {
      context.missing(_recipeJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {stageSetId, screenId, slot},
      ];
  @override
  StageSetFlatRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StageSetFlatRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      stageSetId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}stage_set_id'])!,
      screenId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}screen_id'])!,
      slot: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}slot'])!,
      recipeJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}recipe_json'])!,
    );
  }

  @override
  $StageSetFlatEntriesTable createAlias(String alias) {
    return $StageSetFlatEntriesTable(attachedDatabase, alias);
  }
}

class StageSetFlatRow extends DataClass implements Insertable<StageSetFlatRow> {
  final String id;
  final String stageSetId;
  final String screenId;
  final String slot;
  final String recipeJson;
  const StageSetFlatRow(
      {required this.id,
      required this.stageSetId,
      required this.screenId,
      required this.slot,
      required this.recipeJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['stage_set_id'] = Variable<String>(stageSetId);
    map['screen_id'] = Variable<String>(screenId);
    map['slot'] = Variable<String>(slot);
    map['recipe_json'] = Variable<String>(recipeJson);
    return map;
  }

  StageSetFlatEntriesCompanion toCompanion(bool nullToAbsent) {
    return StageSetFlatEntriesCompanion(
      id: Value(id),
      stageSetId: Value(stageSetId),
      screenId: Value(screenId),
      slot: Value(slot),
      recipeJson: Value(recipeJson),
    );
  }

  factory StageSetFlatRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StageSetFlatRow(
      id: serializer.fromJson<String>(json['id']),
      stageSetId: serializer.fromJson<String>(json['stageSetId']),
      screenId: serializer.fromJson<String>(json['screenId']),
      slot: serializer.fromJson<String>(json['slot']),
      recipeJson: serializer.fromJson<String>(json['recipeJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'stageSetId': serializer.toJson<String>(stageSetId),
      'screenId': serializer.toJson<String>(screenId),
      'slot': serializer.toJson<String>(slot),
      'recipeJson': serializer.toJson<String>(recipeJson),
    };
  }

  StageSetFlatRow copyWith(
          {String? id,
          String? stageSetId,
          String? screenId,
          String? slot,
          String? recipeJson}) =>
      StageSetFlatRow(
        id: id ?? this.id,
        stageSetId: stageSetId ?? this.stageSetId,
        screenId: screenId ?? this.screenId,
        slot: slot ?? this.slot,
        recipeJson: recipeJson ?? this.recipeJson,
      );
  StageSetFlatRow copyWithCompanion(StageSetFlatEntriesCompanion data) {
    return StageSetFlatRow(
      id: data.id.present ? data.id.value : this.id,
      stageSetId:
          data.stageSetId.present ? data.stageSetId.value : this.stageSetId,
      screenId: data.screenId.present ? data.screenId.value : this.screenId,
      slot: data.slot.present ? data.slot.value : this.slot,
      recipeJson:
          data.recipeJson.present ? data.recipeJson.value : this.recipeJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StageSetFlatRow(')
          ..write('id: $id, ')
          ..write('stageSetId: $stageSetId, ')
          ..write('screenId: $screenId, ')
          ..write('slot: $slot, ')
          ..write('recipeJson: $recipeJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, stageSetId, screenId, slot, recipeJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StageSetFlatRow &&
          other.id == this.id &&
          other.stageSetId == this.stageSetId &&
          other.screenId == this.screenId &&
          other.slot == this.slot &&
          other.recipeJson == this.recipeJson);
}

class StageSetFlatEntriesCompanion extends UpdateCompanion<StageSetFlatRow> {
  final Value<String> id;
  final Value<String> stageSetId;
  final Value<String> screenId;
  final Value<String> slot;
  final Value<String> recipeJson;
  final Value<int> rowid;
  const StageSetFlatEntriesCompanion({
    this.id = const Value.absent(),
    this.stageSetId = const Value.absent(),
    this.screenId = const Value.absent(),
    this.slot = const Value.absent(),
    this.recipeJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StageSetFlatEntriesCompanion.insert({
    required String id,
    required String stageSetId,
    required String screenId,
    required String slot,
    required String recipeJson,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        stageSetId = Value(stageSetId),
        screenId = Value(screenId),
        slot = Value(slot),
        recipeJson = Value(recipeJson);
  static Insertable<StageSetFlatRow> custom({
    Expression<String>? id,
    Expression<String>? stageSetId,
    Expression<String>? screenId,
    Expression<String>? slot,
    Expression<String>? recipeJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (stageSetId != null) 'stage_set_id': stageSetId,
      if (screenId != null) 'screen_id': screenId,
      if (slot != null) 'slot': slot,
      if (recipeJson != null) 'recipe_json': recipeJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StageSetFlatEntriesCompanion copyWith(
      {Value<String>? id,
      Value<String>? stageSetId,
      Value<String>? screenId,
      Value<String>? slot,
      Value<String>? recipeJson,
      Value<int>? rowid}) {
    return StageSetFlatEntriesCompanion(
      id: id ?? this.id,
      stageSetId: stageSetId ?? this.stageSetId,
      screenId: screenId ?? this.screenId,
      slot: slot ?? this.slot,
      recipeJson: recipeJson ?? this.recipeJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (stageSetId.present) {
      map['stage_set_id'] = Variable<String>(stageSetId.value);
    }
    if (screenId.present) {
      map['screen_id'] = Variable<String>(screenId.value);
    }
    if (slot.present) {
      map['slot'] = Variable<String>(slot.value);
    }
    if (recipeJson.present) {
      map['recipe_json'] = Variable<String>(recipeJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StageSetFlatEntriesCompanion(')
          ..write('id: $id, ')
          ..write('stageSetId: $stageSetId, ')
          ..write('screenId: $screenId, ')
          ..write('slot: $slot, ')
          ..write('recipeJson: $recipeJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StageSetDescriptionsTable extends StageSetDescriptions
    with TableInfo<$StageSetDescriptionsTable, StageSetDescriptionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StageSetDescriptionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _stageSetIdMeta =
      const VerificationMeta('stageSetId');
  @override
  late final GeneratedColumn<String> stageSetId = GeneratedColumn<String>(
      'stage_set_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES stage_sets (id) ON DELETE CASCADE'));
  static const VerificationMeta _descriptionJsonMeta =
      const VerificationMeta('descriptionJson');
  @override
  late final GeneratedColumn<String> descriptionJson = GeneratedColumn<String>(
      'description_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _versionMeta =
      const VerificationMeta('version');
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
      'version', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
      'source', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _familyEditedMeta =
      const VerificationMeta('familyEdited');
  @override
  late final GeneratedColumn<String> familyEdited = GeneratedColumn<String>(
      'family_edited', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _analysedAtMeta =
      const VerificationMeta('analysedAt');
  @override
  late final GeneratedColumn<DateTime> analysedAt = GeneratedColumn<DateTime>(
      'analysed_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
      'model', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _appliedJsonMeta =
      const VerificationMeta('appliedJson');
  @override
  late final GeneratedColumn<String> appliedJson = GeneratedColumn<String>(
      'applied_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        stageSetId,
        descriptionJson,
        version,
        source,
        familyEdited,
        analysedAt,
        model,
        appliedJson
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stage_set_descriptions';
  @override
  VerificationContext validateIntegrity(
      Insertable<StageSetDescriptionRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('stage_set_id')) {
      context.handle(
          _stageSetIdMeta,
          stageSetId.isAcceptableOrUnknown(
              data['stage_set_id']!, _stageSetIdMeta));
    } else if (isInserting) {
      context.missing(_stageSetIdMeta);
    }
    if (data.containsKey('description_json')) {
      context.handle(
          _descriptionJsonMeta,
          descriptionJson.isAcceptableOrUnknown(
              data['description_json']!, _descriptionJsonMeta));
    } else if (isInserting) {
      context.missing(_descriptionJsonMeta);
    }
    if (data.containsKey('version')) {
      context.handle(_versionMeta,
          version.isAcceptableOrUnknown(data['version']!, _versionMeta));
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('source')) {
      context.handle(_sourceMeta,
          source.isAcceptableOrUnknown(data['source']!, _sourceMeta));
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('family_edited')) {
      context.handle(
          _familyEditedMeta,
          familyEdited.isAcceptableOrUnknown(
              data['family_edited']!, _familyEditedMeta));
    }
    if (data.containsKey('analysed_at')) {
      context.handle(
          _analysedAtMeta,
          analysedAt.isAcceptableOrUnknown(
              data['analysed_at']!, _analysedAtMeta));
    }
    if (data.containsKey('model')) {
      context.handle(
          _modelMeta, model.isAcceptableOrUnknown(data['model']!, _modelMeta));
    }
    if (data.containsKey('applied_json')) {
      context.handle(
          _appliedJsonMeta,
          appliedJson.isAcceptableOrUnknown(
              data['applied_json']!, _appliedJsonMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {stageSetId};
  @override
  StageSetDescriptionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StageSetDescriptionRow(
      stageSetId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}stage_set_id'])!,
      descriptionJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}description_json'])!,
      version: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}version'])!,
      source: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source'])!,
      familyEdited: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}family_edited'])!,
      analysedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}analysed_at']),
      model: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model']),
      appliedJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}applied_json']),
    );
  }

  @override
  $StageSetDescriptionsTable createAlias(String alias) {
    return $StageSetDescriptionsTable(attachedDatabase, alias);
  }
}

class StageSetDescriptionRow extends DataClass
    implements Insertable<StageSetDescriptionRow> {
  final String stageSetId;
  final String descriptionJson;
  final int version;

  /// Who wrote it first: `ai` or `family`.
  final String source;
  final String familyEdited;
  final DateTime? analysedAt;
  final String? model;
  final String? appliedJson;
  const StageSetDescriptionRow(
      {required this.stageSetId,
      required this.descriptionJson,
      required this.version,
      required this.source,
      required this.familyEdited,
      this.analysedAt,
      this.model,
      this.appliedJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['stage_set_id'] = Variable<String>(stageSetId);
    map['description_json'] = Variable<String>(descriptionJson);
    map['version'] = Variable<int>(version);
    map['source'] = Variable<String>(source);
    map['family_edited'] = Variable<String>(familyEdited);
    if (!nullToAbsent || analysedAt != null) {
      map['analysed_at'] = Variable<DateTime>(analysedAt);
    }
    if (!nullToAbsent || model != null) {
      map['model'] = Variable<String>(model);
    }
    if (!nullToAbsent || appliedJson != null) {
      map['applied_json'] = Variable<String>(appliedJson);
    }
    return map;
  }

  StageSetDescriptionsCompanion toCompanion(bool nullToAbsent) {
    return StageSetDescriptionsCompanion(
      stageSetId: Value(stageSetId),
      descriptionJson: Value(descriptionJson),
      version: Value(version),
      source: Value(source),
      familyEdited: Value(familyEdited),
      analysedAt: analysedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(analysedAt),
      model:
          model == null && nullToAbsent ? const Value.absent() : Value(model),
      appliedJson: appliedJson == null && nullToAbsent
          ? const Value.absent()
          : Value(appliedJson),
    );
  }

  factory StageSetDescriptionRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StageSetDescriptionRow(
      stageSetId: serializer.fromJson<String>(json['stageSetId']),
      descriptionJson: serializer.fromJson<String>(json['descriptionJson']),
      version: serializer.fromJson<int>(json['version']),
      source: serializer.fromJson<String>(json['source']),
      familyEdited: serializer.fromJson<String>(json['familyEdited']),
      analysedAt: serializer.fromJson<DateTime?>(json['analysedAt']),
      model: serializer.fromJson<String?>(json['model']),
      appliedJson: serializer.fromJson<String?>(json['appliedJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'stageSetId': serializer.toJson<String>(stageSetId),
      'descriptionJson': serializer.toJson<String>(descriptionJson),
      'version': serializer.toJson<int>(version),
      'source': serializer.toJson<String>(source),
      'familyEdited': serializer.toJson<String>(familyEdited),
      'analysedAt': serializer.toJson<DateTime?>(analysedAt),
      'model': serializer.toJson<String?>(model),
      'appliedJson': serializer.toJson<String?>(appliedJson),
    };
  }

  StageSetDescriptionRow copyWith(
          {String? stageSetId,
          String? descriptionJson,
          int? version,
          String? source,
          String? familyEdited,
          Value<DateTime?> analysedAt = const Value.absent(),
          Value<String?> model = const Value.absent(),
          Value<String?> appliedJson = const Value.absent()}) =>
      StageSetDescriptionRow(
        stageSetId: stageSetId ?? this.stageSetId,
        descriptionJson: descriptionJson ?? this.descriptionJson,
        version: version ?? this.version,
        source: source ?? this.source,
        familyEdited: familyEdited ?? this.familyEdited,
        analysedAt: analysedAt.present ? analysedAt.value : this.analysedAt,
        model: model.present ? model.value : this.model,
        appliedJson: appliedJson.present ? appliedJson.value : this.appliedJson,
      );
  StageSetDescriptionRow copyWithCompanion(StageSetDescriptionsCompanion data) {
    return StageSetDescriptionRow(
      stageSetId:
          data.stageSetId.present ? data.stageSetId.value : this.stageSetId,
      descriptionJson: data.descriptionJson.present
          ? data.descriptionJson.value
          : this.descriptionJson,
      version: data.version.present ? data.version.value : this.version,
      source: data.source.present ? data.source.value : this.source,
      familyEdited: data.familyEdited.present
          ? data.familyEdited.value
          : this.familyEdited,
      analysedAt:
          data.analysedAt.present ? data.analysedAt.value : this.analysedAt,
      model: data.model.present ? data.model.value : this.model,
      appliedJson:
          data.appliedJson.present ? data.appliedJson.value : this.appliedJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StageSetDescriptionRow(')
          ..write('stageSetId: $stageSetId, ')
          ..write('descriptionJson: $descriptionJson, ')
          ..write('version: $version, ')
          ..write('source: $source, ')
          ..write('familyEdited: $familyEdited, ')
          ..write('analysedAt: $analysedAt, ')
          ..write('model: $model, ')
          ..write('appliedJson: $appliedJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(stageSetId, descriptionJson, version, source,
      familyEdited, analysedAt, model, appliedJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StageSetDescriptionRow &&
          other.stageSetId == this.stageSetId &&
          other.descriptionJson == this.descriptionJson &&
          other.version == this.version &&
          other.source == this.source &&
          other.familyEdited == this.familyEdited &&
          other.analysedAt == this.analysedAt &&
          other.model == this.model &&
          other.appliedJson == this.appliedJson);
}

class StageSetDescriptionsCompanion
    extends UpdateCompanion<StageSetDescriptionRow> {
  final Value<String> stageSetId;
  final Value<String> descriptionJson;
  final Value<int> version;
  final Value<String> source;
  final Value<String> familyEdited;
  final Value<DateTime?> analysedAt;
  final Value<String?> model;
  final Value<String?> appliedJson;
  final Value<int> rowid;
  const StageSetDescriptionsCompanion({
    this.stageSetId = const Value.absent(),
    this.descriptionJson = const Value.absent(),
    this.version = const Value.absent(),
    this.source = const Value.absent(),
    this.familyEdited = const Value.absent(),
    this.analysedAt = const Value.absent(),
    this.model = const Value.absent(),
    this.appliedJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StageSetDescriptionsCompanion.insert({
    required String stageSetId,
    required String descriptionJson,
    required int version,
    required String source,
    this.familyEdited = const Value.absent(),
    this.analysedAt = const Value.absent(),
    this.model = const Value.absent(),
    this.appliedJson = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : stageSetId = Value(stageSetId),
        descriptionJson = Value(descriptionJson),
        version = Value(version),
        source = Value(source);
  static Insertable<StageSetDescriptionRow> custom({
    Expression<String>? stageSetId,
    Expression<String>? descriptionJson,
    Expression<int>? version,
    Expression<String>? source,
    Expression<String>? familyEdited,
    Expression<DateTime>? analysedAt,
    Expression<String>? model,
    Expression<String>? appliedJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (stageSetId != null) 'stage_set_id': stageSetId,
      if (descriptionJson != null) 'description_json': descriptionJson,
      if (version != null) 'version': version,
      if (source != null) 'source': source,
      if (familyEdited != null) 'family_edited': familyEdited,
      if (analysedAt != null) 'analysed_at': analysedAt,
      if (model != null) 'model': model,
      if (appliedJson != null) 'applied_json': appliedJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StageSetDescriptionsCompanion copyWith(
      {Value<String>? stageSetId,
      Value<String>? descriptionJson,
      Value<int>? version,
      Value<String>? source,
      Value<String>? familyEdited,
      Value<DateTime?>? analysedAt,
      Value<String?>? model,
      Value<String?>? appliedJson,
      Value<int>? rowid}) {
    return StageSetDescriptionsCompanion(
      stageSetId: stageSetId ?? this.stageSetId,
      descriptionJson: descriptionJson ?? this.descriptionJson,
      version: version ?? this.version,
      source: source ?? this.source,
      familyEdited: familyEdited ?? this.familyEdited,
      analysedAt: analysedAt ?? this.analysedAt,
      model: model ?? this.model,
      appliedJson: appliedJson ?? this.appliedJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (stageSetId.present) {
      map['stage_set_id'] = Variable<String>(stageSetId.value);
    }
    if (descriptionJson.present) {
      map['description_json'] = Variable<String>(descriptionJson.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (familyEdited.present) {
      map['family_edited'] = Variable<String>(familyEdited.value);
    }
    if (analysedAt.present) {
      map['analysed_at'] = Variable<DateTime>(analysedAt.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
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
    return (StringBuffer('StageSetDescriptionsCompanion(')
          ..write('stageSetId: $stageSetId, ')
          ..write('descriptionJson: $descriptionJson, ')
          ..write('version: $version, ')
          ..write('source: $source, ')
          ..write('familyEdited: $familyEdited, ')
          ..write('analysedAt: $analysedAt, ')
          ..write('model: $model, ')
          ..write('appliedJson: $appliedJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoriesTable extends Stories with TableInfo<$StoriesTable, StoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _languageMeta =
      const VerificationMeta('language');
  @override
  late final GeneratedColumn<String> language = GeneratedColumn<String>(
      'language', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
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
  static const VerificationMeta _documentJsonMeta =
      const VerificationMeta('documentJson');
  @override
  late final GeneratedColumn<String> documentJson = GeneratedColumn<String>(
      'document_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _formatVersionMeta =
      const VerificationMeta('formatVersion');
  @override
  late final GeneratedColumn<int> formatVersion = GeneratedColumn<int>(
      'format_version', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _marksMeta = const VerificationMeta('marks');
  @override
  late final GeneratedColumn<String> marks = GeneratedColumn<String>(
      'marks', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _basedOnMeta =
      const VerificationMeta('basedOn');
  @override
  late final GeneratedColumn<String> basedOn = GeneratedColumn<String>(
      'based_on', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        title,
        language,
        createdAt,
        updatedAt,
        documentJson,
        formatVersion,
        marks,
        basedOn
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stories';
  @override
  VerificationContext validateIntegrity(Insertable<StoryRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('language')) {
      context.handle(_languageMeta,
          language.isAcceptableOrUnknown(data['language']!, _languageMeta));
    } else if (isInserting) {
      context.missing(_languageMeta);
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
    if (data.containsKey('document_json')) {
      context.handle(
          _documentJsonMeta,
          documentJson.isAcceptableOrUnknown(
              data['document_json']!, _documentJsonMeta));
    } else if (isInserting) {
      context.missing(_documentJsonMeta);
    }
    if (data.containsKey('format_version')) {
      context.handle(
          _formatVersionMeta,
          formatVersion.isAcceptableOrUnknown(
              data['format_version']!, _formatVersionMeta));
    } else if (isInserting) {
      context.missing(_formatVersionMeta);
    }
    if (data.containsKey('marks')) {
      context.handle(
          _marksMeta, marks.isAcceptableOrUnknown(data['marks']!, _marksMeta));
    }
    if (data.containsKey('based_on')) {
      context.handle(_basedOnMeta,
          basedOn.isAcceptableOrUnknown(data['based_on']!, _basedOnMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoryRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      language: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}language'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      documentJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}document_json'])!,
      formatVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}format_version'])!,
      marks: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}marks'])!,
      basedOn: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}based_on']),
    );
  }

  @override
  $StoriesTable createAlias(String alias) {
    return $StoriesTable(attachedDatabase, alias);
  }
}

class StoryRow extends DataClass implements Insertable<StoryRow> {
  final String id;
  final String title;
  final String language;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String documentJson;
  final int formatVersion;

  /// The story's system marks (schema 4, plan prompt-screen): their names, sorted and
  /// comma-separated (`draft`, `draft,sample`); empty for none. A copy from the document for
  /// listing and filtering, like the title.
  final String marks;

  /// The story it was based on (schema 4): a copy of the document's `basedOn`; null for a first
  /// version.
  final String? basedOn;
  const StoryRow(
      {required this.id,
      required this.title,
      required this.language,
      required this.createdAt,
      required this.updatedAt,
      required this.documentJson,
      required this.formatVersion,
      required this.marks,
      this.basedOn});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['language'] = Variable<String>(language);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['document_json'] = Variable<String>(documentJson);
    map['format_version'] = Variable<int>(formatVersion);
    map['marks'] = Variable<String>(marks);
    if (!nullToAbsent || basedOn != null) {
      map['based_on'] = Variable<String>(basedOn);
    }
    return map;
  }

  StoriesCompanion toCompanion(bool nullToAbsent) {
    return StoriesCompanion(
      id: Value(id),
      title: Value(title),
      language: Value(language),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      documentJson: Value(documentJson),
      formatVersion: Value(formatVersion),
      marks: Value(marks),
      basedOn: basedOn == null && nullToAbsent
          ? const Value.absent()
          : Value(basedOn),
    );
  }

  factory StoryRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoryRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      language: serializer.fromJson<String>(json['language']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      documentJson: serializer.fromJson<String>(json['documentJson']),
      formatVersion: serializer.fromJson<int>(json['formatVersion']),
      marks: serializer.fromJson<String>(json['marks']),
      basedOn: serializer.fromJson<String?>(json['basedOn']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'language': serializer.toJson<String>(language),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'documentJson': serializer.toJson<String>(documentJson),
      'formatVersion': serializer.toJson<int>(formatVersion),
      'marks': serializer.toJson<String>(marks),
      'basedOn': serializer.toJson<String?>(basedOn),
    };
  }

  StoryRow copyWith(
          {String? id,
          String? title,
          String? language,
          DateTime? createdAt,
          DateTime? updatedAt,
          String? documentJson,
          int? formatVersion,
          String? marks,
          Value<String?> basedOn = const Value.absent()}) =>
      StoryRow(
        id: id ?? this.id,
        title: title ?? this.title,
        language: language ?? this.language,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        documentJson: documentJson ?? this.documentJson,
        formatVersion: formatVersion ?? this.formatVersion,
        marks: marks ?? this.marks,
        basedOn: basedOn.present ? basedOn.value : this.basedOn,
      );
  StoryRow copyWithCompanion(StoriesCompanion data) {
    return StoryRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      language: data.language.present ? data.language.value : this.language,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      documentJson: data.documentJson.present
          ? data.documentJson.value
          : this.documentJson,
      formatVersion: data.formatVersion.present
          ? data.formatVersion.value
          : this.formatVersion,
      marks: data.marks.present ? data.marks.value : this.marks,
      basedOn: data.basedOn.present ? data.basedOn.value : this.basedOn,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoryRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('language: $language, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('documentJson: $documentJson, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('marks: $marks, ')
          ..write('basedOn: $basedOn')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, title, language, createdAt, updatedAt,
      documentJson, formatVersion, marks, basedOn);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoryRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.language == this.language &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.documentJson == this.documentJson &&
          other.formatVersion == this.formatVersion &&
          other.marks == this.marks &&
          other.basedOn == this.basedOn);
}

class StoriesCompanion extends UpdateCompanion<StoryRow> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> language;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> documentJson;
  final Value<int> formatVersion;
  final Value<String> marks;
  final Value<String?> basedOn;
  final Value<int> rowid;
  const StoriesCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.language = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.documentJson = const Value.absent(),
    this.formatVersion = const Value.absent(),
    this.marks = const Value.absent(),
    this.basedOn = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoriesCompanion.insert({
    required String id,
    required String title,
    required String language,
    required DateTime createdAt,
    required DateTime updatedAt,
    required String documentJson,
    required int formatVersion,
    this.marks = const Value.absent(),
    this.basedOn = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        title = Value(title),
        language = Value(language),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt),
        documentJson = Value(documentJson),
        formatVersion = Value(formatVersion);
  static Insertable<StoryRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? language,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? documentJson,
    Expression<int>? formatVersion,
    Expression<String>? marks,
    Expression<String>? basedOn,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (language != null) 'language': language,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (documentJson != null) 'document_json': documentJson,
      if (formatVersion != null) 'format_version': formatVersion,
      if (marks != null) 'marks': marks,
      if (basedOn != null) 'based_on': basedOn,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoriesCompanion copyWith(
      {Value<String>? id,
      Value<String>? title,
      Value<String>? language,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<String>? documentJson,
      Value<int>? formatVersion,
      Value<String>? marks,
      Value<String?>? basedOn,
      Value<int>? rowid}) {
    return StoriesCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      language: language ?? this.language,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      documentJson: documentJson ?? this.documentJson,
      formatVersion: formatVersion ?? this.formatVersion,
      marks: marks ?? this.marks,
      basedOn: basedOn ?? this.basedOn,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (language.present) {
      map['language'] = Variable<String>(language.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (documentJson.present) {
      map['document_json'] = Variable<String>(documentJson.value);
    }
    if (formatVersion.present) {
      map['format_version'] = Variable<int>(formatVersion.value);
    }
    if (marks.present) {
      map['marks'] = Variable<String>(marks.value);
    }
    if (basedOn.present) {
      map['based_on'] = Variable<String>(basedOn.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoriesCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('language: $language, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('documentJson: $documentJson, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('marks: $marks, ')
          ..write('basedOn: $basedOn, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoryUsesTable extends StoryUses
    with TableInfo<$StoryUsesTable, StoryUseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoryUsesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _storyIdMeta =
      const VerificationMeta('storyId');
  @override
  late final GeneratedColumn<String> storyId = GeneratedColumn<String>(
      'story_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES stories (id) ON DELETE CASCADE'));
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
      'kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _refMeta = const VerificationMeta('ref');
  @override
  late final GeneratedColumn<String> ref = GeneratedColumn<String>(
      'ref', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [storyId, kind, ref];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'story_uses';
  @override
  VerificationContext validateIntegrity(Insertable<StoryUseRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('story_id')) {
      context.handle(_storyIdMeta,
          storyId.isAcceptableOrUnknown(data['story_id']!, _storyIdMeta));
    } else if (isInserting) {
      context.missing(_storyIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('ref')) {
      context.handle(
          _refMeta, ref.isAcceptableOrUnknown(data['ref']!, _refMeta));
    } else if (isInserting) {
      context.missing(_refMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {storyId, kind, ref};
  @override
  StoryUseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoryUseRow(
      storyId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}story_id'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      ref: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ref'])!,
    );
  }

  @override
  $StoryUsesTable createAlias(String alias) {
    return $StoryUsesTable(attachedDatabase, alias);
  }
}

class StoryUseRow extends DataClass implements Insertable<StoryUseRow> {
  final String storyId;
  final String kind;
  final String ref;
  const StoryUseRow(
      {required this.storyId, required this.kind, required this.ref});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['story_id'] = Variable<String>(storyId);
    map['kind'] = Variable<String>(kind);
    map['ref'] = Variable<String>(ref);
    return map;
  }

  StoryUsesCompanion toCompanion(bool nullToAbsent) {
    return StoryUsesCompanion(
      storyId: Value(storyId),
      kind: Value(kind),
      ref: Value(ref),
    );
  }

  factory StoryUseRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoryUseRow(
      storyId: serializer.fromJson<String>(json['storyId']),
      kind: serializer.fromJson<String>(json['kind']),
      ref: serializer.fromJson<String>(json['ref']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'storyId': serializer.toJson<String>(storyId),
      'kind': serializer.toJson<String>(kind),
      'ref': serializer.toJson<String>(ref),
    };
  }

  StoryUseRow copyWith({String? storyId, String? kind, String? ref}) =>
      StoryUseRow(
        storyId: storyId ?? this.storyId,
        kind: kind ?? this.kind,
        ref: ref ?? this.ref,
      );
  StoryUseRow copyWithCompanion(StoryUsesCompanion data) {
    return StoryUseRow(
      storyId: data.storyId.present ? data.storyId.value : this.storyId,
      kind: data.kind.present ? data.kind.value : this.kind,
      ref: data.ref.present ? data.ref.value : this.ref,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoryUseRow(')
          ..write('storyId: $storyId, ')
          ..write('kind: $kind, ')
          ..write('ref: $ref')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(storyId, kind, ref);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoryUseRow &&
          other.storyId == this.storyId &&
          other.kind == this.kind &&
          other.ref == this.ref);
}

class StoryUsesCompanion extends UpdateCompanion<StoryUseRow> {
  final Value<String> storyId;
  final Value<String> kind;
  final Value<String> ref;
  final Value<int> rowid;
  const StoryUsesCompanion({
    this.storyId = const Value.absent(),
    this.kind = const Value.absent(),
    this.ref = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoryUsesCompanion.insert({
    required String storyId,
    required String kind,
    required String ref,
    this.rowid = const Value.absent(),
  })  : storyId = Value(storyId),
        kind = Value(kind),
        ref = Value(ref);
  static Insertable<StoryUseRow> custom({
    Expression<String>? storyId,
    Expression<String>? kind,
    Expression<String>? ref,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (storyId != null) 'story_id': storyId,
      if (kind != null) 'kind': kind,
      if (ref != null) 'ref': ref,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoryUsesCompanion copyWith(
      {Value<String>? storyId,
      Value<String>? kind,
      Value<String>? ref,
      Value<int>? rowid}) {
    return StoryUsesCompanion(
      storyId: storyId ?? this.storyId,
      kind: kind ?? this.kind,
      ref: ref ?? this.ref,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (storyId.present) {
      map['story_id'] = Variable<String>(storyId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (ref.present) {
      map['ref'] = Variable<String>(ref.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoryUsesCompanion(')
          ..write('storyId: $storyId, ')
          ..write('kind: $kind, ')
          ..write('ref: $ref, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$StoriesDatabase extends GeneratedDatabase {
  _$StoriesDatabase(QueryExecutor e) : super(e);
  $StoriesDatabaseManager get managers => $StoriesDatabaseManager(this);
  late final $StageSetsTable stageSets = $StageSetsTable(this);
  late final $StageSetTagsTable stageSetTags = $StageSetTagsTable(this);
  late final $StageSetFlatEntriesTable stageSetFlatEntries =
      $StageSetFlatEntriesTable(this);
  late final $StageSetDescriptionsTable stageSetDescriptions =
      $StageSetDescriptionsTable(this);
  late final $StoriesTable stories = $StoriesTable(this);
  late final $StoryUsesTable storyUses = $StoryUsesTable(this);
  late final Index storyUsesByRef = Index('story_uses_by_ref',
      'CREATE INDEX story_uses_by_ref ON story_uses (kind, ref)');
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        stageSets,
        stageSetTags,
        stageSetFlatEntries,
        stageSetDescriptions,
        stories,
        storyUses,
        storyUsesByRef
      ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules(
        [
          WritePropagation(
            on: TableUpdateQuery.onTableName('stage_sets',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('stage_set_tags', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('stage_sets',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('stage_set_flats', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('stage_sets',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('stage_set_descriptions', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('stories',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('story_uses', kind: UpdateKind.delete),
            ],
          ),
        ],
      );
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$StageSetsTableCreateCompanionBuilder = StageSetsCompanion Function({
  required String id,
  Value<String?> title,
  Value<String?> setting,
  required String screensJson,
  required int screensVersion,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$StageSetsTableUpdateCompanionBuilder = StageSetsCompanion Function({
  Value<String> id,
  Value<String?> title,
  Value<String?> setting,
  Value<String> screensJson,
  Value<int> screensVersion,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$StageSetsTableReferences
    extends BaseReferences<_$StoriesDatabase, $StageSetsTable, StageSetRow> {
  $$StageSetsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$StageSetTagsTable, List<StageSetTagRow>>
      _stageSetTagsRefsTable(_$StoriesDatabase db) =>
          MultiTypedResultKey.fromTable(db.stageSetTags,
              aliasName: 'stage_sets__id__stage_set_tags__stage_set_id');

  $$StageSetTagsTableProcessedTableManager get stageSetTagsRefs {
    final manager = $$StageSetTagsTableTableManager($_db, $_db.stageSetTags)
        .filter((f) => f.stageSetId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_stageSetTagsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$StageSetFlatEntriesTable, List<StageSetFlatRow>>
      _stageSetFlatEntriesRefsTable(_$StoriesDatabase db) =>
          MultiTypedResultKey.fromTable(db.stageSetFlatEntries,
              aliasName: 'stage_sets__id__stage_set_flats__stage_set_id');

  $$StageSetFlatEntriesTableProcessedTableManager get stageSetFlatEntriesRefs {
    final manager = $$StageSetFlatEntriesTableTableManager(
            $_db, $_db.stageSetFlatEntries)
        .filter((f) => f.stageSetId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_stageSetFlatEntriesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$StageSetDescriptionsTable,
      List<StageSetDescriptionRow>> _stageSetDescriptionsRefsTable(
          _$StoriesDatabase db) =>
      MultiTypedResultKey.fromTable(db.stageSetDescriptions,
          aliasName: 'stage_sets__id__stage_set_descriptions__stage_set_id');

  $$StageSetDescriptionsTableProcessedTableManager
      get stageSetDescriptionsRefs {
    final manager = $$StageSetDescriptionsTableTableManager(
            $_db, $_db.stageSetDescriptions)
        .filter((f) => f.stageSetId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_stageSetDescriptionsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$StageSetsTableFilterComposer
    extends Composer<_$StoriesDatabase, $StageSetsTable> {
  $$StageSetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get setting => $composableBuilder(
      column: $table.setting, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get screensJson => $composableBuilder(
      column: $table.screensJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get screensVersion => $composableBuilder(
      column: $table.screensVersion,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  Expression<bool> stageSetTagsRefs(
      Expression<bool> Function($$StageSetTagsTableFilterComposer f) f) {
    final $$StageSetTagsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.stageSetTags,
        getReferencedColumn: (t) => t.stageSetId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetTagsTableFilterComposer(
              $db: $db,
              $table: $db.stageSetTags,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> stageSetFlatEntriesRefs(
      Expression<bool> Function($$StageSetFlatEntriesTableFilterComposer f) f) {
    final $$StageSetFlatEntriesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.stageSetFlatEntries,
        getReferencedColumn: (t) => t.stageSetId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetFlatEntriesTableFilterComposer(
              $db: $db,
              $table: $db.stageSetFlatEntries,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> stageSetDescriptionsRefs(
      Expression<bool> Function($$StageSetDescriptionsTableFilterComposer f)
          f) {
    final $$StageSetDescriptionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.stageSetDescriptions,
        getReferencedColumn: (t) => t.stageSetId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetDescriptionsTableFilterComposer(
              $db: $db,
              $table: $db.stageSetDescriptions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$StageSetsTableOrderingComposer
    extends Composer<_$StoriesDatabase, $StageSetsTable> {
  $$StageSetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get setting => $composableBuilder(
      column: $table.setting, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get screensJson => $composableBuilder(
      column: $table.screensJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get screensVersion => $composableBuilder(
      column: $table.screensVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$StageSetsTableAnnotationComposer
    extends Composer<_$StoriesDatabase, $StageSetsTable> {
  $$StageSetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get setting =>
      $composableBuilder(column: $table.setting, builder: (column) => column);

  GeneratedColumn<String> get screensJson => $composableBuilder(
      column: $table.screensJson, builder: (column) => column);

  GeneratedColumn<int> get screensVersion => $composableBuilder(
      column: $table.screensVersion, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> stageSetTagsRefs<T extends Object>(
      Expression<T> Function($$StageSetTagsTableAnnotationComposer a) f) {
    final $$StageSetTagsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.stageSetTags,
        getReferencedColumn: (t) => t.stageSetId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetTagsTableAnnotationComposer(
              $db: $db,
              $table: $db.stageSetTags,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> stageSetFlatEntriesRefs<T extends Object>(
      Expression<T> Function($$StageSetFlatEntriesTableAnnotationComposer a)
          f) {
    final $$StageSetFlatEntriesTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.stageSetFlatEntries,
            getReferencedColumn: (t) => t.stageSetId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$StageSetFlatEntriesTableAnnotationComposer(
                  $db: $db,
                  $table: $db.stageSetFlatEntries,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }

  Expression<T> stageSetDescriptionsRefs<T extends Object>(
      Expression<T> Function($$StageSetDescriptionsTableAnnotationComposer a)
          f) {
    final $$StageSetDescriptionsTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.stageSetDescriptions,
            getReferencedColumn: (t) => t.stageSetId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$StageSetDescriptionsTableAnnotationComposer(
                  $db: $db,
                  $table: $db.stageSetDescriptions,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }
}

class $$StageSetsTableTableManager extends RootTableManager<
    _$StoriesDatabase,
    $StageSetsTable,
    StageSetRow,
    $$StageSetsTableFilterComposer,
    $$StageSetsTableOrderingComposer,
    $$StageSetsTableAnnotationComposer,
    $$StageSetsTableCreateCompanionBuilder,
    $$StageSetsTableUpdateCompanionBuilder,
    (StageSetRow, $$StageSetsTableReferences),
    StageSetRow,
    PrefetchHooks Function(
        {bool stageSetTagsRefs,
        bool stageSetFlatEntriesRefs,
        bool stageSetDescriptionsRefs})> {
  $$StageSetsTableTableManager(_$StoriesDatabase db, $StageSetsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StageSetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StageSetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StageSetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> title = const Value.absent(),
            Value<String?> setting = const Value.absent(),
            Value<String> screensJson = const Value.absent(),
            Value<int> screensVersion = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StageSetsCompanion(
            id: id,
            title: title,
            setting: setting,
            screensJson: screensJson,
            screensVersion: screensVersion,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> title = const Value.absent(),
            Value<String?> setting = const Value.absent(),
            required String screensJson,
            required int screensVersion,
            required DateTime createdAt,
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              StageSetsCompanion.insert(
            id: id,
            title: title,
            setting: setting,
            screensJson: screensJson,
            screensVersion: screensVersion,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$StageSetsTable, StageSetRow>(table),
                    $$StageSetsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {stageSetTagsRefs = false,
              stageSetFlatEntriesRefs = false,
              stageSetDescriptionsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (stageSetTagsRefs) db.stageSetTags,
                if (stageSetFlatEntriesRefs) db.stageSetFlatEntries,
                if (stageSetDescriptionsRefs) db.stageSetDescriptions
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (stageSetTagsRefs)
                    await $_getPrefetchedDataByColumns<
                            StageSetRow,
                            $StageSetsTable,
                            StageSetTagRow,
                            $StageSetTagsTable>(
                        currentTable: table,
                        referencedTable: $$StageSetsTableReferences
                            ._stageSetTagsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$StageSetsTableReferences(db, table, p0)
                                .stageSetTagsRefs,
                        currentColumn: 'id',
                        referencedColumn: 'stage_set_id',
                        typedResults: items),
                  if (stageSetFlatEntriesRefs)
                    await $_getPrefetchedDataByColumns<
                            StageSetRow,
                            $StageSetsTable,
                            StageSetFlatRow,
                            $StageSetFlatEntriesTable>(
                        currentTable: table,
                        referencedTable: $$StageSetsTableReferences
                            ._stageSetFlatEntriesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$StageSetsTableReferences(db, table, p0)
                                .stageSetFlatEntriesRefs,
                        currentColumn: 'id',
                        referencedColumn: 'stage_set_id',
                        typedResults: items),
                  if (stageSetDescriptionsRefs)
                    await $_getPrefetchedDataByColumns<
                            StageSetRow,
                            $StageSetsTable,
                            StageSetDescriptionRow,
                            $StageSetDescriptionsTable>(
                        currentTable: table,
                        referencedTable: $$StageSetsTableReferences
                            ._stageSetDescriptionsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$StageSetsTableReferences(db, table, p0)
                                .stageSetDescriptionsRefs,
                        currentColumn: 'id',
                        referencedColumn: 'stage_set_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$StageSetsTableProcessedTableManager = ProcessedTableManager<
    _$StoriesDatabase,
    $StageSetsTable,
    StageSetRow,
    $$StageSetsTableFilterComposer,
    $$StageSetsTableOrderingComposer,
    $$StageSetsTableAnnotationComposer,
    $$StageSetsTableCreateCompanionBuilder,
    $$StageSetsTableUpdateCompanionBuilder,
    (StageSetRow, $$StageSetsTableReferences),
    StageSetRow,
    PrefetchHooks Function(
        {bool stageSetTagsRefs,
        bool stageSetFlatEntriesRefs,
        bool stageSetDescriptionsRefs})>;
typedef $$StageSetTagsTableCreateCompanionBuilder = StageSetTagsCompanion
    Function({
  required String stageSetId,
  required String tag,
  Value<int> rowid,
});
typedef $$StageSetTagsTableUpdateCompanionBuilder = StageSetTagsCompanion
    Function({
  Value<String> stageSetId,
  Value<String> tag,
  Value<int> rowid,
});

final class $$StageSetTagsTableReferences extends BaseReferences<
    _$StoriesDatabase, $StageSetTagsTable, StageSetTagRow> {
  $$StageSetTagsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $StageSetsTable _stageSetIdTable(_$StoriesDatabase db) =>
      db.stageSets.createAlias('stage_set_tags__stage_set_id__stage_sets__id');

  $$StageSetsTableProcessedTableManager get stageSetId {
    final $_column = $_itemColumn<String>('stage_set_id')!;

    final manager = $$StageSetsTableTableManager($_db, $_db.stageSets)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_stageSetIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$StageSetTagsTableFilterComposer
    extends Composer<_$StoriesDatabase, $StageSetTagsTable> {
  $$StageSetTagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get tag => $composableBuilder(
      column: $table.tag, builder: (column) => ColumnFilters(column));

  $$StageSetsTableFilterComposer get stageSetId {
    final $$StageSetsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.stageSetId,
        referencedTable: $db.stageSets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetsTableFilterComposer(
              $db: $db,
              $table: $db.stageSets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StageSetTagsTableOrderingComposer
    extends Composer<_$StoriesDatabase, $StageSetTagsTable> {
  $$StageSetTagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get tag => $composableBuilder(
      column: $table.tag, builder: (column) => ColumnOrderings(column));

  $$StageSetsTableOrderingComposer get stageSetId {
    final $$StageSetsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.stageSetId,
        referencedTable: $db.stageSets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetsTableOrderingComposer(
              $db: $db,
              $table: $db.stageSets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StageSetTagsTableAnnotationComposer
    extends Composer<_$StoriesDatabase, $StageSetTagsTable> {
  $$StageSetTagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get tag =>
      $composableBuilder(column: $table.tag, builder: (column) => column);

  $$StageSetsTableAnnotationComposer get stageSetId {
    final $$StageSetsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.stageSetId,
        referencedTable: $db.stageSets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetsTableAnnotationComposer(
              $db: $db,
              $table: $db.stageSets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StageSetTagsTableTableManager extends RootTableManager<
    _$StoriesDatabase,
    $StageSetTagsTable,
    StageSetTagRow,
    $$StageSetTagsTableFilterComposer,
    $$StageSetTagsTableOrderingComposer,
    $$StageSetTagsTableAnnotationComposer,
    $$StageSetTagsTableCreateCompanionBuilder,
    $$StageSetTagsTableUpdateCompanionBuilder,
    (StageSetTagRow, $$StageSetTagsTableReferences),
    StageSetTagRow,
    PrefetchHooks Function({bool stageSetId})> {
  $$StageSetTagsTableTableManager(
      _$StoriesDatabase db, $StageSetTagsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StageSetTagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StageSetTagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StageSetTagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> stageSetId = const Value.absent(),
            Value<String> tag = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StageSetTagsCompanion(
            stageSetId: stageSetId,
            tag: tag,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String stageSetId,
            required String tag,
            Value<int> rowid = const Value.absent(),
          }) =>
              StageSetTagsCompanion.insert(
            stageSetId: stageSetId,
            tag: tag,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$StageSetTagsTable, StageSetTagRow>(table),
                    $$StageSetTagsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({stageSetId = false}) {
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
                if (stageSetId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.stageSetId,
                    referencedTable:
                        $$StageSetTagsTableReferences._stageSetIdTable(db),
                    referencedColumn:
                        $$StageSetTagsTableReferences._stageSetIdTable(db).id,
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

typedef $$StageSetTagsTableProcessedTableManager = ProcessedTableManager<
    _$StoriesDatabase,
    $StageSetTagsTable,
    StageSetTagRow,
    $$StageSetTagsTableFilterComposer,
    $$StageSetTagsTableOrderingComposer,
    $$StageSetTagsTableAnnotationComposer,
    $$StageSetTagsTableCreateCompanionBuilder,
    $$StageSetTagsTableUpdateCompanionBuilder,
    (StageSetTagRow, $$StageSetTagsTableReferences),
    StageSetTagRow,
    PrefetchHooks Function({bool stageSetId})>;
typedef $$StageSetFlatEntriesTableCreateCompanionBuilder
    = StageSetFlatEntriesCompanion Function({
  required String id,
  required String stageSetId,
  required String screenId,
  required String slot,
  required String recipeJson,
  Value<int> rowid,
});
typedef $$StageSetFlatEntriesTableUpdateCompanionBuilder
    = StageSetFlatEntriesCompanion Function({
  Value<String> id,
  Value<String> stageSetId,
  Value<String> screenId,
  Value<String> slot,
  Value<String> recipeJson,
  Value<int> rowid,
});

final class $$StageSetFlatEntriesTableReferences extends BaseReferences<
    _$StoriesDatabase, $StageSetFlatEntriesTable, StageSetFlatRow> {
  $$StageSetFlatEntriesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $StageSetsTable _stageSetIdTable(_$StoriesDatabase db) =>
      db.stageSets.createAlias('stage_set_flats__stage_set_id__stage_sets__id');

  $$StageSetsTableProcessedTableManager get stageSetId {
    final $_column = $_itemColumn<String>('stage_set_id')!;

    final manager = $$StageSetsTableTableManager($_db, $_db.stageSets)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_stageSetIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$StageSetFlatEntriesTableFilterComposer
    extends Composer<_$StoriesDatabase, $StageSetFlatEntriesTable> {
  $$StageSetFlatEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get screenId => $composableBuilder(
      column: $table.screenId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get slot => $composableBuilder(
      column: $table.slot, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recipeJson => $composableBuilder(
      column: $table.recipeJson, builder: (column) => ColumnFilters(column));

  $$StageSetsTableFilterComposer get stageSetId {
    final $$StageSetsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.stageSetId,
        referencedTable: $db.stageSets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetsTableFilterComposer(
              $db: $db,
              $table: $db.stageSets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StageSetFlatEntriesTableOrderingComposer
    extends Composer<_$StoriesDatabase, $StageSetFlatEntriesTable> {
  $$StageSetFlatEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get screenId => $composableBuilder(
      column: $table.screenId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get slot => $composableBuilder(
      column: $table.slot, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recipeJson => $composableBuilder(
      column: $table.recipeJson, builder: (column) => ColumnOrderings(column));

  $$StageSetsTableOrderingComposer get stageSetId {
    final $$StageSetsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.stageSetId,
        referencedTable: $db.stageSets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetsTableOrderingComposer(
              $db: $db,
              $table: $db.stageSets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StageSetFlatEntriesTableAnnotationComposer
    extends Composer<_$StoriesDatabase, $StageSetFlatEntriesTable> {
  $$StageSetFlatEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get screenId =>
      $composableBuilder(column: $table.screenId, builder: (column) => column);

  GeneratedColumn<String> get slot =>
      $composableBuilder(column: $table.slot, builder: (column) => column);

  GeneratedColumn<String> get recipeJson => $composableBuilder(
      column: $table.recipeJson, builder: (column) => column);

  $$StageSetsTableAnnotationComposer get stageSetId {
    final $$StageSetsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.stageSetId,
        referencedTable: $db.stageSets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetsTableAnnotationComposer(
              $db: $db,
              $table: $db.stageSets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StageSetFlatEntriesTableTableManager extends RootTableManager<
    _$StoriesDatabase,
    $StageSetFlatEntriesTable,
    StageSetFlatRow,
    $$StageSetFlatEntriesTableFilterComposer,
    $$StageSetFlatEntriesTableOrderingComposer,
    $$StageSetFlatEntriesTableAnnotationComposer,
    $$StageSetFlatEntriesTableCreateCompanionBuilder,
    $$StageSetFlatEntriesTableUpdateCompanionBuilder,
    (StageSetFlatRow, $$StageSetFlatEntriesTableReferences),
    StageSetFlatRow,
    PrefetchHooks Function({bool stageSetId})> {
  $$StageSetFlatEntriesTableTableManager(
      _$StoriesDatabase db, $StageSetFlatEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StageSetFlatEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StageSetFlatEntriesTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StageSetFlatEntriesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> stageSetId = const Value.absent(),
            Value<String> screenId = const Value.absent(),
            Value<String> slot = const Value.absent(),
            Value<String> recipeJson = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StageSetFlatEntriesCompanion(
            id: id,
            stageSetId: stageSetId,
            screenId: screenId,
            slot: slot,
            recipeJson: recipeJson,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String stageSetId,
            required String screenId,
            required String slot,
            required String recipeJson,
            Value<int> rowid = const Value.absent(),
          }) =>
              StageSetFlatEntriesCompanion.insert(
            id: id,
            stageSetId: stageSetId,
            screenId: screenId,
            slot: slot,
            recipeJson: recipeJson,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$StageSetFlatEntriesTable, StageSetFlatRow>(
                        table),
                    $$StageSetFlatEntriesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({stageSetId = false}) {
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
                if (stageSetId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.stageSetId,
                    referencedTable: $$StageSetFlatEntriesTableReferences
                        ._stageSetIdTable(db),
                    referencedColumn: $$StageSetFlatEntriesTableReferences
                        ._stageSetIdTable(db)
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

typedef $$StageSetFlatEntriesTableProcessedTableManager = ProcessedTableManager<
    _$StoriesDatabase,
    $StageSetFlatEntriesTable,
    StageSetFlatRow,
    $$StageSetFlatEntriesTableFilterComposer,
    $$StageSetFlatEntriesTableOrderingComposer,
    $$StageSetFlatEntriesTableAnnotationComposer,
    $$StageSetFlatEntriesTableCreateCompanionBuilder,
    $$StageSetFlatEntriesTableUpdateCompanionBuilder,
    (StageSetFlatRow, $$StageSetFlatEntriesTableReferences),
    StageSetFlatRow,
    PrefetchHooks Function({bool stageSetId})>;
typedef $$StageSetDescriptionsTableCreateCompanionBuilder
    = StageSetDescriptionsCompanion Function({
  required String stageSetId,
  required String descriptionJson,
  required int version,
  required String source,
  Value<String> familyEdited,
  Value<DateTime?> analysedAt,
  Value<String?> model,
  Value<String?> appliedJson,
  Value<int> rowid,
});
typedef $$StageSetDescriptionsTableUpdateCompanionBuilder
    = StageSetDescriptionsCompanion Function({
  Value<String> stageSetId,
  Value<String> descriptionJson,
  Value<int> version,
  Value<String> source,
  Value<String> familyEdited,
  Value<DateTime?> analysedAt,
  Value<String?> model,
  Value<String?> appliedJson,
  Value<int> rowid,
});

final class $$StageSetDescriptionsTableReferences extends BaseReferences<
    _$StoriesDatabase, $StageSetDescriptionsTable, StageSetDescriptionRow> {
  $$StageSetDescriptionsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $StageSetsTable _stageSetIdTable(_$StoriesDatabase db) => db.stageSets
      .createAlias('stage_set_descriptions__stage_set_id__stage_sets__id');

  $$StageSetsTableProcessedTableManager get stageSetId {
    final $_column = $_itemColumn<String>('stage_set_id')!;

    final manager = $$StageSetsTableTableManager($_db, $_db.stageSets)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_stageSetIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$StageSetDescriptionsTableFilterComposer
    extends Composer<_$StoriesDatabase, $StageSetDescriptionsTable> {
  $$StageSetDescriptionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get descriptionJson => $composableBuilder(
      column: $table.descriptionJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get version => $composableBuilder(
      column: $table.version, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get source => $composableBuilder(
      column: $table.source, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get familyEdited => $composableBuilder(
      column: $table.familyEdited, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get analysedAt => $composableBuilder(
      column: $table.analysedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get appliedJson => $composableBuilder(
      column: $table.appliedJson, builder: (column) => ColumnFilters(column));

  $$StageSetsTableFilterComposer get stageSetId {
    final $$StageSetsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.stageSetId,
        referencedTable: $db.stageSets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetsTableFilterComposer(
              $db: $db,
              $table: $db.stageSets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StageSetDescriptionsTableOrderingComposer
    extends Composer<_$StoriesDatabase, $StageSetDescriptionsTable> {
  $$StageSetDescriptionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get descriptionJson => $composableBuilder(
      column: $table.descriptionJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get version => $composableBuilder(
      column: $table.version, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get source => $composableBuilder(
      column: $table.source, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get familyEdited => $composableBuilder(
      column: $table.familyEdited,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get analysedAt => $composableBuilder(
      column: $table.analysedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get appliedJson => $composableBuilder(
      column: $table.appliedJson, builder: (column) => ColumnOrderings(column));

  $$StageSetsTableOrderingComposer get stageSetId {
    final $$StageSetsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.stageSetId,
        referencedTable: $db.stageSets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetsTableOrderingComposer(
              $db: $db,
              $table: $db.stageSets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StageSetDescriptionsTableAnnotationComposer
    extends Composer<_$StoriesDatabase, $StageSetDescriptionsTable> {
  $$StageSetDescriptionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get descriptionJson => $composableBuilder(
      column: $table.descriptionJson, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get familyEdited => $composableBuilder(
      column: $table.familyEdited, builder: (column) => column);

  GeneratedColumn<DateTime> get analysedAt => $composableBuilder(
      column: $table.analysedAt, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<String> get appliedJson => $composableBuilder(
      column: $table.appliedJson, builder: (column) => column);

  $$StageSetsTableAnnotationComposer get stageSetId {
    final $$StageSetsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.stageSetId,
        referencedTable: $db.stageSets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StageSetsTableAnnotationComposer(
              $db: $db,
              $table: $db.stageSets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StageSetDescriptionsTableTableManager extends RootTableManager<
    _$StoriesDatabase,
    $StageSetDescriptionsTable,
    StageSetDescriptionRow,
    $$StageSetDescriptionsTableFilterComposer,
    $$StageSetDescriptionsTableOrderingComposer,
    $$StageSetDescriptionsTableAnnotationComposer,
    $$StageSetDescriptionsTableCreateCompanionBuilder,
    $$StageSetDescriptionsTableUpdateCompanionBuilder,
    (StageSetDescriptionRow, $$StageSetDescriptionsTableReferences),
    StageSetDescriptionRow,
    PrefetchHooks Function({bool stageSetId})> {
  $$StageSetDescriptionsTableTableManager(
      _$StoriesDatabase db, $StageSetDescriptionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StageSetDescriptionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StageSetDescriptionsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StageSetDescriptionsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> stageSetId = const Value.absent(),
            Value<String> descriptionJson = const Value.absent(),
            Value<int> version = const Value.absent(),
            Value<String> source = const Value.absent(),
            Value<String> familyEdited = const Value.absent(),
            Value<DateTime?> analysedAt = const Value.absent(),
            Value<String?> model = const Value.absent(),
            Value<String?> appliedJson = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StageSetDescriptionsCompanion(
            stageSetId: stageSetId,
            descriptionJson: descriptionJson,
            version: version,
            source: source,
            familyEdited: familyEdited,
            analysedAt: analysedAt,
            model: model,
            appliedJson: appliedJson,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String stageSetId,
            required String descriptionJson,
            required int version,
            required String source,
            Value<String> familyEdited = const Value.absent(),
            Value<DateTime?> analysedAt = const Value.absent(),
            Value<String?> model = const Value.absent(),
            Value<String?> appliedJson = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StageSetDescriptionsCompanion.insert(
            stageSetId: stageSetId,
            descriptionJson: descriptionJson,
            version: version,
            source: source,
            familyEdited: familyEdited,
            analysedAt: analysedAt,
            model: model,
            appliedJson: appliedJson,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$StageSetDescriptionsTable,
                        StageSetDescriptionRow>(table),
                    $$StageSetDescriptionsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({stageSetId = false}) {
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
                if (stageSetId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.stageSetId,
                    referencedTable: $$StageSetDescriptionsTableReferences
                        ._stageSetIdTable(db),
                    referencedColumn: $$StageSetDescriptionsTableReferences
                        ._stageSetIdTable(db)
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

typedef $$StageSetDescriptionsTableProcessedTableManager
    = ProcessedTableManager<
        _$StoriesDatabase,
        $StageSetDescriptionsTable,
        StageSetDescriptionRow,
        $$StageSetDescriptionsTableFilterComposer,
        $$StageSetDescriptionsTableOrderingComposer,
        $$StageSetDescriptionsTableAnnotationComposer,
        $$StageSetDescriptionsTableCreateCompanionBuilder,
        $$StageSetDescriptionsTableUpdateCompanionBuilder,
        (StageSetDescriptionRow, $$StageSetDescriptionsTableReferences),
        StageSetDescriptionRow,
        PrefetchHooks Function({bool stageSetId})>;
typedef $$StoriesTableCreateCompanionBuilder = StoriesCompanion Function({
  required String id,
  required String title,
  required String language,
  required DateTime createdAt,
  required DateTime updatedAt,
  required String documentJson,
  required int formatVersion,
  Value<String> marks,
  Value<String?> basedOn,
  Value<int> rowid,
});
typedef $$StoriesTableUpdateCompanionBuilder = StoriesCompanion Function({
  Value<String> id,
  Value<String> title,
  Value<String> language,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<String> documentJson,
  Value<int> formatVersion,
  Value<String> marks,
  Value<String?> basedOn,
  Value<int> rowid,
});

final class $$StoriesTableReferences
    extends BaseReferences<_$StoriesDatabase, $StoriesTable, StoryRow> {
  $$StoriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$StoryUsesTable, List<StoryUseRow>>
      _storyUsesRefsTable(_$StoriesDatabase db) =>
          MultiTypedResultKey.fromTable(db.storyUses,
              aliasName: 'stories__id__story_uses__story_id');

  $$StoryUsesTableProcessedTableManager get storyUsesRefs {
    final manager = $$StoryUsesTableTableManager($_db, $_db.storyUses)
        .filter((f) => f.storyId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_storyUsesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$StoriesTableFilterComposer
    extends Composer<_$StoriesDatabase, $StoriesTable> {
  $$StoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get language => $composableBuilder(
      column: $table.language, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get documentJson => $composableBuilder(
      column: $table.documentJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get marks => $composableBuilder(
      column: $table.marks, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get basedOn => $composableBuilder(
      column: $table.basedOn, builder: (column) => ColumnFilters(column));

  Expression<bool> storyUsesRefs(
      Expression<bool> Function($$StoryUsesTableFilterComposer f) f) {
    final $$StoryUsesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.storyUses,
        getReferencedColumn: (t) => t.storyId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StoryUsesTableFilterComposer(
              $db: $db,
              $table: $db.storyUses,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$StoriesTableOrderingComposer
    extends Composer<_$StoriesDatabase, $StoriesTable> {
  $$StoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get language => $composableBuilder(
      column: $table.language, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get documentJson => $composableBuilder(
      column: $table.documentJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get marks => $composableBuilder(
      column: $table.marks, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get basedOn => $composableBuilder(
      column: $table.basedOn, builder: (column) => ColumnOrderings(column));
}

class $$StoriesTableAnnotationComposer
    extends Composer<_$StoriesDatabase, $StoriesTable> {
  $$StoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get language =>
      $composableBuilder(column: $table.language, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get documentJson => $composableBuilder(
      column: $table.documentJson, builder: (column) => column);

  GeneratedColumn<int> get formatVersion => $composableBuilder(
      column: $table.formatVersion, builder: (column) => column);

  GeneratedColumn<String> get marks =>
      $composableBuilder(column: $table.marks, builder: (column) => column);

  GeneratedColumn<String> get basedOn =>
      $composableBuilder(column: $table.basedOn, builder: (column) => column);

  Expression<T> storyUsesRefs<T extends Object>(
      Expression<T> Function($$StoryUsesTableAnnotationComposer a) f) {
    final $$StoryUsesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.storyUses,
        getReferencedColumn: (t) => t.storyId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StoryUsesTableAnnotationComposer(
              $db: $db,
              $table: $db.storyUses,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$StoriesTableTableManager extends RootTableManager<
    _$StoriesDatabase,
    $StoriesTable,
    StoryRow,
    $$StoriesTableFilterComposer,
    $$StoriesTableOrderingComposer,
    $$StoriesTableAnnotationComposer,
    $$StoriesTableCreateCompanionBuilder,
    $$StoriesTableUpdateCompanionBuilder,
    (StoryRow, $$StoriesTableReferences),
    StoryRow,
    PrefetchHooks Function({bool storyUsesRefs})> {
  $$StoriesTableTableManager(_$StoriesDatabase db, $StoriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> language = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<String> documentJson = const Value.absent(),
            Value<int> formatVersion = const Value.absent(),
            Value<String> marks = const Value.absent(),
            Value<String?> basedOn = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StoriesCompanion(
            id: id,
            title: title,
            language: language,
            createdAt: createdAt,
            updatedAt: updatedAt,
            documentJson: documentJson,
            formatVersion: formatVersion,
            marks: marks,
            basedOn: basedOn,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String title,
            required String language,
            required DateTime createdAt,
            required DateTime updatedAt,
            required String documentJson,
            required int formatVersion,
            Value<String> marks = const Value.absent(),
            Value<String?> basedOn = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StoriesCompanion.insert(
            id: id,
            title: title,
            language: language,
            createdAt: createdAt,
            updatedAt: updatedAt,
            documentJson: documentJson,
            formatVersion: formatVersion,
            marks: marks,
            basedOn: basedOn,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$StoriesTable, StoryRow>(table),
                    $$StoriesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({storyUsesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (storyUsesRefs) db.storyUses],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (storyUsesRefs)
                    await $_getPrefetchedDataByColumns<StoryRow, $StoriesTable,
                            StoryUseRow, $StoryUsesTable>(
                        currentTable: table,
                        referencedTable:
                            $$StoriesTableReferences._storyUsesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$StoriesTableReferences(db, table, p0)
                                .storyUsesRefs,
                        currentColumn: 'id',
                        referencedColumn: 'story_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$StoriesTableProcessedTableManager = ProcessedTableManager<
    _$StoriesDatabase,
    $StoriesTable,
    StoryRow,
    $$StoriesTableFilterComposer,
    $$StoriesTableOrderingComposer,
    $$StoriesTableAnnotationComposer,
    $$StoriesTableCreateCompanionBuilder,
    $$StoriesTableUpdateCompanionBuilder,
    (StoryRow, $$StoriesTableReferences),
    StoryRow,
    PrefetchHooks Function({bool storyUsesRefs})>;
typedef $$StoryUsesTableCreateCompanionBuilder = StoryUsesCompanion Function({
  required String storyId,
  required String kind,
  required String ref,
  Value<int> rowid,
});
typedef $$StoryUsesTableUpdateCompanionBuilder = StoryUsesCompanion Function({
  Value<String> storyId,
  Value<String> kind,
  Value<String> ref,
  Value<int> rowid,
});

final class $$StoryUsesTableReferences
    extends BaseReferences<_$StoriesDatabase, $StoryUsesTable, StoryUseRow> {
  $$StoryUsesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $StoriesTable _storyIdTable(_$StoriesDatabase db) =>
      db.stories.createAlias('story_uses__story_id__stories__id');

  $$StoriesTableProcessedTableManager get storyId {
    final $_column = $_itemColumn<String>('story_id')!;

    final manager = $$StoriesTableTableManager($_db, $_db.stories)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_storyIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$StoryUsesTableFilterComposer
    extends Composer<_$StoriesDatabase, $StoryUsesTable> {
  $$StoryUsesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ref => $composableBuilder(
      column: $table.ref, builder: (column) => ColumnFilters(column));

  $$StoriesTableFilterComposer get storyId {
    final $$StoriesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.storyId,
        referencedTable: $db.stories,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StoriesTableFilterComposer(
              $db: $db,
              $table: $db.stories,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StoryUsesTableOrderingComposer
    extends Composer<_$StoriesDatabase, $StoryUsesTable> {
  $$StoryUsesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ref => $composableBuilder(
      column: $table.ref, builder: (column) => ColumnOrderings(column));

  $$StoriesTableOrderingComposer get storyId {
    final $$StoriesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.storyId,
        referencedTable: $db.stories,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StoriesTableOrderingComposer(
              $db: $db,
              $table: $db.stories,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StoryUsesTableAnnotationComposer
    extends Composer<_$StoriesDatabase, $StoryUsesTable> {
  $$StoryUsesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get ref =>
      $composableBuilder(column: $table.ref, builder: (column) => column);

  $$StoriesTableAnnotationComposer get storyId {
    final $$StoriesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.storyId,
        referencedTable: $db.stories,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StoriesTableAnnotationComposer(
              $db: $db,
              $table: $db.stories,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$StoryUsesTableTableManager extends RootTableManager<
    _$StoriesDatabase,
    $StoryUsesTable,
    StoryUseRow,
    $$StoryUsesTableFilterComposer,
    $$StoryUsesTableOrderingComposer,
    $$StoryUsesTableAnnotationComposer,
    $$StoryUsesTableCreateCompanionBuilder,
    $$StoryUsesTableUpdateCompanionBuilder,
    (StoryUseRow, $$StoryUsesTableReferences),
    StoryUseRow,
    PrefetchHooks Function({bool storyId})> {
  $$StoryUsesTableTableManager(_$StoriesDatabase db, $StoryUsesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoryUsesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StoryUsesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StoryUsesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> storyId = const Value.absent(),
            Value<String> kind = const Value.absent(),
            Value<String> ref = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StoryUsesCompanion(
            storyId: storyId,
            kind: kind,
            ref: ref,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String storyId,
            required String kind,
            required String ref,
            Value<int> rowid = const Value.absent(),
          }) =>
              StoryUsesCompanion.insert(
            storyId: storyId,
            kind: kind,
            ref: ref,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$StoryUsesTable, StoryUseRow>(table),
                    $$StoryUsesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({storyId = false}) {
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
                if (storyId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.storyId,
                    referencedTable:
                        $$StoryUsesTableReferences._storyIdTable(db),
                    referencedColumn:
                        $$StoryUsesTableReferences._storyIdTable(db).id,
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

typedef $$StoryUsesTableProcessedTableManager = ProcessedTableManager<
    _$StoriesDatabase,
    $StoryUsesTable,
    StoryUseRow,
    $$StoryUsesTableFilterComposer,
    $$StoryUsesTableOrderingComposer,
    $$StoryUsesTableAnnotationComposer,
    $$StoryUsesTableCreateCompanionBuilder,
    $$StoryUsesTableUpdateCompanionBuilder,
    (StoryUseRow, $$StoryUsesTableReferences),
    StoryUseRow,
    PrefetchHooks Function({bool storyId})>;

class $StoriesDatabaseManager {
  final _$StoriesDatabase _db;
  $StoriesDatabaseManager(this._db);
  $$StageSetsTableTableManager get stageSets =>
      $$StageSetsTableTableManager(_db, _db.stageSets);
  $$StageSetTagsTableTableManager get stageSetTags =>
      $$StageSetTagsTableTableManager(_db, _db.stageSetTags);
  $$StageSetFlatEntriesTableTableManager get stageSetFlatEntries =>
      $$StageSetFlatEntriesTableTableManager(_db, _db.stageSetFlatEntries);
  $$StageSetDescriptionsTableTableManager get stageSetDescriptions =>
      $$StageSetDescriptionsTableTableManager(_db, _db.stageSetDescriptions);
  $$StoriesTableTableManager get stories =>
      $$StoriesTableTableManager(_db, _db.stories);
  $$StoryUsesTableTableManager get storyUses =>
      $$StoryUsesTableTableManager(_db, _db.storyUses);
}
