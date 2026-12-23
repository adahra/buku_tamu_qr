// Widget tests for the quick check-in result card and screen.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:hadir/core/providers.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/presentation/screens/checkin_screen.dart';
import 'package:hadir/presentation/widgets/checkin_result_card.dart';

/// Minimal fake scanner controller that records start/stop calls.
class _FakeScannerController extends MobileScannerController {
  int startCount = 0;
  int stopCount = 0;

  @override
  Future<void> start({
    CameraFacing? cameraDirection,
    CameraLensType? cameraLensType,
  }) async {
    startCount++;
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }
}

Future<PermissionStatus> _grantedPermission() async => PermissionStatus.granted;

GuestModel _guest({
  String nama = 'Budi Santoso',
  String? instansi = 'PT Maju',
  String? noMeja = '5',
  DateTime? checkinAt,
}) {
  return GuestModel(
    id: 1,
    qrPayload: '{"id":"G1"}',
    nama: nama,
    instansi: instansi,
    noMeja: noMeja,
    kehadiran: true,
    checkinAt: checkinAt,
    scannedAt: DateTime(2026, 1, 1, 8),
    createdAt: DateTime(2026, 1, 1, 8),
  );
}

Widget _wrapCard(CheckinResultCard card) {
  return MaterialApp(home: Scaffold(body: card));
}

void main() {
  group('CheckinResultCard', () {
    testWidgets('CheckInSuccess menampilkan data tamu, jam, dan latar hijau', (
      tester,
    ) async {
      final guest = _guest(checkinAt: DateTime(2026, 1, 1, 9, 14));

      await tester.pumpWidget(
        _wrapCard(
          CheckinResultCard(
            result: CheckInSuccess(guest),
            onContinue: () {},
            onRegister: () {},
          ),
        ),
      );

      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('PT Maju'), findsOneWidget);
      expect(find.text('Meja 5'), findsOneWidget);
      expect(find.text('Hadir • 09:14'), findsOneWidget);
      final container = tester.widget<Container>(
        find.byKey(const Key('checkin_result_card')),
      );
      expect(container.color, Colors.green.shade600);
    });

    testWidgets(
      'CheckInAlready dengan checkinAt menampilkan jam dan latar amber',
      (tester) async {
        final guest = _guest(checkinAt: DateTime(2026, 1, 1, 9, 2));

        await tester.pumpWidget(
          _wrapCard(
            CheckinResultCard(
              result: CheckInAlready(guest),
              onContinue: () {},
              onRegister: () {},
            ),
          ),
        );

        expect(find.text('Sudah check-in • 09:02'), findsOneWidget);
        final container = tester.widget<Container>(
          find.byKey(const Key('checkin_result_card')),
        );
        expect(container.color, Colors.amber.shade600);
      },
    );

    testWidgets(
      'CheckInAlready tanpa checkinAt menampilkan Sudah check-in tanpa jam',
      (tester) async {
        final guest = _guest(checkinAt: null);

        await tester.pumpWidget(
          _wrapCard(
            CheckinResultCard(
              result: CheckInAlready(guest),
              onContinue: () {},
              onRegister: () {},
            ),
          ),
        );

        expect(find.text('Sudah check-in'), findsOneWidget);
        expect(find.textContaining('•'), findsNothing);
      },
    );

    testWidgets('CheckInNotFound menampilkan tombol dan memanggil callback', (
      tester,
    ) async {
      var continueCount = 0;
      var registerCount = 0;

      await tester.pumpWidget(
        _wrapCard(
          CheckinResultCard(
            result: CheckInNotFound(QrPayload(id: 'X1', nama: 'Tamu Walk-in')),
            onContinue: () => continueCount++,
            onRegister: () => registerCount++,
          ),
        ),
      );

      expect(find.text('Tamu tidak ditemukan'), findsOneWidget);
      expect(find.text('Tamu Walk-in'), findsOneWidget);
      expect(find.text('Daftarkan Tamu'), findsOneWidget);
      expect(find.text('Lanjut Scan'), findsOneWidget);
      final container = tester.widget<Container>(
        find.byKey(const Key('checkin_result_card')),
      );
      expect(container.color, Colors.red.shade600);

      await tester.tap(find.text('Daftarkan Tamu'));
      expect(registerCount, 1);

      await tester.tap(find.text('Lanjut Scan'));
      expect(continueCount, 1);
    });
  });

  group('CheckinScreen', () {
    late AppDatabase db;
    late GuestRepository repo;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = GuestRepository(db);
      await repo.upsertFromQr(
        QrPayload(id: 'C1', nama: 'Tamu Satu', kehadiran: false),
      );
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets('menampilkan judul Check-in dan mengikuti lifecycle kamera', (
      tester,
    ) async {
      final fakeController = _FakeScannerController();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [guestRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            home: CheckinScreen(
              permissionRequester: _grantedPermission,
              controllerFactory: () => fakeController,
            ),
          ),
        ),
      );

      // Wait for async permission + controller init + stats to complete.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Check-in'), findsOneWidget);
      expect(find.text('Hadir 0 / 1'), findsOneWidget);

      final startBefore = fakeController.startCount;
      final stopBefore = fakeController.stopCount;

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(milliseconds: 10));
      expect(
        fakeController.stopCount,
        greaterThan(stopBefore),
        reason: 'camera should stop on pause',
      );

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 10));
      expect(
        fakeController.startCount,
        greaterThan(startBefore),
        reason: 'camera should start on resume',
      );
    });
  });
}
