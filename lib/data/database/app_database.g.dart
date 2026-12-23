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
  static const VerificationMeta _kehadiranMeta = const VerificationMeta(
    'kehadiran',
  );
  @override
  late final GeneratedColumn<bool> kehadiran = GeneratedColumn<bool>(
    'kehadiran',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("kehadiran" IN (0, 1))',
    ),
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
  static const VerificationMeta _customFieldsMeta = const VerificationMeta(
    'customFields',
  );
  @override
  late final GeneratedColumn<String> customFields = GeneratedColumn<String>(
    'custom_fields',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _idUnikMeta = const VerificationMeta('idUnik');
  @override
  late final GeneratedColumn<String> idUnik = GeneratedColumn<String>(
    'id_unik',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _checkinAtMeta = const VerificationMeta(
    'checkinAt',
  );
  @override
  late final GeneratedColumn<int> checkinAt = GeneratedColumn<int>(
    'checkin_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    qrPayload,
    nama,
    instansi,
    noMeja,
    kehadiran,
    scannedAt,
    createdAt,
    customFields,
    idUnik,
    checkinAt,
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
    if (data.containsKey('kehadiran')) {
      context.handle(
        _kehadiranMeta,
        kehadiran.isAcceptableOrUnknown(data['kehadiran']!, _kehadiranMeta),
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
    if (data.containsKey('custom_fields')) {
      context.handle(
        _customFieldsMeta,
        customFields.isAcceptableOrUnknown(
          data['custom_fields']!,
          _customFieldsMeta,
        ),
      );
    }
    if (data.containsKey('id_unik')) {
      context.handle(
        _idUnikMeta,
        idUnik.isAcceptableOrUnknown(data['id_unik']!, _idUnikMeta),
      );
    }
    if (data.containsKey('checkin_at')) {
      context.handle(
        _checkinAtMeta,
        checkinAt.isAcceptableOrUnknown(data['checkin_at']!, _checkinAtMeta),
      );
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
      kehadiran: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}kehadiran'],
      ),
      scannedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scanned_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      customFields: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_fields'],
      )!,
      idUnik: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id_unik'],
      ),
      checkinAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}checkin_at'],
      ),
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
  final bool? kehadiran;
  final int scannedAt;
  final int createdAt;
  final String customFields;
  final String? idUnik;
  final int? checkinAt;
  const Guest({
    required this.id,
    required this.qrPayload,
    required this.nama,
    this.instansi,
    this.noMeja,
    this.kehadiran,
    required this.scannedAt,
    required this.createdAt,
    required this.customFields,
    this.idUnik,
    this.checkinAt,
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
    if (!nullToAbsent || kehadiran != null) {
      map['kehadiran'] = Variable<bool>(kehadiran);
    }
    map['scanned_at'] = Variable<int>(scannedAt);
    map['created_at'] = Variable<int>(createdAt);
    map['custom_fields'] = Variable<String>(customFields);
    if (!nullToAbsent || idUnik != null) {
      map['id_unik'] = Variable<String>(idUnik);
    }
    if (!nullToAbsent || checkinAt != null) {
      map['checkin_at'] = Variable<int>(checkinAt);
    }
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
      kehadiran: kehadiran == null && nullToAbsent
          ? const Value.absent()
          : Value(kehadiran),
      scannedAt: Value(scannedAt),
      createdAt: Value(createdAt),
      customFields: Value(customFields),
      idUnik: idUnik == null && nullToAbsent
          ? const Value.absent()
          : Value(idUnik),
      checkinAt: checkinAt == null && nullToAbsent
          ? const Value.absent()
          : Value(checkinAt),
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
      kehadiran: serializer.fromJson<bool?>(json['kehadiran']),
      scannedAt: serializer.fromJson<int>(json['scannedAt']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      customFields: serializer.fromJson<String>(json['customFields']),
      idUnik: serializer.fromJson<String?>(json['idUnik']),
      checkinAt: serializer.fromJson<int?>(json['checkinAt']),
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
      'kehadiran': serializer.toJson<bool?>(kehadiran),
      'scannedAt': serializer.toJson<int>(scannedAt),
      'createdAt': serializer.toJson<int>(createdAt),
      'customFields': serializer.toJson<String>(customFields),
      'idUnik': serializer.toJson<String?>(idUnik),
      'checkinAt': serializer.toJson<int?>(checkinAt),
    };
  }

  Guest copyWith({
    int? id,
    String? qrPayload,
    String? nama,
    Value<String?> instansi = const Value.absent(),
    Value<String?> noMeja = const Value.absent(),
    Value<bool?> kehadiran = const Value.absent(),
    int? scannedAt,
    int? createdAt,
    String? customFields,
    Value<String?> idUnik = const Value.absent(),
    Value<int?> checkinAt = const Value.absent(),
  }) => Guest(
    id: id ?? this.id,
    qrPayload: qrPayload ?? this.qrPayload,
    nama: nama ?? this.nama,
    instansi: instansi.present ? instansi.value : this.instansi,
    noMeja: noMeja.present ? noMeja.value : this.noMeja,
    kehadiran: kehadiran.present ? kehadiran.value : this.kehadiran,
    scannedAt: scannedAt ?? this.scannedAt,
    createdAt: createdAt ?? this.createdAt,
    customFields: customFields ?? this.customFields,
    idUnik: idUnik.present ? idUnik.value : this.idUnik,
    checkinAt: checkinAt.present ? checkinAt.value : this.checkinAt,
  );
  Guest copyWithCompanion(GuestsCompanion data) {
    return Guest(
      id: data.id.present ? data.id.value : this.id,
      qrPayload: data.qrPayload.present ? data.qrPayload.value : this.qrPayload,
      nama: data.nama.present ? data.nama.value : this.nama,
      instansi: data.instansi.present ? data.instansi.value : this.instansi,
      noMeja: data.noMeja.present ? data.noMeja.value : this.noMeja,
      kehadiran: data.kehadiran.present ? data.kehadiran.value : this.kehadiran,
      scannedAt: data.scannedAt.present ? data.scannedAt.value : this.scannedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      customFields: data.customFields.present
          ? data.customFields.value
          : this.customFields,
      idUnik: data.idUnik.present ? data.idUnik.value : this.idUnik,
      checkinAt: data.checkinAt.present ? data.checkinAt.value : this.checkinAt,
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
          ..write('kehadiran: $kehadiran, ')
          ..write('scannedAt: $scannedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('customFields: $customFields, ')
          ..write('idUnik: $idUnik, ')
          ..write('checkinAt: $checkinAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    qrPayload,
    nama,
    instansi,
    noMeja,
    kehadiran,
    scannedAt,
    createdAt,
    customFields,
    idUnik,
    checkinAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Guest &&
          other.id == this.id &&
          other.qrPayload == this.qrPayload &&
          other.nama == this.nama &&
          other.instansi == this.instansi &&
          other.noMeja == this.noMeja &&
          other.kehadiran == this.kehadiran &&
          other.scannedAt == this.scannedAt &&
          other.createdAt == this.createdAt &&
          other.customFields == this.customFields &&
          other.idUnik == this.idUnik &&
          other.checkinAt == this.checkinAt);
}

class GuestsCompanion extends UpdateCompanion<Guest> {
  final Value<int> id;
  final Value<String> qrPayload;
  final Value<String> nama;
  final Value<String?> instansi;
  final Value<String?> noMeja;
  final Value<bool?> kehadiran;
  final Value<int> scannedAt;
  final Value<int> createdAt;
  final Value<String> customFields;
  final Value<String?> idUnik;
  final Value<int?> checkinAt;
  const GuestsCompanion({
    this.id = const Value.absent(),
    this.qrPayload = const Value.absent(),
    this.nama = const Value.absent(),
    this.instansi = const Value.absent(),
    this.noMeja = const Value.absent(),
    this.kehadiran = const Value.absent(),
    this.scannedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.customFields = const Value.absent(),
    this.idUnik = const Value.absent(),
    this.checkinAt = const Value.absent(),
  });
  GuestsCompanion.insert({
    this.id = const Value.absent(),
    required String qrPayload,
    required String nama,
    this.instansi = const Value.absent(),
    this.noMeja = const Value.absent(),
    this.kehadiran = const Value.absent(),
    required int scannedAt,
    required int createdAt,
    this.customFields = const Value.absent(),
    this.idUnik = const Value.absent(),
    this.checkinAt = const Value.absent(),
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
    Expression<bool>? kehadiran,
    Expression<int>? scannedAt,
    Expression<int>? createdAt,
    Expression<String>? customFields,
    Expression<String>? idUnik,
    Expression<int>? checkinAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (qrPayload != null) 'qr_payload': qrPayload,
      if (nama != null) 'nama': nama,
      if (instansi != null) 'instansi': instansi,
      if (noMeja != null) 'no_meja': noMeja,
      if (kehadiran != null) 'kehadiran': kehadiran,
      if (scannedAt != null) 'scanned_at': scannedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (customFields != null) 'custom_fields': customFields,
      if (idUnik != null) 'id_unik': idUnik,
      if (checkinAt != null) 'checkin_at': checkinAt,
    });
  }

  GuestsCompanion copyWith({
    Value<int>? id,
    Value<String>? qrPayload,
    Value<String>? nama,
    Value<String?>? instansi,
    Value<String?>? noMeja,
    Value<bool?>? kehadiran,
    Value<int>? scannedAt,
    Value<int>? createdAt,
    Value<String>? customFields,
    Value<String?>? idUnik,
    Value<int?>? checkinAt,
  }) {
    return GuestsCompanion(
      id: id ?? this.id,
      qrPayload: qrPayload ?? this.qrPayload,
      nama: nama ?? this.nama,
      instansi: instansi ?? this.instansi,
      noMeja: noMeja ?? this.noMeja,
      kehadiran: kehadiran ?? this.kehadiran,
      scannedAt: scannedAt ?? this.scannedAt,
      createdAt: createdAt ?? this.createdAt,
      customFields: customFields ?? this.customFields,
      idUnik: idUnik ?? this.idUnik,
      checkinAt: checkinAt ?? this.checkinAt,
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
    if (kehadiran.present) {
      map['kehadiran'] = Variable<bool>(kehadiran.value);
    }
    if (scannedAt.present) {
      map['scanned_at'] = Variable<int>(scannedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (customFields.present) {
      map['custom_fields'] = Variable<String>(customFields.value);
    }
    if (idUnik.present) {
      map['id_unik'] = Variable<String>(idUnik.value);
    }
    if (checkinAt.present) {
      map['checkin_at'] = Variable<int>(checkinAt.value);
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
          ..write('kehadiran: $kehadiran, ')
          ..write('scannedAt: $scannedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('customFields: $customFields, ')
          ..write('idUnik: $idUnik, ')
          ..write('checkinAt: $checkinAt')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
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
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSetting> instance, {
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
  AppSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSetting(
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
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSetting extends DataClass implements Insertable<AppSetting> {
  final String key;
  final String value;
  const AppSetting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory AppSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSetting(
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

  AppSetting copyWith({String? key, String? value}) =>
      AppSetting(key: key ?? this.key, value: value ?? this.value);
  AppSetting copyWithCompanion(AppSettingsCompanion data) {
    return AppSetting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSetting(')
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
      (other is AppSetting &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<AppSetting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppSetting> custom({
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

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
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
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $GuestsTable guests = $GuestsTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [guests, appSettings];
}

typedef $$GuestsTableCreateCompanionBuilder = GuestsCompanion Function({
  Value<int> id,
  required String qrPayload,
  required String nama,
  Value<String?> instansi,
  Value<String?> noMeja,
  Value<bool?> kehadiran,
  required int scannedAt,
  required int createdAt,
  Value<String> customFields,
  Value<String?> idUnik,
  Value<int?> checkinAt,
});
typedef $$GuestsTableUpdateCompanionBuilder = GuestsCompanion Function({
  Value<int> id,
  Value<String> qrPayload,
  Value<String> nama,
  Value<String?> instansi,
  Value<String?> noMeja,
  Value<bool?> kehadiran,
  Value<int> scannedAt,
  Value<int> createdAt,
  Value<String> customFields,
  Value<String?> idUnik,
  Value<int?> checkinAt,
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

  ColumnFilters<bool> get kehadiran => $composableBuilder(
    column: $table.kehadiran,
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

  ColumnFilters<String> get customFields => $composableBuilder(
    column: $table.customFields,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get idUnik => $composableBuilder(
    column: $table.idUnik,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get checkinAt => $composableBuilder(
    column: $table.checkinAt,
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

  ColumnOrderings<bool> get kehadiran => $composableBuilder(
    column: $table.kehadiran,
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

  ColumnOrderings<String> get customFields => $composableBuilder(
    column: $table.customFields,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get idUnik => $composableBuilder(
    column: $table.idUnik,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get checkinAt => $composableBuilder(
    column: $table.checkinAt,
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

  GeneratedColumn<bool> get kehadiran =>
      $composableBuilder(column: $table.kehadiran, builder: (column) => column);

  GeneratedColumn<int> get scannedAt =>
      $composableBuilder(column: $table.scannedAt, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get customFields => $composableBuilder(
    column: $table.customFields,
    builder: (column) => column,
  );

  GeneratedColumn<String> get idUnik =>
      $composableBuilder(column: $table.idUnik, builder: (column) => column);

  GeneratedColumn<int> get checkinAt =>
      $composableBuilder(column: $table.checkinAt, builder: (column) => column);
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
                Value<bool?> kehadiran = const Value.absent(),
                Value<int> scannedAt = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<String> customFields = const Value.absent(),
                Value<String?> idUnik = const Value.absent(),
                Value<int?> checkinAt = const Value.absent(),
              }) => GuestsCompanion(
                id: id,
                qrPayload: qrPayload,
                nama: nama,
                instansi: instansi,
                noMeja: noMeja,
                kehadiran: kehadiran,
                scannedAt: scannedAt,
                createdAt: createdAt,
                customFields: customFields,
                idUnik: idUnik,
                checkinAt: checkinAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String qrPayload,
                required String nama,
                Value<String?> instansi = const Value.absent(),
                Value<String?> noMeja = const Value.absent(),
                Value<bool?> kehadiran = const Value.absent(),
                required int scannedAt,
                required int createdAt,
                Value<String> customFields = const Value.absent(),
                Value<String?> idUnik = const Value.absent(),
                Value<int?> checkinAt = const Value.absent(),
              }) => GuestsCompanion.insert(
                id: id,
                qrPayload: qrPayload,
                nama: nama,
                instansi: instansi,
                noMeja: noMeja,
                kehadiran: kehadiran,
                scannedAt: scannedAt,
                createdAt: createdAt,
                customFields: customFields,
                idUnik: idUnik,
                checkinAt: checkinAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GuestsTable, Guest>(table),
                  BaseReferences<_$AppDatabase, $GuestsTable, Guest>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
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
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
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

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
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

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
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

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSetting,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSetting,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
          ),
          AppSetting,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, AppSetting>(table),
                  BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSetting,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSetting,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
      ),
      AppSetting,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$GuestsTableTableManager get guests =>
      $$GuestsTableTableManager(_db, _db.guests);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
}
