import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/presentation/screens/scan_screen.dart'
    show CameraControllerFactory, PermissionRequester;
import 'package:hadir/presentation/widgets/checkin_result_card.dart';
import 'package:hadir/presentation/widgets/scan_overlay.dart';

/// Layar check-in cepat: scan QR langsung menandai tamu hadir.
class CheckinScreen extends ConsumerStatefulWidget {
  const CheckinScreen({
    super.key,
    this.permissionRequester,
    this.controllerFactory,
  });

  final PermissionRequester? permissionRequester;
  final CameraControllerFactory? controllerFactory;

  @override
  ConsumerState<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends ConsumerState<CheckinScreen>
    with WidgetsBindingObserver {
  MobileScannerController? controller;
  bool _permissionGranted = false;
  bool _isProcessing = false;
  bool _torchOn = false;
  CheckInResult? _result;
  Timer? _autoContinueTimer;
  bool _appPaused = false;
  DateTime? _lastSyncAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _requestPermissionAndInitialize();
    unawaited(_loadLastSync());
  }

  Future<void> _loadLastSync() async {
    try {
      final raw = await ref
          .read(guestRepositoryProvider)
          .getSetting(kLastSyncSettingKey);
      final ms = raw == null ? null : int.tryParse(raw);
      if (!mounted) return;
      setState(() {
        _lastSyncAt = ms == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(ms);
      });
    } catch (e) {
      debugPrint('CheckinScreen load last sync error: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _appPaused = true;
        _autoContinueTimer?.cancel();
        _autoContinueTimer = null;
        controller?.stop();
        break;
      case AppLifecycleState.resumed:
        _appPaused = false;
        if (_result == null) {
          unawaited(_startCameraSafely());
        }
        break;
      default:
        break;
    }
  }

  /// Starts the camera only when foregrounded, no result card is shown, and
  /// the controller is neither running nor already starting.
  Future<void> _startCameraSafely() async {
    final c = controller;
    if (c == null || _appPaused || _result != null) return;
    if (c.value.isStarting || c.value.isRunning) return;
    try {
      await c.start();
    } on MobileScannerException catch (e) {
      debugPrint('CheckinScreen start skipped: ${e.errorCode}');
    } catch (e) {
      debugPrint('CheckinScreen start failed: $e');
    }
  }

  Future<void> _requestPermissionAndInitialize() async {
    final requester = widget.permissionRequester ?? Permission.camera.request;
    final status = await requester();
    if (!mounted) return;
    _permissionGranted = status.isGranted;
    if (!_permissionGranted) {
      _showError(AppStrings.checkinPermissionRequired);
      return;
    }
    controller =
        widget.controllerFactory?.call() ??
        MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
    if (mounted) setState(() {});
  }

  Future<void> _toggleTorch() async {
    try {
      await controller?.toggleTorch();
      if (mounted) setState(() => _torchOn = !_torchOn);
    } catch (_) {
      // Torch unsupported on this device; keep UI state unchanged.
    }
  }

  void _switchCamera() => controller?.switchCamera();

  void _onDetect(BarcodeCapture capture) async {
    if (_isProcessing || _result != null) return;
    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;
    final rawValue = barcodes.first.rawValue;
    if (rawValue == null || rawValue.isEmpty) return;

    _isProcessing = true;
    var cameraStopped = false;
    try {
      final payload = QrPayload.fromJson(rawValue);
      if (!payload.isValid) {
        _showError(AppStrings.checkinInvalidId);
        return;
      }

      await controller?.stop();
      cameraStopped = true;
      final result = await ref
          .read(guestRepositoryProvider)
          .checkInByPayload(payload);
      if (!mounted) return;

      _triggerFeedback(result);
      setState(() => _result = result);
      ref.invalidateGuestLists();

      if (result is CheckInSuccess || result is CheckInAlready) {
        _autoContinueTimer?.cancel();
        _autoContinueTimer = Timer(const Duration(seconds: 2), () {
          if (!_appPaused) unawaited(_resume());
        });
      }
    } catch (e) {
      debugPrint('CheckinScreen detect error: $e');
      _showError(AppStrings.checkinInvalidFormat);
      if (cameraStopped && mounted) {
        await _startCameraSafely();
      }
    } finally {
      _isProcessing = false;
    }
  }

  void _triggerFeedback(CheckInResult result) {
    switch (result) {
      case CheckInSuccess():
        unawaited(HapticFeedback.heavyImpact());
        unawaited(SystemSound.play(SystemSoundType.click));
      case CheckInAlready():
        unawaited(HapticFeedback.mediumImpact());
        unawaited(SystemSound.play(SystemSoundType.click));
      case CheckInNotFound():
        unawaited(HapticFeedback.vibrate());
        unawaited(SystemSound.play(SystemSoundType.alert));
    }
  }

  Future<void> _resume() async {
    _autoContinueTimer?.cancel();
    _autoContinueTimer = null;
    if (!mounted || _appPaused) return;
    // Clearing the result remounts MobileScanner, whose autoStart starts the
    // camera exactly once. Do not call start() here as well.
    setState(() => _result = null);
  }

  void _onContinue() {
    _autoContinueTimer?.cancel();
    unawaited(_resume());
  }

  Future<void> _onRegister() async {
    final result = _result;
    if (result is! CheckInNotFound) return;
    _autoContinueTimer?.cancel();
    _autoContinueTimer = null;
    await controller?.stop();
    if (!mounted) return;
    await context.push('/form', extra: {'qrPayload': result.payload});
    if (!mounted) return;
    ref.invalidateGuestLists();
    await _resume();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  void dispose() {
    _autoContinueTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final statsAsync = ref.watch(statsProvider);
    final counterText = statsAsync.when(
      data: (s) => '${AppStrings.checkinCounterPrefix}${s.hadir} / ${s.total}',
      loading: () => '${AppStrings.checkinCounterPrefix}- / -',
      error: (_, _) => '${AppStrings.checkinCounterPrefix}- / -',
    );

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(AppStrings.checkinTitle),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                counterText,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          if (_permissionGranted) ...[
            IconButton(
              icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
              tooltip: _torchOn
                  ? AppStrings.checkinTorchOn
                  : AppStrings.checkinTorchOff,
              onPressed: _toggleTorch,
            ),
            IconButton(
              icon: const Icon(Icons.cameraswitch),
              tooltip: AppStrings.checkinSwitchCamera,
              onPressed: _switchCamera,
            ),
          ],
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildLastSyncChip() {
    final last = _lastSyncAt;
    final stale =
        last == null ||
        DateTime.now().difference(last) >= const Duration(minutes: 15);
    final text = last == null
        ? AppStrings.syncNever
        : '${AppStrings.syncLastPrefix}${DateFormat('HH:mm').format(last)}'
              '${stale ? AppStrings.syncStaleSuffix : ''}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: stale ? Colors.amber.shade200 : Colors.white,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (!_permissionGranted) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.camera_alt_outlined, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              AppStrings.checkinPermissionTitle,
              style: TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _requestPermissionAndInitialize,
              child: const Text(AppStrings.checkinRequestPermission),
            ),
          ],
        ),
      );
    }

    final result = _result;
    if (result != null) {
      return CheckinResultCard(
        result: result,
        onContinue: _onContinue,
        onRegister: () => unawaited(_onRegister()),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final camera = controller;
        if (size.width <= 0 || size.height <= 0 || camera == null) {
          return const SizedBox.shrink();
        }
        final scanAreaSize = size.width * 0.7;
        final scanRect = Rect.fromLTWH(
          (size.width - scanAreaSize) / 2,
          (size.height - scanAreaSize) / 2,
          scanAreaSize,
          scanAreaSize,
        );
        return Stack(
          children: [
            MobileScanner(
              controller: camera,
              onDetect: _onDetect,
              scanWindow: scanRect,
            ),
            Positioned(
              left: scanRect.left,
              top: scanRect.top,
              width: scanRect.width,
              height: scanRect.height,
              child: ScanOverlay(scanRect: scanRect),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: 32,
              child: Center(
                child: Text(
                  AppStrings.checkinGuide,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Center(child: _buildLastSyncChip()),
            ),
          ],
        );
      },
    );
  }
}
