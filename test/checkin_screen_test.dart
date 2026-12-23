// Widget tests for the quick check-in result card and screen.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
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

/// Fake scanner controller that records start/stop calls and models the
/// in-flight start state so concurrent `start()` calls throw like the real
/// controller.
class _FakeScannerController extends MobileScannerController {
  int startCount = 0;
  int stopCount = 0;
  int concurrentStartCount = 0;
  Completer<void>? startGate;
  bool _disposed = false;

  @override
  Future<void> dispose() async {
    _disposed = true;
    await super.dispose();
  }

  @override
  Future<void> start({
    CameraFacing? cameraDirection,
    CameraLensType? cameraLensType,
  }) async {
    if (_disposed) return;
    if (value.isRunning) return;
    if (value.isStarting) {
      concurrentStartCount++;
      throw const MobileScannerException(
        errorCode: MobileScannerErrorCode.controllerInitializing,
        errorDetails: MobileScannerErrorDetails(
          message: 'Controller is already starting',
        ),
      );
    }
    value = value.copyWith(isStarting: true);
    startCount++;
    final gate = startGate;
    if (gate != null) await gate.future;
    if (_disposed) return;
    value = value.copyWith(
      isStarting: false,
      isRunning: true,
      isInitialized: true,
    );
  }

  @override
  Future<void> stop() async {
    stopCount++;
    if (_disposed) return;
    value = value.copyWith(isStarting: false, isRunning: false);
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

    setUpAll(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel(
              'dev.steenbakker.mobile_scanner/scanner/method',
            ),
            (call) async => null,
          );
    });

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

    testWidgets(
      'hasil check-in tampil dan auto-resume 2 dtk tanpa double start',
      (tester) async {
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
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(MobileScanner), findsOneWidget);
        expect(fakeController.startCount, 1);
        expect(fakeController.value.isRunning, isTrue);

        final qrValue = QrPayload(
          id: 'C1',
          nama: 'Tamu Satu',
          kehadiran: false,
        ).toJson();
        tester
            .widget<MobileScanner>(find.byType(MobileScanner))
            .onDetect!
            .call(BarcodeCapture(barcodes: [Barcode(rawValue: qrValue)]));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Tamu Satu'), findsOneWidget);
        expect(find.textContaining('Hadir • '), findsOneWidget);
        expect(find.byType(MobileScanner), findsNothing);

        // Buat start dari auto-resume tetap in-flight saat MobileScanner
        // mount ulang, sehingga double start akan melempar exception.
        final gate = Completer<void>();
        fakeController.startGate = gate;
        final startsBeforeResume = fakeController.startCount;

        await tester.pump(const Duration(seconds: 2));
        await tester.pump();

        expect(find.text('Tamu Satu'), findsNothing);
        expect(find.byType(MobileScanner), findsOneWidget);
        expect(fakeController.startCount, startsBeforeResume + 1);
        expect(fakeController.concurrentStartCount, 0);

        fakeController.startGate = null;
        gate.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 10));
        expect(fakeController.value.isRunning, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('menampilkan Belum pernah sinkron bila belum ada data', (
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
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Belum pernah sinkron'), findsOneWidget);
    });

    testWidgets('menampilkan Sinkron terakhir HH:mm saat belum basi', (
      tester,
    ) async {
      final fakeController = _FakeScannerController();
      await repo.setSetting(
        kLastSyncSettingKey,
        DateTime.now()
            .subtract(const Duration(minutes: 2))
            .millisecondsSinceEpoch
            .toString(),
      );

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
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('Sinkron terakhir: '), findsOneWidget);
      expect(find.textContaining('waktunya sinkron'), findsNothing);
    });

    testWidgets('menampilkan pengingat saat sinkron terakhir > 15 menit', (
      tester,
    ) async {
      final fakeController = _FakeScannerController();
      await repo.setSetting(
        kLastSyncSettingKey,
        DateTime.now()
            .subtract(const Duration(minutes: 20))
            .millisecondsSinceEpoch
            .toString(),
      );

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
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('waktunya sinkron'), findsOneWidget);
    });

    testWidgets(
      'timer auto-lanjut dibatalkan saat paused dan tidak menyalakan kamera',
      (tester) async {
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
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));

        final qrValue = QrPayload(
          id: 'C1',
          nama: 'Tamu Satu',
          kehadiran: false,
        ).toJson();
        tester
            .widget<MobileScanner>(find.byType(MobileScanner))
            .onDetect!
            .call(BarcodeCapture(barcodes: [Barcode(rawValue: qrValue)]));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Tamu Satu'), findsOneWidget);
        final startsAfterResult = fakeController.startCount;

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();

        // Timer 2 dtk tidak boleh membawa hasil kembali / menyalakan kamera.
        await tester.pump(const Duration(seconds: 3));
        expect(find.text('Tamu Satu'), findsOneWidget);
        expect(fakeController.startCount, startsAfterResult);
        expect(fakeController.value.isRunning, isFalse);

        // Resume saat kartu hasil masih tampil: kamera tetap tidak start.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(find.text('Tamu Satu'), findsOneWidget);
        expect(fakeController.startCount, startsAfterResult);

        // Lanjut Scan: kartu hilang dan kamera mulai sekali lewat autoStart.
        await tester.tap(find.text('Lanjut Scan'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 10));
        expect(find.text('Tamu Satu'), findsNothing);
        expect(find.byType(MobileScanner), findsOneWidget);
        expect(fakeController.startCount, startsAfterResult + 1);
        expect(fakeController.concurrentStartCount, 0);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
