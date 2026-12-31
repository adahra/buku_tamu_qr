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
  // Riverpod 3 tidak mengekspor tipe `Override` publik, jadi daftar
  // override sengaja bertipe `List` dinamis.
  List overrides = const [],
}) async {
  await initializeDateFormatting('id_ID');
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), ...overrides],
      child: const MyApp(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

/// Mirror dari extension `ref.invalidateGuestLists()` (WidgetRef) untuk tes
/// on-device yang mutasi repo langsung via ProviderContainer. Wajib dipanggil
/// setelah upsert/delete/restore agar list, count, dan statistik ter-refresh.
void refreshGuestData(ProviderContainer container) {
  final params = container.read(filterParamsProvider);
  container
    ..invalidate(
      filteredGuestListProvider(params.copyWith(limit: 20, offset: 0)),
    )
    ..invalidate(filteredGuestCountProvider(params))
    ..invalidate(guestListProvider)
    ..invalidate(statsProvider)
    ..invalidate(statsByInstansiProvider)
    ..invalidate(instansiGuestsProvider);
}
