// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notes_database.dart';

// ignore_for_file: type=lint
class $NoteFoldersTable extends NoteFolders
    with TableInfo<$NoteFoldersTable, NoteFolderRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NoteFoldersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('notes'),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDefaultMeta = const VerificationMeta(
    'isDefault',
  );
  @override
  late final GeneratedColumn<bool> isDefault = GeneratedColumn<bool>(
    'is_default',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_default" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedByMeta = const VerificationMeta(
    'updatedBy',
  );
  @override
  late final GeneratedColumn<String> updatedBy = GeneratedColumn<String>(
    'updated_by',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _pendingMeta = const VerificationMeta(
    'pending',
  );
  @override
  late final GeneratedColumn<int> pending = GeneratedColumn<int>(
    'pending',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _editsMeta = const VerificationMeta('edits');
  @override
  late final GeneratedColumn<int> edits = GeneratedColumn<int>(
    'edits',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    kind,
    position,
    isDefault,
    rev,
    seq,
    updatedAt,
    updatedBy,
    deleted,
    pending,
    edits,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'note_folders';
  @override
  VerificationContext validateIntegrity(
    Insertable<NoteFolderRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('is_default')) {
      context.handle(
        _isDefaultMeta,
        isDefault.isAcceptableOrUnknown(data['is_default']!, _isDefaultMeta),
      );
    }
    if (data.containsKey('rev')) {
      context.handle(
        _revMeta,
        rev.isAcceptableOrUnknown(data['rev']!, _revMeta),
      );
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('updated_by')) {
      context.handle(
        _updatedByMeta,
        updatedBy.isAcceptableOrUnknown(data['updated_by']!, _updatedByMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('pending')) {
      context.handle(
        _pendingMeta,
        pending.isAcceptableOrUnknown(data['pending']!, _pendingMeta),
      );
    }
    if (data.containsKey('edits')) {
      context.handle(
        _editsMeta,
        edits.isAcceptableOrUnknown(data['edits']!, _editsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NoteFolderRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NoteFolderRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      isDefault: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_default'],
      )!,
      rev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rev'],
      ),
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      updatedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_by'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      pending: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pending'],
      )!,
      edits: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}edits'],
      )!,
    );
  }

  @override
  $NoteFoldersTable createAlias(String alias) {
    return $NoteFoldersTable(attachedDatabase, alias);
  }
}

class NoteFolderRow extends DataClass implements Insertable<NoteFolderRow> {
  final String id;
  final String name;

  /// `notes` or `checklist` (every note of it is a task).
  final String kind;
  final int position;

  /// The one folder every client knows (`kDefaultNoteFolderId`): renamed,
  /// never deleted.
  final bool isDefault;

  /// The server's revision and sequence number; null: the server has not
  /// seen it yet.
  final int? rev;
  final int? seq;
  final DateTime updatedAt;

  /// Who changed it last (a device's name, `agent`, `cleanup`; empty: here,
  /// not yet uploaded).
  final String updatedBy;

  /// Deleted here and not yet uploaded (the server's tombstones are not
  /// kept).
  final bool deleted;

  /// [FolderFields] changed here; 0: nothing to upload.
  final int pending;

  /// Local writes so far.
  final int edits;
  const NoteFolderRow({
    required this.id,
    required this.name,
    required this.kind,
    required this.position,
    required this.isDefault,
    this.rev,
    this.seq,
    required this.updatedAt,
    required this.updatedBy,
    required this.deleted,
    required this.pending,
    required this.edits,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['kind'] = Variable<String>(kind);
    map['position'] = Variable<int>(position);
    map['is_default'] = Variable<bool>(isDefault);
    if (!nullToAbsent || rev != null) {
      map['rev'] = Variable<int>(rev);
    }
    if (!nullToAbsent || seq != null) {
      map['seq'] = Variable<int>(seq);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['updated_by'] = Variable<String>(updatedBy);
    map['deleted'] = Variable<bool>(deleted);
    map['pending'] = Variable<int>(pending);
    map['edits'] = Variable<int>(edits);
    return map;
  }

  NoteFoldersCompanion toCompanion(bool nullToAbsent) {
    return NoteFoldersCompanion(
      id: Value(id),
      name: Value(name),
      kind: Value(kind),
      position: Value(position),
      isDefault: Value(isDefault),
      rev: rev == null && nullToAbsent ? const Value.absent() : Value(rev),
      seq: seq == null && nullToAbsent ? const Value.absent() : Value(seq),
      updatedAt: Value(updatedAt),
      updatedBy: Value(updatedBy),
      deleted: Value(deleted),
      pending: Value(pending),
      edits: Value(edits),
    );
  }

  factory NoteFolderRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NoteFolderRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      kind: serializer.fromJson<String>(json['kind']),
      position: serializer.fromJson<int>(json['position']),
      isDefault: serializer.fromJson<bool>(json['isDefault']),
      rev: serializer.fromJson<int?>(json['rev']),
      seq: serializer.fromJson<int?>(json['seq']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      updatedBy: serializer.fromJson<String>(json['updatedBy']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      pending: serializer.fromJson<int>(json['pending']),
      edits: serializer.fromJson<int>(json['edits']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'kind': serializer.toJson<String>(kind),
      'position': serializer.toJson<int>(position),
      'isDefault': serializer.toJson<bool>(isDefault),
      'rev': serializer.toJson<int?>(rev),
      'seq': serializer.toJson<int?>(seq),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'updatedBy': serializer.toJson<String>(updatedBy),
      'deleted': serializer.toJson<bool>(deleted),
      'pending': serializer.toJson<int>(pending),
      'edits': serializer.toJson<int>(edits),
    };
  }

  NoteFolderRow copyWith({
    String? id,
    String? name,
    String? kind,
    int? position,
    bool? isDefault,
    Value<int?> rev = const Value.absent(),
    Value<int?> seq = const Value.absent(),
    DateTime? updatedAt,
    String? updatedBy,
    bool? deleted,
    int? pending,
    int? edits,
  }) => NoteFolderRow(
    id: id ?? this.id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    position: position ?? this.position,
    isDefault: isDefault ?? this.isDefault,
    rev: rev.present ? rev.value : this.rev,
    seq: seq.present ? seq.value : this.seq,
    updatedAt: updatedAt ?? this.updatedAt,
    updatedBy: updatedBy ?? this.updatedBy,
    deleted: deleted ?? this.deleted,
    pending: pending ?? this.pending,
    edits: edits ?? this.edits,
  );
  NoteFolderRow copyWithCompanion(NoteFoldersCompanion data) {
    return NoteFolderRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      kind: data.kind.present ? data.kind.value : this.kind,
      position: data.position.present ? data.position.value : this.position,
      isDefault: data.isDefault.present ? data.isDefault.value : this.isDefault,
      rev: data.rev.present ? data.rev.value : this.rev,
      seq: data.seq.present ? data.seq.value : this.seq,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      updatedBy: data.updatedBy.present ? data.updatedBy.value : this.updatedBy,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      pending: data.pending.present ? data.pending.value : this.pending,
      edits: data.edits.present ? data.edits.value : this.edits,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NoteFolderRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('position: $position, ')
          ..write('isDefault: $isDefault, ')
          ..write('rev: $rev, ')
          ..write('seq: $seq, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('deleted: $deleted, ')
          ..write('pending: $pending, ')
          ..write('edits: $edits')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    kind,
    position,
    isDefault,
    rev,
    seq,
    updatedAt,
    updatedBy,
    deleted,
    pending,
    edits,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NoteFolderRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.kind == this.kind &&
          other.position == this.position &&
          other.isDefault == this.isDefault &&
          other.rev == this.rev &&
          other.seq == this.seq &&
          other.updatedAt == this.updatedAt &&
          other.updatedBy == this.updatedBy &&
          other.deleted == this.deleted &&
          other.pending == this.pending &&
          other.edits == this.edits);
}

class NoteFoldersCompanion extends UpdateCompanion<NoteFolderRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> kind;
  final Value<int> position;
  final Value<bool> isDefault;
  final Value<int?> rev;
  final Value<int?> seq;
  final Value<DateTime> updatedAt;
  final Value<String> updatedBy;
  final Value<bool> deleted;
  final Value<int> pending;
  final Value<int> edits;
  final Value<int> rowid;
  const NoteFoldersCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.kind = const Value.absent(),
    this.position = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.rev = const Value.absent(),
    this.seq = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.updatedBy = const Value.absent(),
    this.deleted = const Value.absent(),
    this.pending = const Value.absent(),
    this.edits = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NoteFoldersCompanion.insert({
    required String id,
    required String name,
    this.kind = const Value.absent(),
    this.position = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.rev = const Value.absent(),
    this.seq = const Value.absent(),
    required DateTime updatedAt,
    this.updatedBy = const Value.absent(),
    this.deleted = const Value.absent(),
    this.pending = const Value.absent(),
    this.edits = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       updatedAt = Value(updatedAt);
  static Insertable<NoteFolderRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? kind,
    Expression<int>? position,
    Expression<bool>? isDefault,
    Expression<int>? rev,
    Expression<int>? seq,
    Expression<DateTime>? updatedAt,
    Expression<String>? updatedBy,
    Expression<bool>? deleted,
    Expression<int>? pending,
    Expression<int>? edits,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (kind != null) 'kind': kind,
      if (position != null) 'position': position,
      if (isDefault != null) 'is_default': isDefault,
      if (rev != null) 'rev': rev,
      if (seq != null) 'seq': seq,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (updatedBy != null) 'updated_by': updatedBy,
      if (deleted != null) 'deleted': deleted,
      if (pending != null) 'pending': pending,
      if (edits != null) 'edits': edits,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NoteFoldersCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? kind,
    Value<int>? position,
    Value<bool>? isDefault,
    Value<int?>? rev,
    Value<int?>? seq,
    Value<DateTime>? updatedAt,
    Value<String>? updatedBy,
    Value<bool>? deleted,
    Value<int>? pending,
    Value<int>? edits,
    Value<int>? rowid,
  }) {
    return NoteFoldersCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      position: position ?? this.position,
      isDefault: isDefault ?? this.isDefault,
      rev: rev ?? this.rev,
      seq: seq ?? this.seq,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
      deleted: deleted ?? this.deleted,
      pending: pending ?? this.pending,
      edits: edits ?? this.edits,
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
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (isDefault.present) {
      map['is_default'] = Variable<bool>(isDefault.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (updatedBy.present) {
      map['updated_by'] = Variable<String>(updatedBy.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (pending.present) {
      map['pending'] = Variable<int>(pending.value);
    }
    if (edits.present) {
      map['edits'] = Variable<int>(edits.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NoteFoldersCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('position: $position, ')
          ..write('isDefault: $isDefault, ')
          ..write('rev: $rev, ')
          ..write('seq: $seq, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('deleted: $deleted, ')
          ..write('pending: $pending, ')
          ..write('edits: $edits, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NotesTable extends Notes with TableInfo<$NotesTable, NoteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _doneMeta = const VerificationMeta('done');
  @override
  late final GeneratedColumn<bool> done = GeneratedColumn<bool>(
    'done',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("done" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _pinnedMeta = const VerificationMeta('pinned');
  @override
  late final GeneratedColumn<bool> pinned = GeneratedColumn<bool>(
    'pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bodyRevMeta = const VerificationMeta(
    'bodyRev',
  );
  @override
  late final GeneratedColumn<int> bodyRev = GeneratedColumn<int>(
    'body_rev',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedByMeta = const VerificationMeta(
    'updatedBy',
  );
  @override
  late final GeneratedColumn<String> updatedBy = GeneratedColumn<String>(
    'updated_by',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _trashedAtMeta = const VerificationMeta(
    'trashedAt',
  );
  @override
  late final GeneratedColumn<DateTime> trashedAt = GeneratedColumn<DateTime>(
    'trashed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _purgedMeta = const VerificationMeta('purged');
  @override
  late final GeneratedColumn<bool> purged = GeneratedColumn<bool>(
    'purged',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("purged" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _pendingMeta = const VerificationMeta(
    'pending',
  );
  @override
  late final GeneratedColumn<int> pending = GeneratedColumn<int>(
    'pending',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _editsMeta = const VerificationMeta('edits');
  @override
  late final GeneratedColumn<int> edits = GeneratedColumn<int>(
    'edits',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    folderId,
    title,
    body,
    done,
    pinned,
    position,
    rev,
    bodyRev,
    seq,
    createdAt,
    updatedAt,
    updatedBy,
    trashedAt,
    purged,
    pending,
    edits,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<NoteRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_folderIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    }
    if (data.containsKey('done')) {
      context.handle(
        _doneMeta,
        done.isAcceptableOrUnknown(data['done']!, _doneMeta),
      );
    }
    if (data.containsKey('pinned')) {
      context.handle(
        _pinnedMeta,
        pinned.isAcceptableOrUnknown(data['pinned']!, _pinnedMeta),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('rev')) {
      context.handle(
        _revMeta,
        rev.isAcceptableOrUnknown(data['rev']!, _revMeta),
      );
    }
    if (data.containsKey('body_rev')) {
      context.handle(
        _bodyRevMeta,
        bodyRev.isAcceptableOrUnknown(data['body_rev']!, _bodyRevMeta),
      );
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('updated_by')) {
      context.handle(
        _updatedByMeta,
        updatedBy.isAcceptableOrUnknown(data['updated_by']!, _updatedByMeta),
      );
    }
    if (data.containsKey('trashed_at')) {
      context.handle(
        _trashedAtMeta,
        trashedAt.isAcceptableOrUnknown(data['trashed_at']!, _trashedAtMeta),
      );
    }
    if (data.containsKey('purged')) {
      context.handle(
        _purgedMeta,
        purged.isAcceptableOrUnknown(data['purged']!, _purgedMeta),
      );
    }
    if (data.containsKey('pending')) {
      context.handle(
        _pendingMeta,
        pending.isAcceptableOrUnknown(data['pending']!, _pendingMeta),
      );
    }
    if (data.containsKey('edits')) {
      context.handle(
        _editsMeta,
        edits.isAcceptableOrUnknown(data['edits']!, _editsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NoteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NoteRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      done: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}done'],
      )!,
      pinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pinned'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      rev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rev'],
      ),
      bodyRev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}body_rev'],
      ),
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      updatedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_by'],
      )!,
      trashedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}trashed_at'],
      ),
      purged: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}purged'],
      )!,
      pending: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pending'],
      )!,
      edits: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}edits'],
      )!,
    );
  }

  @override
  $NotesTable createAlias(String alias) {
    return $NotesTable(attachedDatabase, alias);
  }
}

class NoteRow extends DataClass implements Insertable<NoteRow> {
  final String id;
  final String folderId;
  final String title;

  /// A Markdown subset: a `- [ ] ` / `- [x] ` line is an item.
  final String body;

  /// A task's tick (in a checklist folder).
  final bool done;
  final bool pinned;
  final int position;

  /// The server's revision; null: the server has not seen it yet.
  final int? rev;

  /// The server's body revision this body started from (an upload's
  /// `base_body_rev`); null: the server has not seen it.
  final int? bodyRev;
  final int? seq;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String updatedBy;

  /// In the Trash since then.
  final DateTime? trashedAt;

  /// Deleted for good here, not yet uploaded (title and body are empty).
  final bool purged;

  /// [NoteFields] changed here; 0: nothing to upload.
  final int pending;

  /// Local writes so far.
  final int edits;
  const NoteRow({
    required this.id,
    required this.folderId,
    required this.title,
    required this.body,
    required this.done,
    required this.pinned,
    required this.position,
    this.rev,
    this.bodyRev,
    this.seq,
    required this.createdAt,
    required this.updatedAt,
    required this.updatedBy,
    this.trashedAt,
    required this.purged,
    required this.pending,
    required this.edits,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['folder_id'] = Variable<String>(folderId);
    map['title'] = Variable<String>(title);
    map['body'] = Variable<String>(body);
    map['done'] = Variable<bool>(done);
    map['pinned'] = Variable<bool>(pinned);
    map['position'] = Variable<int>(position);
    if (!nullToAbsent || rev != null) {
      map['rev'] = Variable<int>(rev);
    }
    if (!nullToAbsent || bodyRev != null) {
      map['body_rev'] = Variable<int>(bodyRev);
    }
    if (!nullToAbsent || seq != null) {
      map['seq'] = Variable<int>(seq);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['updated_by'] = Variable<String>(updatedBy);
    if (!nullToAbsent || trashedAt != null) {
      map['trashed_at'] = Variable<DateTime>(trashedAt);
    }
    map['purged'] = Variable<bool>(purged);
    map['pending'] = Variable<int>(pending);
    map['edits'] = Variable<int>(edits);
    return map;
  }

  NotesCompanion toCompanion(bool nullToAbsent) {
    return NotesCompanion(
      id: Value(id),
      folderId: Value(folderId),
      title: Value(title),
      body: Value(body),
      done: Value(done),
      pinned: Value(pinned),
      position: Value(position),
      rev: rev == null && nullToAbsent ? const Value.absent() : Value(rev),
      bodyRev: bodyRev == null && nullToAbsent
          ? const Value.absent()
          : Value(bodyRev),
      seq: seq == null && nullToAbsent ? const Value.absent() : Value(seq),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      updatedBy: Value(updatedBy),
      trashedAt: trashedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(trashedAt),
      purged: Value(purged),
      pending: Value(pending),
      edits: Value(edits),
    );
  }

  factory NoteRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NoteRow(
      id: serializer.fromJson<String>(json['id']),
      folderId: serializer.fromJson<String>(json['folderId']),
      title: serializer.fromJson<String>(json['title']),
      body: serializer.fromJson<String>(json['body']),
      done: serializer.fromJson<bool>(json['done']),
      pinned: serializer.fromJson<bool>(json['pinned']),
      position: serializer.fromJson<int>(json['position']),
      rev: serializer.fromJson<int?>(json['rev']),
      bodyRev: serializer.fromJson<int?>(json['bodyRev']),
      seq: serializer.fromJson<int?>(json['seq']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      updatedBy: serializer.fromJson<String>(json['updatedBy']),
      trashedAt: serializer.fromJson<DateTime?>(json['trashedAt']),
      purged: serializer.fromJson<bool>(json['purged']),
      pending: serializer.fromJson<int>(json['pending']),
      edits: serializer.fromJson<int>(json['edits']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'folderId': serializer.toJson<String>(folderId),
      'title': serializer.toJson<String>(title),
      'body': serializer.toJson<String>(body),
      'done': serializer.toJson<bool>(done),
      'pinned': serializer.toJson<bool>(pinned),
      'position': serializer.toJson<int>(position),
      'rev': serializer.toJson<int?>(rev),
      'bodyRev': serializer.toJson<int?>(bodyRev),
      'seq': serializer.toJson<int?>(seq),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'updatedBy': serializer.toJson<String>(updatedBy),
      'trashedAt': serializer.toJson<DateTime?>(trashedAt),
      'purged': serializer.toJson<bool>(purged),
      'pending': serializer.toJson<int>(pending),
      'edits': serializer.toJson<int>(edits),
    };
  }

  NoteRow copyWith({
    String? id,
    String? folderId,
    String? title,
    String? body,
    bool? done,
    bool? pinned,
    int? position,
    Value<int?> rev = const Value.absent(),
    Value<int?> bodyRev = const Value.absent(),
    Value<int?> seq = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
    String? updatedBy,
    Value<DateTime?> trashedAt = const Value.absent(),
    bool? purged,
    int? pending,
    int? edits,
  }) => NoteRow(
    id: id ?? this.id,
    folderId: folderId ?? this.folderId,
    title: title ?? this.title,
    body: body ?? this.body,
    done: done ?? this.done,
    pinned: pinned ?? this.pinned,
    position: position ?? this.position,
    rev: rev.present ? rev.value : this.rev,
    bodyRev: bodyRev.present ? bodyRev.value : this.bodyRev,
    seq: seq.present ? seq.value : this.seq,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    updatedBy: updatedBy ?? this.updatedBy,
    trashedAt: trashedAt.present ? trashedAt.value : this.trashedAt,
    purged: purged ?? this.purged,
    pending: pending ?? this.pending,
    edits: edits ?? this.edits,
  );
  NoteRow copyWithCompanion(NotesCompanion data) {
    return NoteRow(
      id: data.id.present ? data.id.value : this.id,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      title: data.title.present ? data.title.value : this.title,
      body: data.body.present ? data.body.value : this.body,
      done: data.done.present ? data.done.value : this.done,
      pinned: data.pinned.present ? data.pinned.value : this.pinned,
      position: data.position.present ? data.position.value : this.position,
      rev: data.rev.present ? data.rev.value : this.rev,
      bodyRev: data.bodyRev.present ? data.bodyRev.value : this.bodyRev,
      seq: data.seq.present ? data.seq.value : this.seq,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      updatedBy: data.updatedBy.present ? data.updatedBy.value : this.updatedBy,
      trashedAt: data.trashedAt.present ? data.trashedAt.value : this.trashedAt,
      purged: data.purged.present ? data.purged.value : this.purged,
      pending: data.pending.present ? data.pending.value : this.pending,
      edits: data.edits.present ? data.edits.value : this.edits,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NoteRow(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('done: $done, ')
          ..write('pinned: $pinned, ')
          ..write('position: $position, ')
          ..write('rev: $rev, ')
          ..write('bodyRev: $bodyRev, ')
          ..write('seq: $seq, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('purged: $purged, ')
          ..write('pending: $pending, ')
          ..write('edits: $edits')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    folderId,
    title,
    body,
    done,
    pinned,
    position,
    rev,
    bodyRev,
    seq,
    createdAt,
    updatedAt,
    updatedBy,
    trashedAt,
    purged,
    pending,
    edits,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NoteRow &&
          other.id == this.id &&
          other.folderId == this.folderId &&
          other.title == this.title &&
          other.body == this.body &&
          other.done == this.done &&
          other.pinned == this.pinned &&
          other.position == this.position &&
          other.rev == this.rev &&
          other.bodyRev == this.bodyRev &&
          other.seq == this.seq &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.updatedBy == this.updatedBy &&
          other.trashedAt == this.trashedAt &&
          other.purged == this.purged &&
          other.pending == this.pending &&
          other.edits == this.edits);
}

class NotesCompanion extends UpdateCompanion<NoteRow> {
  final Value<String> id;
  final Value<String> folderId;
  final Value<String> title;
  final Value<String> body;
  final Value<bool> done;
  final Value<bool> pinned;
  final Value<int> position;
  final Value<int?> rev;
  final Value<int?> bodyRev;
  final Value<int?> seq;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> updatedBy;
  final Value<DateTime?> trashedAt;
  final Value<bool> purged;
  final Value<int> pending;
  final Value<int> edits;
  final Value<int> rowid;
  const NotesCompanion({
    this.id = const Value.absent(),
    this.folderId = const Value.absent(),
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.done = const Value.absent(),
    this.pinned = const Value.absent(),
    this.position = const Value.absent(),
    this.rev = const Value.absent(),
    this.bodyRev = const Value.absent(),
    this.seq = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.updatedBy = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.purged = const Value.absent(),
    this.pending = const Value.absent(),
    this.edits = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotesCompanion.insert({
    required String id,
    required String folderId,
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.done = const Value.absent(),
    this.pinned = const Value.absent(),
    this.position = const Value.absent(),
    this.rev = const Value.absent(),
    this.bodyRev = const Value.absent(),
    this.seq = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.updatedBy = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.purged = const Value.absent(),
    this.pending = const Value.absent(),
    this.edits = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       folderId = Value(folderId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<NoteRow> custom({
    Expression<String>? id,
    Expression<String>? folderId,
    Expression<String>? title,
    Expression<String>? body,
    Expression<bool>? done,
    Expression<bool>? pinned,
    Expression<int>? position,
    Expression<int>? rev,
    Expression<int>? bodyRev,
    Expression<int>? seq,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? updatedBy,
    Expression<DateTime>? trashedAt,
    Expression<bool>? purged,
    Expression<int>? pending,
    Expression<int>? edits,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (folderId != null) 'folder_id': folderId,
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (done != null) 'done': done,
      if (pinned != null) 'pinned': pinned,
      if (position != null) 'position': position,
      if (rev != null) 'rev': rev,
      if (bodyRev != null) 'body_rev': bodyRev,
      if (seq != null) 'seq': seq,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (updatedBy != null) 'updated_by': updatedBy,
      if (trashedAt != null) 'trashed_at': trashedAt,
      if (purged != null) 'purged': purged,
      if (pending != null) 'pending': pending,
      if (edits != null) 'edits': edits,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotesCompanion copyWith({
    Value<String>? id,
    Value<String>? folderId,
    Value<String>? title,
    Value<String>? body,
    Value<bool>? done,
    Value<bool>? pinned,
    Value<int>? position,
    Value<int?>? rev,
    Value<int?>? bodyRev,
    Value<int?>? seq,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? updatedBy,
    Value<DateTime?>? trashedAt,
    Value<bool>? purged,
    Value<int>? pending,
    Value<int>? edits,
    Value<int>? rowid,
  }) {
    return NotesCompanion(
      id: id ?? this.id,
      folderId: folderId ?? this.folderId,
      title: title ?? this.title,
      body: body ?? this.body,
      done: done ?? this.done,
      pinned: pinned ?? this.pinned,
      position: position ?? this.position,
      rev: rev ?? this.rev,
      bodyRev: bodyRev ?? this.bodyRev,
      seq: seq ?? this.seq,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
      trashedAt: trashedAt ?? this.trashedAt,
      purged: purged ?? this.purged,
      pending: pending ?? this.pending,
      edits: edits ?? this.edits,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (done.present) {
      map['done'] = Variable<bool>(done.value);
    }
    if (pinned.present) {
      map['pinned'] = Variable<bool>(pinned.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (bodyRev.present) {
      map['body_rev'] = Variable<int>(bodyRev.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (updatedBy.present) {
      map['updated_by'] = Variable<String>(updatedBy.value);
    }
    if (trashedAt.present) {
      map['trashed_at'] = Variable<DateTime>(trashedAt.value);
    }
    if (purged.present) {
      map['purged'] = Variable<bool>(purged.value);
    }
    if (pending.present) {
      map['pending'] = Variable<int>(pending.value);
    }
    if (edits.present) {
      map['edits'] = Variable<int>(edits.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotesCompanion(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('done: $done, ')
          ..write('pinned: $pinned, ')
          ..write('position: $position, ')
          ..write('rev: $rev, ')
          ..write('bodyRev: $bodyRev, ')
          ..write('seq: $seq, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('purged: $purged, ')
          ..write('pending: $pending, ')
          ..write('edits: $edits, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NotesMetaTable extends NotesMeta
    with TableInfo<$NotesMetaTable, NotesMetaRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotesMetaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notes_meta';
  @override
  VerificationContext validateIntegrity(
    Insertable<NotesMetaRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  NotesMetaRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NotesMetaRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $NotesMetaTable createAlias(String alias) {
    return $NotesMetaTable(attachedDatabase, alias);
  }
}

class NotesMetaRow extends DataClass implements Insertable<NotesMetaRow> {
  final String key;
  final String value;
  const NotesMetaRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  NotesMetaCompanion toCompanion(bool nullToAbsent) {
    return NotesMetaCompanion(key: Value(key), value: Value(value));
  }

  factory NotesMetaRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NotesMetaRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  NotesMetaRow copyWith({String? key, String? value}) =>
      NotesMetaRow(key: key ?? this.key, value: value ?? this.value);
  NotesMetaRow copyWithCompanion(NotesMetaCompanion data) {
    return NotesMetaRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NotesMetaRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NotesMetaRow &&
          other.key == this.key &&
          other.value == this.value);
}

class NotesMetaCompanion extends UpdateCompanion<NotesMetaRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const NotesMetaCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotesMetaCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<NotesMetaRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotesMetaCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return NotesMetaCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotesMetaCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$NotesDatabase extends GeneratedDatabase {
  _$NotesDatabase(QueryExecutor e) : super(e);
  $NotesDatabaseManager get managers => $NotesDatabaseManager(this);
  late final $NoteFoldersTable noteFolders = $NoteFoldersTable(this);
  late final $NotesTable notes = $NotesTable(this);
  late final $NotesMetaTable notesMeta = $NotesMetaTable(this);
  late final Index notesByFolder = Index(
    'notes_by_folder',
    'CREATE INDEX notes_by_folder ON notes (folder_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    noteFolders,
    notes,
    notesMeta,
    notesByFolder,
  ];
}

typedef $$NoteFoldersTableCreateCompanionBuilder =
    NoteFoldersCompanion Function({
      required String id,
      required String name,
      Value<String> kind,
      Value<int> position,
      Value<bool> isDefault,
      Value<int?> rev,
      Value<int?> seq,
      required DateTime updatedAt,
      Value<String> updatedBy,
      Value<bool> deleted,
      Value<int> pending,
      Value<int> edits,
      Value<int> rowid,
    });
typedef $$NoteFoldersTableUpdateCompanionBuilder =
    NoteFoldersCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> kind,
      Value<int> position,
      Value<bool> isDefault,
      Value<int?> rev,
      Value<int?> seq,
      Value<DateTime> updatedAt,
      Value<String> updatedBy,
      Value<bool> deleted,
      Value<int> pending,
      Value<int> edits,
      Value<int> rowid,
    });

class $$NoteFoldersTableFilterComposer
    extends Composer<_$NotesDatabase, $NoteFoldersTable> {
  $$NoteFoldersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rev => $composableBuilder(
    column: $table.rev,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pending => $composableBuilder(
    column: $table.pending,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get edits => $composableBuilder(
    column: $table.edits,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NoteFoldersTableOrderingComposer
    extends Composer<_$NotesDatabase, $NoteFoldersTable> {
  $$NoteFoldersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rev => $composableBuilder(
    column: $table.rev,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pending => $composableBuilder(
    column: $table.pending,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get edits => $composableBuilder(
    column: $table.edits,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NoteFoldersTableAnnotationComposer
    extends Composer<_$NotesDatabase, $NoteFoldersTable> {
  $$NoteFoldersTableAnnotationComposer({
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

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => column);

  GeneratedColumn<int> get rev =>
      $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get updatedBy =>
      $composableBuilder(column: $table.updatedBy, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<int> get pending =>
      $composableBuilder(column: $table.pending, builder: (column) => column);

  GeneratedColumn<int> get edits =>
      $composableBuilder(column: $table.edits, builder: (column) => column);
}

class $$NoteFoldersTableTableManager
    extends
        RootTableManager<
          _$NotesDatabase,
          $NoteFoldersTable,
          NoteFolderRow,
          $$NoteFoldersTableFilterComposer,
          $$NoteFoldersTableOrderingComposer,
          $$NoteFoldersTableAnnotationComposer,
          $$NoteFoldersTableCreateCompanionBuilder,
          $$NoteFoldersTableUpdateCompanionBuilder,
          (
            NoteFolderRow,
            BaseReferences<_$NotesDatabase, $NoteFoldersTable, NoteFolderRow>,
          ),
          NoteFolderRow,
          PrefetchHooks Function()
        > {
  $$NoteFoldersTableTableManager(_$NotesDatabase db, $NoteFoldersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NoteFoldersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NoteFoldersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NoteFoldersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<int?> rev = const Value.absent(),
                Value<int?> seq = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> updatedBy = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<int> pending = const Value.absent(),
                Value<int> edits = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NoteFoldersCompanion(
                id: id,
                name: name,
                kind: kind,
                position: position,
                isDefault: isDefault,
                rev: rev,
                seq: seq,
                updatedAt: updatedAt,
                updatedBy: updatedBy,
                deleted: deleted,
                pending: pending,
                edits: edits,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> kind = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<int?> rev = const Value.absent(),
                Value<int?> seq = const Value.absent(),
                required DateTime updatedAt,
                Value<String> updatedBy = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<int> pending = const Value.absent(),
                Value<int> edits = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NoteFoldersCompanion.insert(
                id: id,
                name: name,
                kind: kind,
                position: position,
                isDefault: isDefault,
                rev: rev,
                seq: seq,
                updatedAt: updatedAt,
                updatedBy: updatedBy,
                deleted: deleted,
                pending: pending,
                edits: edits,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NoteFoldersTableProcessedTableManager =
    ProcessedTableManager<
      _$NotesDatabase,
      $NoteFoldersTable,
      NoteFolderRow,
      $$NoteFoldersTableFilterComposer,
      $$NoteFoldersTableOrderingComposer,
      $$NoteFoldersTableAnnotationComposer,
      $$NoteFoldersTableCreateCompanionBuilder,
      $$NoteFoldersTableUpdateCompanionBuilder,
      (
        NoteFolderRow,
        BaseReferences<_$NotesDatabase, $NoteFoldersTable, NoteFolderRow>,
      ),
      NoteFolderRow,
      PrefetchHooks Function()
    >;
typedef $$NotesTableCreateCompanionBuilder =
    NotesCompanion Function({
      required String id,
      required String folderId,
      Value<String> title,
      Value<String> body,
      Value<bool> done,
      Value<bool> pinned,
      Value<int> position,
      Value<int?> rev,
      Value<int?> bodyRev,
      Value<int?> seq,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<String> updatedBy,
      Value<DateTime?> trashedAt,
      Value<bool> purged,
      Value<int> pending,
      Value<int> edits,
      Value<int> rowid,
    });
typedef $$NotesTableUpdateCompanionBuilder =
    NotesCompanion Function({
      Value<String> id,
      Value<String> folderId,
      Value<String> title,
      Value<String> body,
      Value<bool> done,
      Value<bool> pinned,
      Value<int> position,
      Value<int?> rev,
      Value<int?> bodyRev,
      Value<int?> seq,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> updatedBy,
      Value<DateTime?> trashedAt,
      Value<bool> purged,
      Value<int> pending,
      Value<int> edits,
      Value<int> rowid,
    });

class $$NotesTableFilterComposer
    extends Composer<_$NotesDatabase, $NotesTable> {
  $$NotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get done => $composableBuilder(
    column: $table.done,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rev => $composableBuilder(
    column: $table.rev,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bodyRev => $composableBuilder(
    column: $table.bodyRev,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get trashedAt => $composableBuilder(
    column: $table.trashedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get purged => $composableBuilder(
    column: $table.purged,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pending => $composableBuilder(
    column: $table.pending,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get edits => $composableBuilder(
    column: $table.edits,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NotesTableOrderingComposer
    extends Composer<_$NotesDatabase, $NotesTable> {
  $$NotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get done => $composableBuilder(
    column: $table.done,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rev => $composableBuilder(
    column: $table.rev,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bodyRev => $composableBuilder(
    column: $table.bodyRev,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get trashedAt => $composableBuilder(
    column: $table.trashedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get purged => $composableBuilder(
    column: $table.purged,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pending => $composableBuilder(
    column: $table.pending,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get edits => $composableBuilder(
    column: $table.edits,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NotesTableAnnotationComposer
    extends Composer<_$NotesDatabase, $NotesTable> {
  $$NotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<bool> get done =>
      $composableBuilder(column: $table.done, builder: (column) => column);

  GeneratedColumn<bool> get pinned =>
      $composableBuilder(column: $table.pinned, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get rev =>
      $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<int> get bodyRev =>
      $composableBuilder(column: $table.bodyRev, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get updatedBy =>
      $composableBuilder(column: $table.updatedBy, builder: (column) => column);

  GeneratedColumn<DateTime> get trashedAt =>
      $composableBuilder(column: $table.trashedAt, builder: (column) => column);

  GeneratedColumn<bool> get purged =>
      $composableBuilder(column: $table.purged, builder: (column) => column);

  GeneratedColumn<int> get pending =>
      $composableBuilder(column: $table.pending, builder: (column) => column);

  GeneratedColumn<int> get edits =>
      $composableBuilder(column: $table.edits, builder: (column) => column);
}

class $$NotesTableTableManager
    extends
        RootTableManager<
          _$NotesDatabase,
          $NotesTable,
          NoteRow,
          $$NotesTableFilterComposer,
          $$NotesTableOrderingComposer,
          $$NotesTableAnnotationComposer,
          $$NotesTableCreateCompanionBuilder,
          $$NotesTableUpdateCompanionBuilder,
          (NoteRow, BaseReferences<_$NotesDatabase, $NotesTable, NoteRow>),
          NoteRow,
          PrefetchHooks Function()
        > {
  $$NotesTableTableManager(_$NotesDatabase db, $NotesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> folderId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<bool> done = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int?> rev = const Value.absent(),
                Value<int?> bodyRev = const Value.absent(),
                Value<int?> seq = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> updatedBy = const Value.absent(),
                Value<DateTime?> trashedAt = const Value.absent(),
                Value<bool> purged = const Value.absent(),
                Value<int> pending = const Value.absent(),
                Value<int> edits = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotesCompanion(
                id: id,
                folderId: folderId,
                title: title,
                body: body,
                done: done,
                pinned: pinned,
                position: position,
                rev: rev,
                bodyRev: bodyRev,
                seq: seq,
                createdAt: createdAt,
                updatedAt: updatedAt,
                updatedBy: updatedBy,
                trashedAt: trashedAt,
                purged: purged,
                pending: pending,
                edits: edits,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String folderId,
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<bool> done = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int?> rev = const Value.absent(),
                Value<int?> bodyRev = const Value.absent(),
                Value<int?> seq = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<String> updatedBy = const Value.absent(),
                Value<DateTime?> trashedAt = const Value.absent(),
                Value<bool> purged = const Value.absent(),
                Value<int> pending = const Value.absent(),
                Value<int> edits = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotesCompanion.insert(
                id: id,
                folderId: folderId,
                title: title,
                body: body,
                done: done,
                pinned: pinned,
                position: position,
                rev: rev,
                bodyRev: bodyRev,
                seq: seq,
                createdAt: createdAt,
                updatedAt: updatedAt,
                updatedBy: updatedBy,
                trashedAt: trashedAt,
                purged: purged,
                pending: pending,
                edits: edits,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NotesTableProcessedTableManager =
    ProcessedTableManager<
      _$NotesDatabase,
      $NotesTable,
      NoteRow,
      $$NotesTableFilterComposer,
      $$NotesTableOrderingComposer,
      $$NotesTableAnnotationComposer,
      $$NotesTableCreateCompanionBuilder,
      $$NotesTableUpdateCompanionBuilder,
      (NoteRow, BaseReferences<_$NotesDatabase, $NotesTable, NoteRow>),
      NoteRow,
      PrefetchHooks Function()
    >;
typedef $$NotesMetaTableCreateCompanionBuilder =
    NotesMetaCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$NotesMetaTableUpdateCompanionBuilder =
    NotesMetaCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$NotesMetaTableFilterComposer
    extends Composer<_$NotesDatabase, $NotesMetaTable> {
  $$NotesMetaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NotesMetaTableOrderingComposer
    extends Composer<_$NotesDatabase, $NotesMetaTable> {
  $$NotesMetaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NotesMetaTableAnnotationComposer
    extends Composer<_$NotesDatabase, $NotesMetaTable> {
  $$NotesMetaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$NotesMetaTableTableManager
    extends
        RootTableManager<
          _$NotesDatabase,
          $NotesMetaTable,
          NotesMetaRow,
          $$NotesMetaTableFilterComposer,
          $$NotesMetaTableOrderingComposer,
          $$NotesMetaTableAnnotationComposer,
          $$NotesMetaTableCreateCompanionBuilder,
          $$NotesMetaTableUpdateCompanionBuilder,
          (
            NotesMetaRow,
            BaseReferences<_$NotesDatabase, $NotesMetaTable, NotesMetaRow>,
          ),
          NotesMetaRow,
          PrefetchHooks Function()
        > {
  $$NotesMetaTableTableManager(_$NotesDatabase db, $NotesMetaTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotesMetaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotesMetaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotesMetaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotesMetaCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => NotesMetaCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NotesMetaTableProcessedTableManager =
    ProcessedTableManager<
      _$NotesDatabase,
      $NotesMetaTable,
      NotesMetaRow,
      $$NotesMetaTableFilterComposer,
      $$NotesMetaTableOrderingComposer,
      $$NotesMetaTableAnnotationComposer,
      $$NotesMetaTableCreateCompanionBuilder,
      $$NotesMetaTableUpdateCompanionBuilder,
      (
        NotesMetaRow,
        BaseReferences<_$NotesDatabase, $NotesMetaTable, NotesMetaRow>,
      ),
      NotesMetaRow,
      PrefetchHooks Function()
    >;

class $NotesDatabaseManager {
  final _$NotesDatabase _db;
  $NotesDatabaseManager(this._db);
  $$NoteFoldersTableTableManager get noteFolders =>
      $$NoteFoldersTableTableManager(_db, _db.noteFolders);
  $$NotesTableTableManager get notes =>
      $$NotesTableTableManager(_db, _db.notes);
  $$NotesMetaTableTableManager get notesMeta =>
      $$NotesMetaTableTableManager(_db, _db.notesMeta);
}
