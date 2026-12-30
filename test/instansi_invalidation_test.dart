import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:hadir/core/providers.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/qr_payload.dart';

class _WatchSheet extends ConsumerWidget {
  const _WatchSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guests = ref.watch(instansiGuestsProvider('PT ABC'));
    final hadir =
        guests.asData?.value.where((g) => g.kehadiran == true).length ?? -1;
    return Scaffold(
      body: Column(
        children: [
          Text('hadir:$hadir'),
          ElevatedButton(
            onPressed: () => ref.invalidateGuestLists(),
            child: const Text('refresh'),
          ),
        ],
      ),
    );
  }
}

void main() {
  testWidgets('invalidateGuestLists menyegarkan instansiGuestsProvider', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => db.close());
    final repo = GuestRepository(db);
    await repo.upsertFromQr(
      QrPayload(
        id: 'I1',
        idUnik: 'U1',
        nama: 'Zara',
        instansi: 'PT ABC',
        kehadiran: false,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          guestRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: _WatchSheet()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('hadir:0'), findsOneWidget);

    await repo.checkInByPayload(
      QrPayload(id: 'I1', idUnik: 'U1', nama: 'Zara', instansi: 'PT ABC'),
    );

    await tester.tap(find.text('refresh'));
    await tester.pumpAndSettle();

    expect(find.text('hadir:1'), findsOneWidget);
  });
}
