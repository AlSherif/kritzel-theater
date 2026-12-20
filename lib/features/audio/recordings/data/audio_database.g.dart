// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audio_database.dart';

// ignore_for_file: type=lint
class $RecordingsTable extends Recordings
    with TableInfo<$RecordingsTable, RecordingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _descriptionMeta =
      const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
      'description', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _transcriptMeta =
      const VerificationMeta('transcript');
  @override
  late final GeneratedColumn<String> transcript = GeneratedColumn<String>(
      'transcript', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
      'kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _durationMsMeta =
      const VerificationMeta('durationMs');
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
      'duration_ms', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
      'format', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _trimStartMsMeta =
      const VerificationMeta('trimStartMs');
  @override
  late final GeneratedColumn<int> trimStartMs = GeneratedColumn<int>(
      'trim_start_ms', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _trimEndMsMeta =
      const VerificationMeta('trimEndMs');
  @override
  late final GeneratedColumn<int> trimEndMs = GeneratedColumn<int>(
      'trim_end_ms', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
      'origin', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        name,
        description,
        transcript,
        kind,
        durationMs,
        format,
        trimStartMs,
        trimEndMs,
        origin,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recordings';
  @override
  VerificationContext validateIntegrity(Insertable<RecordingRow> instance,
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
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
          _descriptionMeta,
          description.isAcceptableOrUnknown(
              data['description']!, _descriptionMeta));
    }
    if (data.containsKey('transcript')) {
      context.handle(
          _transcriptMeta,
          transcript.isAcceptableOrUnknown(
              data['transcript']!, _transcriptMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
          _durationMsMeta,
          durationMs.isAcceptableOrUnknown(
              data['duration_ms']!, _durationMsMeta));
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('format')) {
      context.handle(_formatMeta,
          format.isAcceptableOrUnknown(data['format']!, _formatMeta));
    } else if (isInserting) {
      context.missing(_formatMeta);
    }
    if (data.containsKey('trim_start_ms')) {
      context.handle(
          _trimStartMsMeta,
          trimStartMs.isAcceptableOrUnknown(
              data['trim_start_ms']!, _trimStartMsMeta));
    }
    if (data.containsKey('trim_end_ms')) {
      context.handle(
          _trimEndMsMeta,
          trimEndMs.isAcceptableOrUnknown(
              data['trim_end_ms']!, _trimEndMsMeta));
    }
    if (data.containsKey('origin')) {
      context.handle(_originMeta,
          origin.isAcceptableOrUnknown(data['origin']!, _originMeta));
    } else if (isInserting) {
      context.missing(_originMeta);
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
  RecordingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordingRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      description: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}description']),
      transcript: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}transcript']),
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      durationMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}duration_ms'])!,
      format: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}format'])!,
      trimStartMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}trim_start_ms'])!,
      trimEndMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}trim_end_ms']),
      origin: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}origin'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $RecordingsTable createAlias(String alias) {
    return $RecordingsTable(attachedDatabase, alias);
  }
}

class RecordingRow extends DataClass implements Insertable<RecordingRow> {
  final String id;
  final String name;
  final String? description;

  /// What is said in it; null until transcripts come (M5).
  final String? transcript;
  final String kind;
  final int durationMs;
  final String format;
  final int trimStartMs;

  /// Null: plays to the file's end.
  final int? trimEndMs;
  final String origin;
  final DateTime createdAt;
  const RecordingRow(
      {required this.id,
      required this.name,
      this.description,
      this.transcript,
      required this.kind,
      required this.durationMs,
      required this.format,
      required this.trimStartMs,
      this.trimEndMs,
      required this.origin,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || transcript != null) {
      map['transcript'] = Variable<String>(transcript);
    }
    map['kind'] = Variable<String>(kind);
    map['duration_ms'] = Variable<int>(durationMs);
    map['format'] = Variable<String>(format);
    map['trim_start_ms'] = Variable<int>(trimStartMs);
    if (!nullToAbsent || trimEndMs != null) {
      map['trim_end_ms'] = Variable<int>(trimEndMs);
    }
    map['origin'] = Variable<String>(origin);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  RecordingsCompanion toCompanion(bool nullToAbsent) {
    return RecordingsCompanion(
      id: Value(id),
      name: Value(name),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      transcript: transcript == null && nullToAbsent
          ? const Value.absent()
          : Value(transcript),
      kind: Value(kind),
      durationMs: Value(durationMs),
      format: Value(format),
      trimStartMs: Value(trimStartMs),
      trimEndMs: trimEndMs == null && nullToAbsent
          ? const Value.absent()
          : Value(trimEndMs),
      origin: Value(origin),
      createdAt: Value(createdAt),
    );
  }

  factory RecordingRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordingRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String?>(json['description']),
      transcript: serializer.fromJson<String?>(json['transcript']),
      kind: serializer.fromJson<String>(json['kind']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      format: serializer.fromJson<String>(json['format']),
      trimStartMs: serializer.fromJson<int>(json['trimStartMs']),
      trimEndMs: serializer.fromJson<int?>(json['trimEndMs']),
      origin: serializer.fromJson<String>(json['origin']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String?>(description),
      'transcript': serializer.toJson<String?>(transcript),
      'kind': serializer.toJson<String>(kind),
      'durationMs': serializer.toJson<int>(durationMs),
      'format': serializer.toJson<String>(format),
      'trimStartMs': serializer.toJson<int>(trimStartMs),
      'trimEndMs': serializer.toJson<int?>(trimEndMs),
      'origin': serializer.toJson<String>(origin),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  RecordingRow copyWith(
          {String? id,
          String? name,
          Value<String?> description = const Value.absent(),
          Value<String?> transcript = const Value.absent(),
          String? kind,
          int? durationMs,
          String? format,
          int? trimStartMs,
          Value<int?> trimEndMs = const Value.absent(),
          String? origin,
          DateTime? createdAt}) =>
      RecordingRow(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description.present ? description.value : this.description,
        transcript: transcript.present ? transcript.value : this.transcript,
        kind: kind ?? this.kind,
        durationMs: durationMs ?? this.durationMs,
        format: format ?? this.format,
        trimStartMs: trimStartMs ?? this.trimStartMs,
        trimEndMs: trimEndMs.present ? trimEndMs.value : this.trimEndMs,
        origin: origin ?? this.origin,
        createdAt: createdAt ?? this.createdAt,
      );
  RecordingRow copyWithCompanion(RecordingsCompanion data) {
    return RecordingRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      description:
          data.description.present ? data.description.value : this.description,
      transcript:
          data.transcript.present ? data.transcript.value : this.transcript,
      kind: data.kind.present ? data.kind.value : this.kind,
      durationMs:
          data.durationMs.present ? data.durationMs.value : this.durationMs,
      format: data.format.present ? data.format.value : this.format,
      trimStartMs:
          data.trimStartMs.present ? data.trimStartMs.value : this.trimStartMs,
      trimEndMs: data.trimEndMs.present ? data.trimEndMs.value : this.trimEndMs,
      origin: data.origin.present ? data.origin.value : this.origin,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordingRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('transcript: $transcript, ')
          ..write('kind: $kind, ')
          ..write('durationMs: $durationMs, ')
          ..write('format: $format, ')
          ..write('trimStartMs: $trimStartMs, ')
          ..write('trimEndMs: $trimEndMs, ')
          ..write('origin: $origin, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, description, transcript, kind,
      durationMs, format, trimStartMs, trimEndMs, origin, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordingRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.description == this.description &&
          other.transcript == this.transcript &&
          other.kind == this.kind &&
          other.durationMs == this.durationMs &&
          other.format == this.format &&
          other.trimStartMs == this.trimStartMs &&
          other.trimEndMs == this.trimEndMs &&
          other.origin == this.origin &&
          other.createdAt == this.createdAt);
}

class RecordingsCompanion extends UpdateCompanion<RecordingRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> description;
  final Value<String?> transcript;
  final Value<String> kind;
  final Value<int> durationMs;
  final Value<String> format;
  final Value<int> trimStartMs;
  final Value<int?> trimEndMs;
  final Value<String> origin;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const RecordingsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.transcript = const Value.absent(),
    this.kind = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.format = const Value.absent(),
    this.trimStartMs = const Value.absent(),
    this.trimEndMs = const Value.absent(),
    this.origin = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordingsCompanion.insert({
    required String id,
    required String name,
    this.description = const Value.absent(),
    this.transcript = const Value.absent(),
    required String kind,
    required int durationMs,
    required String format,
    this.trimStartMs = const Value.absent(),
    this.trimEndMs = const Value.absent(),
    required String origin,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name),
        kind = Value(kind),
        durationMs = Value(durationMs),
        format = Value(format),
        origin = Value(origin),
        createdAt = Value(createdAt);
  static Insertable<RecordingRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? description,
    Expression<String>? transcript,
    Expression<String>? kind,
    Expression<int>? durationMs,
    Expression<String>? format,
    Expression<int>? trimStartMs,
    Expression<int>? trimEndMs,
    Expression<String>? origin,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (transcript != null) 'transcript': transcript,
      if (kind != null) 'kind': kind,
      if (durationMs != null) 'duration_ms': durationMs,
      if (format != null) 'format': format,
      if (trimStartMs != null) 'trim_start_ms': trimStartMs,
      if (trimEndMs != null) 'trim_end_ms': trimEndMs,
      if (origin != null) 'origin': origin,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordingsCompanion copyWith(
      {Value<String>? id,
      Value<String>? name,
      Value<String?>? description,
      Value<String?>? transcript,
      Value<String>? kind,
      Value<int>? durationMs,
      Value<String>? format,
      Value<int>? trimStartMs,
      Value<int?>? trimEndMs,
      Value<String>? origin,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return RecordingsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      transcript: transcript ?? this.transcript,
      kind: kind ?? this.kind,
      durationMs: durationMs ?? this.durationMs,
      format: format ?? this.format,
      trimStartMs: trimStartMs ?? this.trimStartMs,
      trimEndMs: trimEndMs ?? this.trimEndMs,
      origin: origin ?? this.origin,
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
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (transcript.present) {
      map['transcript'] = Variable<String>(transcript.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (trimStartMs.present) {
      map['trim_start_ms'] = Variable<int>(trimStartMs.value);
    }
    if (trimEndMs.present) {
      map['trim_end_ms'] = Variable<int>(trimEndMs.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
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
    return (StringBuffer('RecordingsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('transcript: $transcript, ')
          ..write('kind: $kind, ')
          ..write('durationMs: $durationMs, ')
          ..write('format: $format, ')
          ..write('trimStartMs: $trimStartMs, ')
          ..write('trimEndMs: $trimEndMs, ')
          ..write('origin: $origin, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecordingTagsTable extends RecordingTags
    with TableInfo<$RecordingTagsTable, RecordingTagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordingTagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _recordingIdMeta =
      const VerificationMeta('recordingId');
  @override
  late final GeneratedColumn<String> recordingId = GeneratedColumn<String>(
      'recording_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES recordings (id) ON DELETE CASCADE'));
  static const VerificationMeta _tagMeta = const VerificationMeta('tag');
  @override
  late final GeneratedColumn<String> tag = GeneratedColumn<String>(
      'tag', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [recordingId, tag];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recording_tags';
  @override
  VerificationContext validateIntegrity(Insertable<RecordingTagRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('recording_id')) {
      context.handle(
          _recordingIdMeta,
          recordingId.isAcceptableOrUnknown(
              data['recording_id']!, _recordingIdMeta));
    } else if (isInserting) {
      context.missing(_recordingIdMeta);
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
  Set<GeneratedColumn> get $primaryKey => {recordingId, tag};
  @override
  RecordingTagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordingTagRow(
      recordingId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}recording_id'])!,
      tag: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tag'])!,
    );
  }

  @override
  $RecordingTagsTable createAlias(String alias) {
    return $RecordingTagsTable(attachedDatabase, alias);
  }
}

class RecordingTagRow extends DataClass implements Insertable<RecordingTagRow> {
  final String recordingId;
  final String tag;
  const RecordingTagRow({required this.recordingId, required this.tag});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['recording_id'] = Variable<String>(recordingId);
    map['tag'] = Variable<String>(tag);
    return map;
  }

  RecordingTagsCompanion toCompanion(bool nullToAbsent) {
    return RecordingTagsCompanion(
      recordingId: Value(recordingId),
      tag: Value(tag),
    );
  }

  factory RecordingTagRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordingTagRow(
      recordingId: serializer.fromJson<String>(json['recordingId']),
      tag: serializer.fromJson<String>(json['tag']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'recordingId': serializer.toJson<String>(recordingId),
      'tag': serializer.toJson<String>(tag),
    };
  }

  RecordingTagRow copyWith({String? recordingId, String? tag}) =>
      RecordingTagRow(
        recordingId: recordingId ?? this.recordingId,
        tag: tag ?? this.tag,
      );
  RecordingTagRow copyWithCompanion(RecordingTagsCompanion data) {
    return RecordingTagRow(
      recordingId:
          data.recordingId.present ? data.recordingId.value : this.recordingId,
      tag: data.tag.present ? data.tag.value : this.tag,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordingTagRow(')
          ..write('recordingId: $recordingId, ')
          ..write('tag: $tag')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(recordingId, tag);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordingTagRow &&
          other.recordingId == this.recordingId &&
          other.tag == this.tag);
}

class RecordingTagsCompanion extends UpdateCompanion<RecordingTagRow> {
  final Value<String> recordingId;
  final Value<String> tag;
  final Value<int> rowid;
  const RecordingTagsCompanion({
    this.recordingId = const Value.absent(),
    this.tag = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordingTagsCompanion.insert({
    required String recordingId,
    required String tag,
    this.rowid = const Value.absent(),
  })  : recordingId = Value(recordingId),
        tag = Value(tag);
  static Insertable<RecordingTagRow> custom({
    Expression<String>? recordingId,
    Expression<String>? tag,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (recordingId != null) 'recording_id': recordingId,
      if (tag != null) 'tag': tag,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordingTagsCompanion copyWith(
      {Value<String>? recordingId, Value<String>? tag, Value<int>? rowid}) {
    return RecordingTagsCompanion(
      recordingId: recordingId ?? this.recordingId,
      tag: tag ?? this.tag,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (recordingId.present) {
      map['recording_id'] = Variable<String>(recordingId.value);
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
    return (StringBuffer('RecordingTagsCompanion(')
          ..write('recordingId: $recordingId, ')
          ..write('tag: $tag, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AudioDatabase extends GeneratedDatabase {
  _$AudioDatabase(QueryExecutor e) : super(e);
  $AudioDatabaseManager get managers => $AudioDatabaseManager(this);
  late final $RecordingsTable recordings = $RecordingsTable(this);
  late final $RecordingTagsTable recordingTags = $RecordingTagsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities =>
      [recordings, recordingTags];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules(
        [
          WritePropagation(
            on: TableUpdateQuery.onTableName('recordings',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('recording_tags', kind: UpdateKind.delete),
            ],
          ),
        ],
      );
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$RecordingsTableCreateCompanionBuilder = RecordingsCompanion Function({
  required String id,
  required String name,
  Value<String?> description,
  Value<String?> transcript,
  required String kind,
  required int durationMs,
  required String format,
  Value<int> trimStartMs,
  Value<int?> trimEndMs,
  required String origin,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$RecordingsTableUpdateCompanionBuilder = RecordingsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String?> description,
  Value<String?> transcript,
  Value<String> kind,
  Value<int> durationMs,
  Value<String> format,
  Value<int> trimStartMs,
  Value<int?> trimEndMs,
  Value<String> origin,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$RecordingsTableReferences
    extends BaseReferences<_$AudioDatabase, $RecordingsTable, RecordingRow> {
  $$RecordingsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$RecordingTagsTable, List<RecordingTagRow>>
      _recordingTagsRefsTable(_$AudioDatabase db) =>
          MultiTypedResultKey.fromTable(db.recordingTags,
              aliasName: 'recordings__id__recording_tags__recording_id');

  $$RecordingTagsTableProcessedTableManager get recordingTagsRefs {
    final manager = $$RecordingTagsTableTableManager($_db, $_db.recordingTags)
        .filter((f) => f.recordingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_recordingTagsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$RecordingsTableFilterComposer
    extends Composer<_$AudioDatabase, $RecordingsTable> {
  $$RecordingsTableFilterComposer({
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

  ColumnFilters<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get transcript => $composableBuilder(
      column: $table.transcript, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationMs => $composableBuilder(
      column: $table.durationMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get format => $composableBuilder(
      column: $table.format, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get trimStartMs => $composableBuilder(
      column: $table.trimStartMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get trimEndMs => $composableBuilder(
      column: $table.trimEndMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get origin => $composableBuilder(
      column: $table.origin, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  Expression<bool> recordingTagsRefs(
      Expression<bool> Function($$RecordingTagsTableFilterComposer f) f) {
    final $$RecordingTagsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.recordingTags,
        getReferencedColumn: (t) => t.recordingId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$RecordingTagsTableFilterComposer(
              $db: $db,
              $table: $db.recordingTags,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$RecordingsTableOrderingComposer
    extends Composer<_$AudioDatabase, $RecordingsTable> {
  $$RecordingsTableOrderingComposer({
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

  ColumnOrderings<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get transcript => $composableBuilder(
      column: $table.transcript, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationMs => $composableBuilder(
      column: $table.durationMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get format => $composableBuilder(
      column: $table.format, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get trimStartMs => $composableBuilder(
      column: $table.trimStartMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get trimEndMs => $composableBuilder(
      column: $table.trimEndMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get origin => $composableBuilder(
      column: $table.origin, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$RecordingsTableAnnotationComposer
    extends Composer<_$AudioDatabase, $RecordingsTable> {
  $$RecordingsTableAnnotationComposer({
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

  GeneratedColumn<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => column);

  GeneratedColumn<String> get transcript => $composableBuilder(
      column: $table.transcript, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
      column: $table.durationMs, builder: (column) => column);

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<int> get trimStartMs => $composableBuilder(
      column: $table.trimStartMs, builder: (column) => column);

  GeneratedColumn<int> get trimEndMs =>
      $composableBuilder(column: $table.trimEndMs, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> recordingTagsRefs<T extends Object>(
      Expression<T> Function($$RecordingTagsTableAnnotationComposer a) f) {
    final $$RecordingTagsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.recordingTags,
        getReferencedColumn: (t) => t.recordingId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$RecordingTagsTableAnnotationComposer(
              $db: $db,
              $table: $db.recordingTags,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$RecordingsTableTableManager extends RootTableManager<
    _$AudioDatabase,
    $RecordingsTable,
    RecordingRow,
    $$RecordingsTableFilterComposer,
    $$RecordingsTableOrderingComposer,
    $$RecordingsTableAnnotationComposer,
    $$RecordingsTableCreateCompanionBuilder,
    $$RecordingsTableUpdateCompanionBuilder,
    (RecordingRow, $$RecordingsTableReferences),
    RecordingRow,
    PrefetchHooks Function({bool recordingTagsRefs})> {
  $$RecordingsTableTableManager(_$AudioDatabase db, $RecordingsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String?> description = const Value.absent(),
            Value<String?> transcript = const Value.absent(),
            Value<String> kind = const Value.absent(),
            Value<int> durationMs = const Value.absent(),
            Value<String> format = const Value.absent(),
            Value<int> trimStartMs = const Value.absent(),
            Value<int?> trimEndMs = const Value.absent(),
            Value<String> origin = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              RecordingsCompanion(
            id: id,
            name: name,
            description: description,
            transcript: transcript,
            kind: kind,
            durationMs: durationMs,
            format: format,
            trimStartMs: trimStartMs,
            trimEndMs: trimEndMs,
            origin: origin,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String name,
            Value<String?> description = const Value.absent(),
            Value<String?> transcript = const Value.absent(),
            required String kind,
            required int durationMs,
            required String format,
            Value<int> trimStartMs = const Value.absent(),
            Value<int?> trimEndMs = const Value.absent(),
            required String origin,
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              RecordingsCompanion.insert(
            id: id,
            name: name,
            description: description,
            transcript: transcript,
            kind: kind,
            durationMs: durationMs,
            format: format,
            trimStartMs: trimStartMs,
            trimEndMs: trimEndMs,
            origin: origin,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$RecordingsTable, RecordingRow>(table),
                    $$RecordingsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({recordingTagsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (recordingTagsRefs) db.recordingTags
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (recordingTagsRefs)
                    await $_getPrefetchedDataByColumns<
                            RecordingRow,
                            $RecordingsTable,
                            RecordingTagRow,
                            $RecordingTagsTable>(
                        currentTable: table,
                        referencedTable: $$RecordingsTableReferences
                            ._recordingTagsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$RecordingsTableReferences(db, table, p0)
                                .recordingTagsRefs,
                        currentColumn: 'id',
                        referencedColumn: 'recording_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$RecordingsTableProcessedTableManager = ProcessedTableManager<
    _$AudioDatabase,
    $RecordingsTable,
    RecordingRow,
    $$RecordingsTableFilterComposer,
    $$RecordingsTableOrderingComposer,
    $$RecordingsTableAnnotationComposer,
    $$RecordingsTableCreateCompanionBuilder,
    $$RecordingsTableUpdateCompanionBuilder,
    (RecordingRow, $$RecordingsTableReferences),
    RecordingRow,
    PrefetchHooks Function({bool recordingTagsRefs})>;
typedef $$RecordingTagsTableCreateCompanionBuilder = RecordingTagsCompanion
    Function({
  required String recordingId,
  required String tag,
  Value<int> rowid,
});
typedef $$RecordingTagsTableUpdateCompanionBuilder = RecordingTagsCompanion
    Function({
  Value<String> recordingId,
  Value<String> tag,
  Value<int> rowid,
});

final class $$RecordingTagsTableReferences extends BaseReferences<
    _$AudioDatabase, $RecordingTagsTable, RecordingTagRow> {
  $$RecordingTagsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $RecordingsTable _recordingIdTable(_$AudioDatabase db) =>
      db.recordings.createAlias('recording_tags__recording_id__recordings__id');

  $$RecordingsTableProcessedTableManager get recordingId {
    final $_column = $_itemColumn<String>('recording_id')!;

    final manager = $$RecordingsTableTableManager($_db, $_db.recordings)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$RecordingTagsTableFilterComposer
    extends Composer<_$AudioDatabase, $RecordingTagsTable> {
  $$RecordingTagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get tag => $composableBuilder(
      column: $table.tag, builder: (column) => ColumnFilters(column));

  $$RecordingsTableFilterComposer get recordingId {
    final $$RecordingsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.recordingId,
        referencedTable: $db.recordings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$RecordingsTableFilterComposer(
              $db: $db,
              $table: $db.recordings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$RecordingTagsTableOrderingComposer
    extends Composer<_$AudioDatabase, $RecordingTagsTable> {
  $$RecordingTagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get tag => $composableBuilder(
      column: $table.tag, builder: (column) => ColumnOrderings(column));

  $$RecordingsTableOrderingComposer get recordingId {
    final $$RecordingsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.recordingId,
        referencedTable: $db.recordings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$RecordingsTableOrderingComposer(
              $db: $db,
              $table: $db.recordings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$RecordingTagsTableAnnotationComposer
    extends Composer<_$AudioDatabase, $RecordingTagsTable> {
  $$RecordingTagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get tag =>
      $composableBuilder(column: $table.tag, builder: (column) => column);

  $$RecordingsTableAnnotationComposer get recordingId {
    final $$RecordingsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.recordingId,
        referencedTable: $db.recordings,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$RecordingsTableAnnotationComposer(
              $db: $db,
              $table: $db.recordings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$RecordingTagsTableTableManager extends RootTableManager<
    _$AudioDatabase,
    $RecordingTagsTable,
    RecordingTagRow,
    $$RecordingTagsTableFilterComposer,
    $$RecordingTagsTableOrderingComposer,
    $$RecordingTagsTableAnnotationComposer,
    $$RecordingTagsTableCreateCompanionBuilder,
    $$RecordingTagsTableUpdateCompanionBuilder,
    (RecordingTagRow, $$RecordingTagsTableReferences),
    RecordingTagRow,
    PrefetchHooks Function({bool recordingId})> {
  $$RecordingTagsTableTableManager(
      _$AudioDatabase db, $RecordingTagsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordingTagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordingTagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordingTagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> recordingId = const Value.absent(),
            Value<String> tag = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              RecordingTagsCompanion(
            recordingId: recordingId,
            tag: tag,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String recordingId,
            required String tag,
            Value<int> rowid = const Value.absent(),
          }) =>
              RecordingTagsCompanion.insert(
            recordingId: recordingId,
            tag: tag,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$RecordingTagsTable, RecordingTagRow>(table),
                    $$RecordingTagsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({recordingId = false}) {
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
                if (recordingId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.recordingId,
                    referencedTable:
                        $$RecordingTagsTableReferences._recordingIdTable(db),
                    referencedColumn:
                        $$RecordingTagsTableReferences._recordingIdTable(db).id,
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

typedef $$RecordingTagsTableProcessedTableManager = ProcessedTableManager<
    _$AudioDatabase,
    $RecordingTagsTable,
    RecordingTagRow,
    $$RecordingTagsTableFilterComposer,
    $$RecordingTagsTableOrderingComposer,
    $$RecordingTagsTableAnnotationComposer,
    $$RecordingTagsTableCreateCompanionBuilder,
    $$RecordingTagsTableUpdateCompanionBuilder,
    (RecordingTagRow, $$RecordingTagsTableReferences),
    RecordingTagRow,
    PrefetchHooks Function({bool recordingId})>;

class $AudioDatabaseManager {
  final _$AudioDatabase _db;
  $AudioDatabaseManager(this._db);
  $$RecordingsTableTableManager get recordings =>
      $$RecordingsTableTableManager(_db, _db.recordings);
  $$RecordingTagsTableTableManager get recordingTags =>
      $$RecordingTagsTableTableManager(_db, _db.recordingTags);
}
