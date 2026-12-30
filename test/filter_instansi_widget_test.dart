import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:hadir/core/providers.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/presentation/screens/home_screen.dart';

void main() {
  initializeDateFormatting();

  Future<void> pumpHome(WidgetTester tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => db.close());
    final repo = GuestRepository(db);

    await repo.upsertFromQr(
      QrPayload(
        id: 'A1',
        nama: 'Ani',
        instansi: 'PT ABC',
        noMeja: '1',
        kehadiran: true,
      ),
    );
    await repo.upsertFromQr(
      QrPayload(
        id: 'A2',
        nama: 'Budi',
        instansi: 'PT ABC',
        noMeja: '2',
        kehadiran: false,
      ),
    );
    await repo.upsertFromQr(
      QrPayload(
        id: 'B1',
        nama: 'Citra',
        instansi: 'CV XYZ',
        noMeja: null,
        kehadiran: true,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          guestRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> selectInstansiFilter(WidgetTester tester, String instansi) async {
    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<String?>));
    await tester.pumpAndSettle();

    await tester.tap(find.text(instansi).last);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Terapkan'));
    await tester.pumpAndSettle();
  }

  testWidgets('Filter instansi menyaring daftar dan menampilkan total tamu', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester);

    // Sebelum filter, tidak ada teks total.
    expect(find.textContaining('Total:'), findsNothing);

    await selectInstansiFilter(tester, 'PT ABC');

    // Chip filter instansi tampil.
    expect(find.text('Instansi: PT ABC'), findsOneWidget);
    // Total hasil filter (2 dari 3 tamu).
    expect(find.text('Total: 2 tamu'), findsOneWidget);
  });

  testWidgets('Menghapus chip instansi mengembalikan total semua tamu', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester);
    await selectInstansiFilter(tester, 'PT ABC');

    expect(find.text('Total: 2 tamu'), findsOneWidget);

    // Hapus chip dengan tombol delete (Ikon close) milik chip tersebut.
    final chip = find.ancestor(
      of: find.text('Instansi: PT ABC'),
      matching: find.byType(InputChip),
    );
    await tester.tap(
      find.descendant(of: chip, matching: find.byIcon(Icons.close)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Instansi: PT ABC'), findsNothing);
    expect(find.textContaining('Total:'), findsNothing);
  });
}
