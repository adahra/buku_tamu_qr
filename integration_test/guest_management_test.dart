import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/domain/models/qr_payload.dart';

import 'app_bootstrap.dart';

Future<void> _saveGuest(
  WidgetTester tester,
  GoRouter router, {
  required String id,
  required String nama,
  String? instansi,
  String? meja,
  bool? hadir,
}) async {
  router.push(
    '/form',
    extra: {
      'qrPayload': QrPayload(
        id: id,
        nama: nama,
        instansi: instansi,
        noMeja: meja,
        kehadiran: hadir,
      ),
      'kioskMode': false,
    },
  );
  await tester.pumpAndSettle();
  // Select kehadiran (required field)
  await tester.tap(find.byType(DropdownButtonFormField<bool>).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ya').first);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, AppStrings.save));
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('On-device: kelola tamu', () {
    testWidgets('tap tamu → detail tampil → back', (tester) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());
      final router = GoRouter.of(tester.element(find.byType(Navigator).first));

      await _saveGuest(
        tester,
        router,
        id: 'd1',
        nama: 'Dewi',
        instansi: 'Inst A',
        meja: '5',
      );

      // Tap the text "Dewi" in the guest list (GuestTile title)
      await tester.tap(find.text('Dewi').first);
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.detailTitle), findsOneWidget);
      expect(find.text('Dewi'), findsWidgets);
      expect(find.text('Inst A'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.detailTitle), findsNothing);
    });

    testWidgets('hapus via swipe → tamu hilang', (tester) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());
      final router = GoRouter.of(tester.element(find.byType(Navigator).first));

      await _saveGuest(tester, router, id: 'del1', nama: 'HapusSaya');
      expect(find.text('HapusSaya'), findsOneWidget);

      await tester.drag(find.text('HapusSaya'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      // gerbang PIN dulu (default 123456), lalu dialog konfirmasi hapus
      await tester.enterText(find.byType(TextField).first, '123456');
      await tester.tap(find.widgetWithText(FilledButton, 'Lanjut'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();

      expect(find.text('HapusSaya'), findsNothing);
    });

    testWidgets('search memfilter list', (tester) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());
      final router = GoRouter.of(tester.element(find.byType(Navigator).first));

      await _saveGuest(tester, router, id: 's1', nama: 'Alpha');
      await _saveGuest(tester, router, id: 's2', nama: 'Beta');

      await tester.enterText(find.byType(TextField).first, 'Alp');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsNothing);
    });

    testWidgets('seed banyak data → list tampil & bisa scroll', (tester) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Navigator).first),
      );
      // Seed deterministik via mergeGuests: scannedAt naik per tamu → urutan
      // list (scannedAt DESC) pasti Tamu 24 di atas ... Tamu 00 di bawah.
      final repo = container.read(guestRepositoryProvider);
      final base = DateTime.now().subtract(const Duration(hours: 1));
      await repo.mergeGuests([
        for (var i = 0; i < 25; i++)
          GuestModel(
            id: 0,
            qrPayload: 'seed-$i',
            nama: 'Tamu ${i.toString().padLeft(2, '0')}',
            scannedAt: base.add(Duration(seconds: i)),
            createdAt: base.add(Duration(seconds: i)),
          ),
      ]);
      refreshGuestData(container);
      await tester.pumpAndSettle();

      // Halaman pertama: tamu terbaru di atas
      expect(find.text('Tamu 24'), findsOneWidget);
      expect(find.text('Tamu 00'), findsNothing);

      // Scroll ke bawah sampai load-more memuat halaman berikutnya
      final scrollable = find.byType(Scrollable).first;
      for (var i = 0; i < 12 && find.text('Tamu 00').evaluate().isEmpty; i++) {
        await tester.drag(scrollable, const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      expect(find.text('Tamu 00'), findsOneWidget);
    });
  });
}
