import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/native.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:hadir/core/providers.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/main.dart';
import 'package:hadir/presentation/screens/form_screen.dart';

void main() {
  initializeDateFormatting('id_ID', null);

  group('Scan → Form → Save → List Integration', () {
    late AppDatabase database;
    late ProviderContainer container;

    setUp(() async {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      container = ProviderContainer(
        observers: [],
        overrides: [
          databaseProvider.overrideWithValue(database),
          guestRepositoryProvider.overrideWithValue(GuestRepository(database)),
        ],
      );
    });

    tearDown(() async {
      await database.close();
      container.dispose();
    });

    Future<GoRouter> pumpAppAndGetRouter(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(database),
            guestRepositoryProvider.overrideWithValue(
              GuestRepository(database),
            ),
          ],
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();
      return GoRouter.of(tester.element(find.text('Registrasi Tamu')));
    }

    testWidgets('complete flow: form pre-filled → save → appears in list', (
      WidgetTester tester,
    ) async {
      final router = await pumpAppAndGetRouter(tester);

      expect(find.text('Registrasi Tamu'), findsOneWidget);

      router.go(
        '/form',
        extra: {
          'qrPayload': QrPayload(
            id: 'TAMU-001',
            nama: 'Budi Santoso',
            instansi: 'PT Maju Jaya',
            noMeja: '5',
            kehadiran: true,
          ),
          'kioskMode': false,
        },
      );
      await tester.pumpAndSettle();

      expect(find.byType(FormScreen), findsOneWidget);
      expect(find.text('Form Registrasi'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsWidgets);
      expect(find.text('PT Maju Jaya'), findsWidgets);
      expect(find.text('5'), findsWidgets);

      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // Navigate manually from outside form since context.go('/') doesn't work in test
      router.go('/');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Registrasi Tamu'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsWidgets);
      expect(find.text('PT Maju Jaya'), findsWidgets);
      expect(find.text('Meja: 5'), findsWidgets);

      final guests = await GuestRepository(database).getAll();
      expect(guests.length, 1);
      expect(guests[0].nama, 'Budi Santoso');
      expect(guests[0].instansi, 'PT Maju Jaya');
      expect(guests[0].noMeja, '5');
    });

    testWidgets('duplicate QR shows snackbar and does not create duplicate', (
      WidgetTester tester,
    ) async {
      final router = await pumpAppAndGetRouter(tester);

      await GuestRepository(database).upsertFromQr(
        QrPayload(
          id: 'TAMU-001',
          idUnik: 'UNIK-123',
          nama: 'Existing Guest',
          instansi: 'Old Company',
          noMeja: '1',
        ),
      );

      router.go(
        '/form',
        extra: {
          'qrPayload': QrPayload(
            id: 'TAMU-001',
            idUnik: 'UNIK-123',
            nama: 'New Name',
            instansi: 'New Company',
            noMeja: '2',
            kehadiran: true,
          ),
          'kioskMode': false,
        },
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Re-check-in: New Name'), findsOneWidget);

      final guests = await GuestRepository(database).getAll();
      expect(guests.length, 1);
      expect(guests[0].nama, 'New Name');
    });

    testWidgets('form validation: empty nama shows error', (
      WidgetTester tester,
    ) async {
      final router = await pumpAppAndGetRouter(tester);

      router.go(
        '/form',
        extra: {
          'qrPayload': QrPayload(
            id: 'TAMU-001',
            nama: '',
            instansi: 'PT Test',
            noMeja: '1',
          ),
          'kioskMode': false,
        },
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Nama wajib diisi'), findsOneWidget);
    });

    testWidgets('form validation: invalid noMeja shows error', (
      WidgetTester tester,
    ) async {
      final router = await pumpAppAndGetRouter(tester);

      router.go(
        '/form',
        extra: {
          'qrPayload': QrPayload(
            id: 'TAMU-001',
            nama: 'Test Guest',
            instansi: 'PT Test',
            noMeja: 'A#1',
          ),
          'kioskMode': false,
        },
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(
        find.text('Nomor meja hanya huruf, angka, spasi, atau - _ . /'),
        findsOneWidget,
      );
    });

    testWidgets('kiosk mode: save then list', (WidgetTester tester) async {
      final router = await pumpAppAndGetRouter(tester);

      router.go(
        '/form',
        extra: {
          'qrPayload': QrPayload(
            id: 'TAMU-001',
            nama: 'Kiosk Guest',
            instansi: 'PT Kiosk',
            noMeja: '3',
            kehadiran: true,
          ),
          'kioskMode': true,
        },
      );
      await tester.pumpAndSettle();

      expect(find.byType(FormScreen), findsOneWidget);
      expect(find.text('Kiosk Guest'), findsWidgets);

      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // For kiosk mode, it does context.pop() not context.go('/')
      // So we navigate manually to check the list
      router.go('/');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));

      final guests = await GuestRepository(database).getAll();
      expect(guests.length, 1);
      expect(guests[0].nama, 'Kiosk Guest');
    });
  });
}
