import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import 'dart:io';

part 'app_database.g.dart';

class Guests extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get qrPayload => text().unique()();
  TextColumn get nama => text()();
  TextColumn get instansi => text().nullable()();
  TextColumn get noMeja => text().nullable()();
  BoolColumn get kehadiran => boolean().nullable()();
  IntColumn get scannedAt => integer()();
  IntColumn get createdAt => integer()();
  TextColumn get customFields => text().withDefault(const Constant('{}'))();
  TextColumn get idUnik => text().nullable()();
  IntColumn get checkinAt => integer().nullable()();
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [Guests, AppSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from == 1 && to >= 2) {
        await m.addColumn(guests, guests.customFields);
      }
      if (from <= 2 && to >= 3) {
        await m.addColumn(guests, guests.kehadiran);
      }
      if (from <= 3 && to >= 4) {
        await m.createAll();
      }
      if (from <= 4 && to >= 5) {
        await m.addColumn(guests, guests.idUnik);
      }
      if (from <= 5 && to >= 6) {
        await m.addColumn(guests, guests.checkinAt);
      }
    },
  );

  static QueryExecutor _openConnection() {
    return LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'guests.db'));
      return NativeDatabase.createInBackground(file);
    });
  }
}
