import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/domain/models/qr_payload.dart';

import 'app_bootstrap.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('On-device: registrasi', () {
    testWidgets('scan-inject → form prefill → simpan → tampil di list', (
      tester,
    ) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());

      final ctx = tester.element(find.byType(Navigator).first);
      GoRouter.of(ctx).push(
        '/form',
        extra: {
          'qrPayload': QrPayload(
            id: 'id-001',
            nama: 'Budi Santoso',
            instansi: 'Acme',
            noMeja: '12',
            kehadiran: true,
          ),
          'kioskMode': false,
        },
      );
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.formTitle), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, AppStrings.save));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.saveSuccess), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);
    });

    testWidgets('duplikat QR → snackbar oranye, tidak dobel', (tester) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());

      final router = GoRouter.of(tester.element(find.byType(Navigator).first));
      final payload = QrPayload(
        id: 'dup-1',
        nama: 'Sari',
        instansi: 'X',
        kehadiran: true,
      );

      router.push('/form', extra: {'qrPayload': payload, 'kioskMode': false});
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.save));
      await tester.pumpAndSettle();
      expect(find.text('Sari'), findsOneWidget);

      // Biarkan snackbar simpan sukses hilang agar snackbar duplikat tidak antre.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      router.push('/form', extra: {'qrPayload': payload, 'kioskMode': false});
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.save));
      await tester.pumpAndSettle();

      expect(find.textContaining(AppStrings.recheckinSuccess), findsOneWidget);
      expect(find.text('Sari'), findsOneWidget); // tidak dobel di list
    });

    testWidgets('validasi: nama kosong, nama pendek, noMeja simbol invalid', (
      tester,
    ) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());

      final router = GoRouter.of(tester.element(find.byType(Navigator).first));
      router.push(
        '/form',
        extra: {
          'qrPayload': QrPayload(id: 'v1'),
          'kioskMode': false,
        },
      );
      await tester.pumpAndSettle();

      // kosong
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.save));
      await tester.pumpAndSettle();
      expect(find.text('Nama wajib diisi'), findsOneWidget);

      // terlalu pendek
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'A');
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.save));
      await tester.pumpAndSettle();
      expect(find.text('Nama minimal 2 karakter'), findsOneWidget);

      // noMeja invalid (simbol tidak diizinkan)
      await tester.enterText(fields.at(0), 'Andi');
      await tester.enterText(fields.at(2), 'A@12');
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.save));
      await tester.pumpAndSettle();
      expect(
        find.text('Nomor meja hanya huruf, angka, spasi, atau - _ . /'),
        findsOneWidget,
      );
    });

    testWidgets('kiosk mode: simpan → kembali, snackbar kiosk', (tester) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());

      final router = GoRouter.of(tester.element(find.byType(Navigator).first));
      router.push(
        '/form',
        extra: {
          'qrPayload': QrPayload(id: 'k1', nama: 'Tamu Kiosk', kehadiran: true),
          'kioskMode': true,
        },
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, AppStrings.save));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.kioskSaveSuccess), findsOneWidget);
      // kembali (pop) — form tidak lagi tampil
      expect(find.text(AppStrings.formTitle), findsNothing);
    });
  });
}
