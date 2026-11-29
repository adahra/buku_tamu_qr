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
  IntColumn get scannedAt => integer()();
  IntColumn get createdAt => integer()();
}

@DriftDatabase(tables: [Guests])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          await m.deleteTable(guests.actualTableName);
          await m.createAll();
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