// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $GuestsTable extends Guests with TableInfo<$GuestsTable, Guest> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GuestsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _qrPayloadMeta = const VerificationMeta(
    'qrPayload',
  );
  @override
  late final GeneratedColumn<String> qrPayload = GeneratedColumn<String>(
    'qr_payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _namaMeta = const VerificationMeta('nama');
  @override
  late final GeneratedColumn<String> nama = GeneratedColumn<String>(
    'nama',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _instansiMeta = const VerificationMeta(
    'instansi',
  );
  @override
  late final GeneratedColumn<String> instansi = GeneratedColumn<String>(
    'instansi',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noMejaMeta = const VerificationMeta('noMeja');
  @override
  late final GeneratedColumn<String> noMeja = GeneratedColumn<String>(
    'no_meja',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scannedAtMeta = const VerificationMeta(
    'scannedAt',
  );
  @override
  late final GeneratedColumn<int> scannedAt = GeneratedColumn<int>(
    'scanned_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    qrPayload,
    nama,
    instansi,
    noMeja,
    scannedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'guests';
  @override
  VerificationContext validateIntegrity(
    Insertable<Guest> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('qr_payload')) {
      context.handle(
        _qrPayloadMeta,
        qrPayload.isAcceptableOrUnknown(data['qr_payload']!, _qrPayloadMeta),
      );
    } else if (isInserting) {
      context.missing(_qrPayloadMeta);
    }
    if (data.containsKey('nama')) {
      context.handle(
        _namaMeta,
        nama.isAcceptableOrUnknown(data['nama']!, _namaMeta),
      );
    } else if (isInserting) {
      context.missing(_namaMeta);
    }
    if (data.containsKey('instansi')) {
      context.handle(
        _instansiMeta,
        instansi.isAcceptableOrUnknown(data['instansi']!, _instansiMeta),
      );
    }
    if (data.containsKey('no_meja')) {
      context.handle(
        _noMejaMeta,
        noMeja.isAcceptableOrUnknown(data['no_meja']!, _noMejaMeta),
      );
    }
    if (data.containsKey('scanned_at')) {
      context.handle(
        _scannedAtMeta,
        scannedAt.isAcceptableOrUnknown(data['scanned_at']!, _scannedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_scannedAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Guest map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Guest(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      qrPayload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}qr_payload'],
      )!,
      nama: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nama'],
      )!,
      instansi: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}instansi'],
      ),
      noMeja: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}no_meja'],
      ),
      scannedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scanned_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $GuestsTable createAlias(String alias) {
    return $GuestsTable(attachedDatabase, alias);
  }
}

class Guest extends DataClass implements Insertable<Guest> {
  final int id;
  final String qrPayload;
  final String nama;
  final String? instansi;
  final String? noMeja;
  final int scannedAt;
  final int createdAt;
  const Guest({
    required this.id,
    required this.qrPayload,
    required this.nama,
    this.instansi,
    this.noMeja,
    required this.scannedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['qr_payload'] = Variable<String>(qrPayload);
    map['nama'] = Variable<String>(nama);
    if (!nullToAbsent || instansi != null) {
      map['instansi'] = Variable<String>(instansi);
    }
    if (!nullToAbsent || noMeja != null) {
      map['no_meja'] = Variable<String>(noMeja);
    }
    map['scanned_at'] = Variable<int>(scannedAt);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  GuestsCompanion toCompanion(bool nullToAbsent) {
    return GuestsCompanion(
      id: Value(id),
      qrPayload: Value(qrPayload),
      nama: Value(nama),
      instansi: instansi == null && nullToAbsent
          ? const Value.absent()
          : Value(instansi),
      noMeja: noMeja == null && nullToAbsent
          ? const Value.absent()
          : Value(noMeja),
      scannedAt: Value(scannedAt),
      createdAt: Value(createdAt),
    );
  }

  factory Guest.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Guest(
      id: serializer.fromJson<int>(json['id']),
      qrPayload: serializer.fromJson<String>(json['qrPayload']),
      nama: serializer.fromJson<String>(json['nama']),
      instansi: serializer.fromJson<String?>(json['instansi']),
      noMeja: serializer.fromJson<String?>(json['noMeja']),
      scannedAt: serializer.fromJson<int>(json['scannedAt']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'qrPayload': serializer.toJson<String>(qrPayload),
      'nama': serializer.toJson<String>(nama),
      'instansi': serializer.toJson<String?>(instansi),
      'noMeja': serializer.toJson<String?>(noMeja),
      'scannedAt': serializer.toJson<int>(scannedAt),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  Guest copyWith({
    int? id,
    String? qrPayload,
    String? nama,
    Value<String?> instansi = const Value.absent(),
    Value<String?> noMeja = const Value.absent(),
    int? scannedAt,
    int? createdAt,
  }) => Guest(
    id: id ?? this.id,
    qrPayload: qrPayload ?? this.qrPayload,
    nama: nama ?? this.nama,
    instansi: instansi.present ? instansi.value : this.instansi,
    noMeja: noMeja.present ? noMeja.value : this.noMeja,
    scannedAt: scannedAt ?? this.scannedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  Guest copyWithCompanion(GuestsCompanion data) {
    return Guest(
      id: data.id.present ? data.id.value : this.id,
      qrPayload: data.qrPayload.present ? data.qrPayload.value : this.qrPayload,
      nama: data.nama.present ? data.nama.value : this.nama,
      instansi: data.instansi.present ? data.instansi.value : this.instansi,
      noMeja: data.noMeja.present ? data.noMeja.value : this.noMeja,
      scannedAt: data.scannedAt.present ? data.scannedAt.value : this.scannedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Guest(')
          ..write('id: $id, ')
          ..write('qrPayload: $qrPayload, ')
          ..write('nama: $nama, ')
          ..write('instansi: $instansi, ')
          ..write('noMeja: $noMeja, ')
          ..write('scannedAt: $scannedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, qrPayload, nama, instansi, noMeja, scannedAt, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Guest &&
          other.id == this.id &&
          other.qrPayload == this.qrPayload &&
          other.nama == this.nama &&
          other.instansi == this.instansi &&
          other.noMeja == this.noMeja &&
          other.scannedAt == this.scannedAt &&
          other.createdAt == this.createdAt);
}

class GuestsCompanion extends UpdateCompanion<Guest> {
  final Value<int> id;
  final Value<String> qrPayload;
  final Value<String> nama;
  final Value<String?> instansi;
  final Value<String?> noMeja;
  final Value<int> scannedAt;
  final Value<int> createdAt;
  const GuestsCompanion({
    this.id = const Value.absent(),
    this.qrPayload = const Value.absent(),
    this.nama = const Value.absent(),
    this.instansi = const Value.absent(),
    this.noMeja = const Value.absent(),
    this.scannedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  GuestsCompanion.insert({
    this.id = const Value.absent(),
    required String qrPayload,
    required String nama,
    this.instansi = const Value.absent(),
    this.noMeja = const Value.absent(),
    required int scannedAt,
    required int createdAt,
  }) : qrPayload = Value(qrPayload),
       nama = Value(nama),
       scannedAt = Value(scannedAt),
       createdAt = Value(createdAt);
  static Insertable<Guest> custom({
    Expression<int>? id,
    Expression<String>? qrPayload,
    Expression<String>? nama,
    Expression<String>? instansi,
    Expression<String>? noMeja,
    Expression<int>? scannedAt,
    Expression<int>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (qrPayload != null) 'qr_payload': qrPayload,
      if (nama != null) 'nama': nama,
      if (instansi != null) 'instansi': instansi,
      if (noMeja != null) 'no_meja': noMeja,
      if (scannedAt != null) 'scanned_at': scannedAt,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  GuestsCompanion copyWith({
    Value<int>? id,
    Value<String>? qrPayload,
    Value<String>? nama,
    Value<String?>? instansi,
    Value<String?>? noMeja,
    Value<int>? scannedAt,
    Value<int>? createdAt,
  }) {
    return GuestsCompanion(
      id: id ?? this.id,
      qrPayload: qrPayload ?? this.qrPayload,
      nama: nama ?? this.nama,
      instansi: instansi ?? this.instansi,
      noMeja: noMeja ?? this.noMeja,
      scannedAt: scannedAt ?? this.scannedAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (qrPayload.present) {
      map['qr_payload'] = Variable<String>(qrPayload.value);
    }
    if (nama.present) {
      map['nama'] = Variable<String>(nama.value);
    }
    if (instansi.present) {
      map['instansi'] = Variable<String>(instansi.value);
    }
    if (noMeja.present) {
      map['no_meja'] = Variable<String>(noMeja.value);
    }
    if (scannedAt.present) {
      map['scanned_at'] = Variable<int>(scannedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GuestsCompanion(')
          ..write('id: $id, ')
          ..write('qrPayload: $qrPayload, ')
          ..write('nama: $nama, ')
          ..write('instansi: $instansi, ')
          ..write('noMeja: $noMeja, ')
          ..write('scannedAt: $scannedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $GuestsTable guests = $GuestsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [guests];
}

typedef $$GuestsTableCreateCompanionBuilder =
    GuestsCompanion Function({
      Value<int> id,
      required String qrPayload,
      required String nama,
      Value<String?> instansi,
      Value<String?> noMeja,
      required int scannedAt,
      required int createdAt,
    });
typedef $$GuestsTableUpdateCompanionBuilder =
    GuestsCompanion Function({
      Value<int> id,
      Value<String> qrPayload,
      Value<String> nama,
      Value<String?> instansi,
      Value<String?> noMeja,
      Value<int> scannedAt,
      Value<int> createdAt,
    });

class $$GuestsTableFilterComposer
    extends Composer<_$AppDatabase, $GuestsTable> {
  $$GuestsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get qrPayload => $composableBuilder(
    column: $table.qrPayload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get instansi => $composableBuilder(
    column: $table.instansi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noMeja => $composableBuilder(
    column: $table.noMeja,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scannedAt => $composableBuilder(
    column: $table.scannedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$GuestsTableOrderingComposer
    extends Composer<_$AppDatabase, $GuestsTable> {
  $$GuestsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get qrPayload => $composableBuilder(
    column: $table.qrPayload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get instansi => $composableBuilder(
    column: $table.instansi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noMeja => $composableBuilder(
    column: $table.noMeja,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scannedAt => $composableBuilder(
    column: $table.scannedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$GuestsTableAnnotationComposer
    extends Composer<_$AppDatabase, $GuestsTable> {
  $$GuestsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get qrPayload =>
      $composableBuilder(column: $table.qrPayload, builder: (column) => column);

  GeneratedColumn<String> get nama =>
      $composableBuilder(column: $table.nama, builder: (column) => column);

  GeneratedColumn<String> get instansi =>
      $composableBuilder(column: $table.instansi, builder: (column) => column);

  GeneratedColumn<String> get noMeja =>
      $composableBuilder(column: $table.noMeja, builder: (column) => column);

  GeneratedColumn<int> get scannedAt =>
      $composableBuilder(column: $table.scannedAt, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$GuestsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $GuestsTable,
          Guest,
          $$GuestsTableFilterComposer,
          $$GuestsTableOrderingComposer,
          $$GuestsTableAnnotationComposer,
          $$GuestsTableCreateCompanionBuilder,
          $$GuestsTableUpdateCompanionBuilder,
          (Guest, BaseReferences<_$AppDatabase, $GuestsTable, Guest>),
          Guest,
          PrefetchHooks Function()
        > {
  $$GuestsTableTableManager(_$AppDatabase db, $GuestsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GuestsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GuestsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GuestsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> qrPayload = const Value.absent(),
                Value<String> nama = const Value.absent(),
                Value<String?> instansi = const Value.absent(),
                Value<String?> noMeja = const Value.absent(),
                Value<int> scannedAt = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
              }) => GuestsCompanion(
                id: id,
                qrPayload: qrPayload,
                nama: nama,
                instansi: instansi,
                noMeja: noMeja,
                scannedAt: scannedAt,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String qrPayload,
                required String nama,
                Value<String?> instansi = const Value.absent(),
                Value<String?> noMeja = const Value.absent(),
                required int scannedAt,
                required int createdAt,
              }) => GuestsCompanion.insert(
                id: id,
                qrPayload: qrPayload,
                nama: nama,
                instansi: instansi,
                noMeja: noMeja,
                scannedAt: scannedAt,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$GuestsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $GuestsTable,
      Guest,
      $$GuestsTableFilterComposer,
      $$GuestsTableOrderingComposer,
      $$GuestsTableAnnotationComposer,
      $$GuestsTableCreateCompanionBuilder,
      $$GuestsTableUpdateCompanionBuilder,
      (Guest, BaseReferences<_$AppDatabase, $GuestsTable, Guest>),
      Guest,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$GuestsTableTableManager get guests =>
      $$GuestsTableTableManager(_db, _db.guests);
}
