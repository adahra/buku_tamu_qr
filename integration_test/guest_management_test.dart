import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/models/filter_params.dart';
import 'package:hadir/core/providers.dart';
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

      // konfirmasi hapus ('Hapus'), lalu verifikasi PIN ('Lanjut')
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Lanjut'));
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
      final repo = container.read(guestRepositoryProvider);
      for (var i = 0; i < 25; i++) {
        await repo.upsertFromQr(
          QrPayload(id: 'p$i', nama: 'Tamu ${i.toString().padLeft(2, '0')}'),
        );
      }
      // refresh data - must match home screen's effectiveParams (limit=20, offset=0)
      final listParams = const FilterParams().copyWith(limit: 20, offset: 0);
      container.invalidate(filteredGuestListProvider(listParams));
      container.invalidate(filteredGuestCountProvider(const FilterParams()));
      container.invalidate(guestListProvider);
      container.invalidate(statsProvider);
      container.invalidate(statsByInstansiProvider);
      await tester.pumpAndSettle();
      // pull-to-refresh gesture to force reload
      await tester.drag(find.text('Tamu 00'), const Offset(0, 400));
      await tester.pumpAndSettle();

      expect(find.text('Tamu 00'), findsOneWidget);

      // scroll down (load more / reveal later items)
      await tester.drag(find.text('Tamu 00'), const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await tester.pumpAndSettle();

      final laterVisible =
          find.text('Tamu 20').evaluate().isNotEmpty ||
          find.text('Tamu 24').evaluate().isNotEmpty ||
          find.text('Tamu 15').evaluate().isNotEmpty;
      expect(laterVisible, isTrue);
    });
  });
}
