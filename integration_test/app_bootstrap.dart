import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:hadir/core/providers.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/main.dart';

/// Bootstraps app on a real device/emulator with an isolated in-memory DB.
/// Never touches on-device guest data.
Future<AppDatabase> pumpTestApp(
  WidgetTester tester, {
  List overrides = const [],
}) async {
  await initializeDateFormatting('id_ID');
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        ...overrides,
      ],
      child: const MyApp(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}
