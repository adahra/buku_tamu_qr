// This is a basic Flutter widget test for the QR Guest Registration app.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:hadir/core/models/filter_params.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/main.dart';
import 'package:hadir/presentation/screens/home_screen.dart';
import 'package:hadir/presentation/widgets/guest_tile.dart';

void main() {
  initializeDateFormatting();

  testWidgets('Home screen builds without error', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const ProviderScope(child: MyApp()));

    // Verify that the app bar shows the title.
    expect(find.text('Registrasi Tamu'), findsOneWidget);
  });

  testWidgets('Sort sheet opens and selecting a field closes it', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    await tester.pump();

    await tester.tap(find.byTooltip('Urutkan'));
    await tester.pump();

    expect(find.text('Urutkan'), findsOneWidget);
    expect(find.text('Nama'), findsOneWidget);

    await tester.tap(find.text('Nama'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Urutkan'), findsNothing);
  });

  testWidgets('GuestTile selection mode shows checkbox and toggles', (
    WidgetTester tester,
  ) async {
    final guest = GuestModel(
      id: 1,
      qrPayload: '{}',
      nama: 'A',
      instansi: 'PT A',
      noMeja: '1',
      kehadiran: true,
      scannedAt: DateTime.now(),
      createdAt: DateTime.now(),
    );
    var onTapCallCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GuestTile(
            guest: guest,
            selected: false,
            selectionMode: true,
            onTap: () => onTapCallCount++,
          ),
        ),
      ),
    );

    expect(find.byType(Checkbox), findsOneWidget);
    await tester.tap(find.byType(Checkbox));
    expect(onTapCallCount, 1);
  });

  testWidgets('load-more keeps scroll position and shows bottom spinner', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => db.close());
    final repo = GuestRepository(db);
    for (var i = 0; i < 25; i++) {
      await repo.upsertFromQr(QrPayload(id: 'G$i', nama: 'Guest $i'));
    }

    final loadMoreCompleter = Completer<List<GuestModel>>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          guestRepositoryProvider.overrideWithValue(repo),
          filteredGuestListProvider.overrideWith((ref, params) async {
            if ((params.limit ?? 0) > 20) {
              return loadMoreCompleter.future;
            }
            return repo.getFiltered(params);
          }),
          filteredGuestCountProvider.overrideWith(
            (ref, params) => repo.countFiltered(params),
          ),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(GridView), findsOneWidget);
    expect(find.byType(GuestTile), findsWidgets);

    ScrollPosition pos() =>
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(pos().pixels, 0);

    // Scroll ke bawah sampai memicu load-more.
    await tester.drag(find.byType(GridView), const Offset(0, -4000));
    await tester.pump();
    await tester.pump();

    final scrolledOffset = pos().pixels;
    expect(scrolledOffset, greaterThan(0));

    // Grid TETAP ter-mount (tidak diganti full-screen spinner) dan footer
    // loading indicator tampil di bawah selama data berikutnya dimuat.
    expect(find.byType(GridView), findsOneWidget);
    expect(find.byType(GuestTile), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    // Selesaikan load-more dengan data 25 total.
    loadMoreCompleter.complete(
      await repo.getFiltered(const FilterParams(limit: 40, offset: 0)),
    );
    await tester.pumpAndSettle();

    // Posisi scroll TIDAK kembali ke atas dan footer spinner hilang.
    expect(pos().pixels, greaterThan(0));
    expect(find.byType(GridView), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
