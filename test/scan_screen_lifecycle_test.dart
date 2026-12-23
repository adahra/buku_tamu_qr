// Widget test for ScanScreen lifecycle observer (start/stop camera on
// paused/resumed app lifecycle events). Camera controller is injected via
// controllerFactory to avoid touching the platform.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:hadir/presentation/screens/scan_screen.dart';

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

void main() {
  testWidgets(
    'didChangeAppLifecycleState paused stops camera and resumed starts it',
    (WidgetTester tester) async {
      final fakeController = _FakeScannerController();

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: ScanScreen(
              permissionRequester: _grantedPermission,
              controllerFactory: () => fakeController,
            ),
          ),
        ),
      );

      // Wait for async permission + controller init to complete.
      await tester.pump(const Duration(milliseconds: 100));

      final startBefore = fakeController.startCount;
      final stopBefore = fakeController.stopCount;

      // Simulate app paused -> camera should be stopped.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(milliseconds: 10));

      expect(
        fakeController.stopCount,
        greaterThan(stopBefore),
        reason: 'camera should stop on pause',
      );

      // Simulate app resumed -> camera should be started again.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 10));

      expect(
        fakeController.startCount,
        greaterThan(startBefore),
        reason: 'camera should start on resume',
      );
    },
  );
}
