// Widget tests for the P2P sync screen (Tuan Rumah / Gabung).

import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/services/sync_service.dart';
import 'package:hadir/core/utils/sync_protocol.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/presentation/screens/scan_screen.dart'
    show CameraControllerFactory, PermissionRequester;
import 'package:hadir/presentation/screens/sync_screen.dart';

/// Fake scanner controller modeled after the check-in screen test: records
/// start/stop/dispose calls and detects concurrent starts like the real one.
class _FakeScannerController extends MobileScannerController {
  int startCount = 0;
  int stopCount = 0;
  int concurrentStartCount = 0;
  bool _disposed = false;

  bool get disposed => _disposed;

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

class _FakeSyncService implements SyncService {
  _FakeSyncService({
    this.joinResult = const MergeResult(added: 1, updated: 2, unchanged: 3),
    this.joinError,
  });

  final List<String> ips = const ['192.168.43.1'];
  final int port = 8080;
  MergeResult joinResult;
  Object? joinError;

  int startHostCount = 0;
  int joinCount = 0;
  int stopCount = 0;
  String? lastJoinQr;
  String? qrData;
  StreamController<MergeResult>? resultsController;
  Completer<void>? startHostGate;

  @override
  Future<SyncHostSession> startHost({
    List<String>? ipsOverride,
    InternetAddress? bindAddress,
  }) async {
    startHostCount++;
    final gate = startHostGate;
    if (gate != null) await gate.future;
    final effectiveIps = ipsOverride ?? ips;
    qrData = encodePairingQr(
      ips: effectiveIps,
      port: port,
      token: 'test-token',
    );
    final controller = StreamController<MergeResult>.broadcast();
    resultsController = controller;
    return SyncHostSession(
      qrData!,
      effectiveIps,
      port,
      controller.stream,
      () async {
        stopCount++;
        if (!controller.isClosed) unawaited(controller.close());
      },
    );
  }

  @override
  Future<MergeResult> joinWithQr(String rawQr) async {
    joinCount++;
    lastJoinQr = rawQr;
    final error = joinError;
    if (error != null) throw error;
    return joinResult;
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }
}

Future<PermissionStatus> _grantedPermission() async => PermissionStatus.granted;

final String _validPairingQr = encodePairingQr(
  ips: const ['192.168.43.1'],
  port: 8080,
  token: 'test-token',
);

late AppDatabase _sharedDb;
late GuestRepository _sharedRepo;

Widget _app(
  _FakeSyncService service, {
  PermissionRequester? permissionRequester,
  CameraControllerFactory? controllerFactory,
  GuestRepository? repo,
}) {
  return ProviderScope(
    overrides: [
      syncServiceProvider.overrideWithValue(service),
      guestRepositoryProvider.overrideWithValue(repo ?? _sharedRepo),
    ],
    child: MaterialApp(
      home: SyncScreen(
        permissionRequester: permissionRequester,
        controllerFactory: controllerFactory,
      ),
    ),
  );
}

Future<void> _pumpJoinReady(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.steenbakker.mobile_scanner/scanner/method'),
          (call) async => null,
        );
    _sharedDb = AppDatabase.forTesting(NativeDatabase.memory());
    _sharedRepo = GuestRepository(_sharedDb);
  });

  tearDownAll(() async {
    await _sharedDb.close();
  });

  testWidgets('awal menampilkan pilihan Tuan Rumah dan Gabung', (tester) async {
    final service = _FakeSyncService();

    await tester.pumpWidget(_app(service));

    expect(find.text(AppStrings.syncTitle), findsOneWidget);
    expect(find.text(AppStrings.syncHostMode), findsOneWidget);
    expect(find.text(AppStrings.syncJoinMode), findsOneWidget);
    expect(find.text(AppStrings.syncHostDescription), findsOneWidget);
    expect(find.text(AppStrings.syncJoinDescription), findsOneWidget);
    expect(find.text(AppStrings.syncHostChoose), findsOneWidget);
    expect(find.text(AppStrings.syncJoinChoose), findsOneWidget);
    expect(service.startHostCount, 0);
    expect(service.joinCount, 0);
  });

  testWidgets(
    'mode Tuan Rumah menampilkan panduan, QR pairing, dan ringkasan hasil',
    (tester) async {
      final service = _FakeSyncService();

      await tester.pumpWidget(_app(service));

      await tester.tap(find.text(AppStrings.syncHostChoose));
      await tester.pump();

      expect(find.textContaining('Nyalakan hotspot'), findsOneWidget);
      expect(find.text(AppStrings.syncHostReminder), findsOneWidget);
      expect(find.text(AppStrings.syncStart), findsOneWidget);
      expect(
        service.startHostCount,
        0,
        reason: 'tidak boleh memanggil jaringan sebelum Mulai',
      );

      await tester.tap(find.text(AppStrings.syncStart));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(service.startHostCount, 1);
      expect(find.byType(QrImageView), findsOneWidget);
      final pairing = decodePairingQr(service.qrData!);
      expect(pairing.ips, ['192.168.43.1']);
      expect(pairing.port, 8080);
      expect(find.text('192.168.43.1:8080'), findsOneWidget);
      expect(find.text(AppStrings.syncWaiting), findsOneWidget);

      service.resultsController!.add(
        const MergeResult(added: 1, updated: 2, unchanged: 3),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      await tester.scrollUntilVisible(
        find.text('Tambah 1 · Perbarui 2 · Tetap 3'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Tambah 1 · Perbarui 2 · Tetap 3'), findsOneWidget);

      // Tombol kembali ke pilihan menghentikan sesi host.
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 10));
      expect(find.text(AppStrings.syncHostMode), findsOneWidget);
      expect(find.text(AppStrings.syncJoinMode), findsOneWidget);
      expect(service.stopCount, greaterThanOrEqualTo(1));
    },
  );

  testWidgets(
    'kembali saat startHost tertunda menghentikan sesi yang baru jadi',
    (tester) async {
      final gate = Completer<void>();
      final service = _FakeSyncService()..startHostGate = gate;

      await tester.pumpWidget(_app(service));

      await tester.tap(find.text(AppStrings.syncHostChoose));
      await tester.pump();
      await tester.tap(find.text(AppStrings.syncStart));
      await tester.pump();
      expect(service.startHostCount, 1);

      // Kembali ke pilihan sebelum startHost selesai.
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pump();
      expect(find.text(AppStrings.syncHostMode), findsOneWidget);

      // startHost baru selesai setelah layar meninggalkan mode host.
      gate.complete();
      await tester.pumpAndSettle();

      expect(service.stopCount, greaterThanOrEqualTo(1));
      expect(find.text(AppStrings.syncWaiting), findsNothing);
      expect(find.byType(QrImageView), findsNothing);

      // Masuk lagi ke mode Tuan Rumah: tombol Mulai tidak terkunci spinner.
      await tester.tap(find.text(AppStrings.syncHostChoose));
      await tester.pump();
      final mulai = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, AppStrings.syncStart),
      );
      expect(mulai.onPressed, isNotNull);
    },
  );

  testWidgets('mode Gabung menampilkan kamera scan dan tombol kembali', (
    tester,
  ) async {
    final fakeController = _FakeScannerController();
    final service = _FakeSyncService();

    await tester.pumpWidget(
      _app(
        service,
        permissionRequester: _grantedPermission,
        controllerFactory: () => fakeController,
      ),
    );

    await tester.tap(find.text(AppStrings.syncJoinChoose));
    await _pumpJoinReady(tester);

    expect(find.byType(MobileScanner), findsOneWidget);
    expect(fakeController.startCount, 1);
    expect(find.byIcon(Icons.flash_off), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));

    expect(find.text(AppStrings.syncHostMode), findsOneWidget);
    expect(find.text(AppStrings.syncJoinMode), findsOneWidget);
    expect(find.byType(MobileScanner), findsNothing);
    expect(fakeController.disposed, isTrue);
  });

  testWidgets(
    'QR pairing terdeteksi memanggil joinWithQr dan menampilkan hasil',
    (tester) async {
      final fakeController = _FakeScannerController();
      final service = _FakeSyncService(
        joinResult: const MergeResult(added: 1, updated: 2, unchanged: 3),
      );
      await tester.pumpWidget(
        _app(
          service,
          permissionRequester: _grantedPermission,
          controllerFactory: () => fakeController,
        ),
      );

      await tester.tap(find.text(AppStrings.syncJoinChoose));
      await _pumpJoinReady(tester);

      expect(find.byType(MobileScanner), findsOneWidget);
      tester
          .widget<MobileScanner>(find.byType(MobileScanner))
          .onDetect!
          .call(BarcodeCapture(barcodes: [Barcode(rawValue: _validPairingQr)]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(service.joinCount, 1);
      expect(service.lastJoinQr, _validPairingQr);
      expect(find.byType(MobileScanner), findsNothing);
      expect(find.text('Tambah 1 · Perbarui 2 · Tetap 3'), findsOneWidget);
      expect(await _sharedRepo.getSetting(kLastSyncSettingKey), isNotNull);
    },
  );

  testWidgets(
    'join gagal menampilkan kartu error dan Coba Lagi memulai kamera',
    (tester) async {
      final fakeController = _FakeScannerController();
      final service = _FakeSyncService(
        joinError: const SyncException(
          'Tidak bisa terhubung ke HP tuan rumah.',
        ),
      );

      await tester.pumpWidget(
        _app(
          service,
          permissionRequester: _grantedPermission,
          controllerFactory: () => fakeController,
        ),
      );

      await tester.tap(find.text(AppStrings.syncJoinChoose));
      await _pumpJoinReady(tester);

      tester
          .widget<MobileScanner>(find.byType(MobileScanner))
          .onDetect!
          .call(BarcodeCapture(barcodes: [Barcode(rawValue: _validPairingQr)]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(AppStrings.syncFailed), findsOneWidget);
      expect(
        find.text('Tidak bisa terhubung ke HP tuan rumah.'),
        findsOneWidget,
      );
      expect(find.text(AppStrings.syncTryAgain), findsOneWidget);
      expect(find.byType(MobileScanner), findsNothing);

      final startsAfterError = fakeController.startCount;
      await tester.tap(find.text(AppStrings.syncTryAgain));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));

      expect(find.byType(MobileScanner), findsOneWidget);
      expect(find.text(AppStrings.syncFailed), findsNothing);
      expect(fakeController.startCount, startsAfterError + 1);
      expect(fakeController.concurrentStartCount, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'kamera Gabung berhenti saat paused dan mulai lagi saat resumed',
    (tester) async {
      final fakeController = _FakeScannerController();
      final service = _FakeSyncService();

      await tester.pumpWidget(
        _app(
          service,
          permissionRequester: _grantedPermission,
          controllerFactory: () => fakeController,
        ),
      );

      await tester.tap(find.text(AppStrings.syncJoinChoose));
      await _pumpJoinReady(tester);

      final startBefore = fakeController.startCount;
      final stopBefore = fakeController.stopCount;

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(milliseconds: 10));
      expect(fakeController.stopCount, greaterThan(stopBefore));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 10));
      expect(fakeController.startCount, greaterThan(startBefore));
    },
  );
}
