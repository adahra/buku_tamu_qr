import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/services/sync_service.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/presentation/screens/scan_screen.dart'
    show CameraControllerFactory, PermissionRequester;
import 'package:hadir/presentation/widgets/scan_overlay.dart';

enum _SyncMode { none, host, join }

/// Layar sinkronisasi data P2P: Tuan Rumah (bagikan QR) atau Gabung (scan QR).
class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({
    super.key,
    this.permissionRequester,
    this.controllerFactory,
  });

  final PermissionRequester? permissionRequester;
  final CameraControllerFactory? controllerFactory;

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen>
    with WidgetsBindingObserver {
  _SyncMode _mode = _SyncMode.none;

  // Host state.
  SyncHostSession? _session;
  StreamSubscription<MergeResult>? _hostSub;
  bool _startingHost = false;
  MergeResult? _lastResult;
  String? _hostError;

  // Join state.
  MobileScannerController? controller;
  bool _permissionGranted = false;
  bool _isProcessing = false;
  bool _torchOn = false;
  bool _appPaused = false;
  MergeResult? _joinResult;
  String? _joinError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_mode != _SyncMode.join) return;
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _appPaused = true;
        controller?.stop();
        break;
      case AppLifecycleState.resumed:
        _appPaused = false;
        if (_joinResult == null && _joinError == null) {
          unawaited(_startCameraSafely());
        }
        break;
      default:
        break;
    }
  }

  /// Starts the camera only when foregrounded, no result/error card is shown,
  /// and the controller is neither running nor already starting.
  Future<void> _startCameraSafely() async {
    final c = controller;
    if (c == null || _appPaused || _joinResult != null || _joinError != null) {
      return;
    }
    if (c.value.isStarting || c.value.isRunning) return;
    try {
      await c.start();
    } on MobileScannerException catch (e) {
      debugPrint('SyncScreen start skipped: ${e.errorCode}');
    } catch (e) {
      debugPrint('SyncScreen start failed: $e');
    }
  }

  void _enterHostMode() {
    setState(() {
      _mode = _SyncMode.host;
      _hostError = null;
      _lastResult = null;
      _startingHost = false;
    });
  }

  Future<void> _enterJoinMode() async {
    setState(() {
      _mode = _SyncMode.join;
      _permissionGranted = false;
      _joinResult = null;
      _joinError = null;
      _isProcessing = false;
      _torchOn = false;
      _appPaused = false;
    });
    await _requestPermissionAndInitialize();
  }

  Future<void> _requestPermissionAndInitialize() async {
    final requester = widget.permissionRequester ?? Permission.camera.request;
    final status = await requester();
    if (!mounted || _mode != _SyncMode.join) return;
    final granted = status.isGranted;
    if (!granted) {
      setState(() => _permissionGranted = false);
      _showError(AppStrings.checkinPermissionRequired);
      return;
    }
    final camera =
        controller ??
        widget.controllerFactory?.call() ??
        MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
    setState(() {
      controller = camera;
      _permissionGranted = true;
    });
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

  Future<void> _startHost() async {
    if (_startingHost || _session != null) return;
    setState(() {
      _startingHost = true;
      _hostError = null;
    });
    try {
      final session = await ref.read(syncServiceProvider).startHost();
      if (!mounted || _mode != _SyncMode.host) {
        await session.stop();
        return;
      }
      _hostSub = session.results.listen((result) {
        if (!mounted) return;
        setState(() => _lastResult = result);
        unawaited(_recordLastSync());
        ref.invalidateGuestLists();
      });
      setState(() {
        _session = session;
        _startingHost = false;
      });
    } on SyncException catch (e) {
      if (!mounted) return;
      setState(() {
        _startingHost = false;
        _hostError = e.message;
      });
    } catch (e) {
      debugPrint('SyncScreen startHost error: $e');
      if (!mounted) return;
      setState(() {
        _startingHost = false;
        _hostError = AppStrings.syncFailed;
      });
    }
  }

  void _stopHostSession() {
    final sub = _hostSub;
    _hostSub = null;
    if (sub != null) unawaited(sub.cancel());
    final session = _session;
    _session = null;
    if (session != null) unawaited(session.stop());
  }

  void _onStopHostPressed() {
    _stopHostSession();
    setState(() {
      _lastResult = null;
      _startingHost = false;
    });
  }

  Future<void> _disposeJoinResources() async {
    final c = controller;
    controller = null;
    if (c == null) return;
    try {
      await c.stop();
    } catch (e) {
      debugPrint('SyncScreen stop camera error: $e');
    }
    try {
      await c.dispose();
    } catch (e) {
      debugPrint('SyncScreen dispose camera error: $e');
    }
  }

  void _backToChoice() {
    if (_mode == _SyncMode.host) {
      _stopHostSession();
    } else if (_mode == _SyncMode.join) {
      unawaited(_disposeJoinResources());
    }
    setState(() {
      _mode = _SyncMode.none;
      _hostError = null;
      _lastResult = null;
      _joinResult = null;
      _joinError = null;
      _permissionGranted = false;
      _isProcessing = false;
      _torchOn = false;
    });
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isProcessing || _joinResult != null || _joinError != null) return;
    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;
    final rawValue = barcodes.first.rawValue;
    if (rawValue == null || rawValue.isEmpty) return;

    _isProcessing = true;
    try {
      await controller?.stop();
      final result = await ref.read(syncServiceProvider).joinWithQr(rawValue);
      if (!mounted) return;
      setState(() => _joinResult = result);
      unawaited(_recordLastSync());
      ref.invalidateGuestLists();
    } on SyncException catch (e) {
      if (!mounted) return;
      setState(() => _joinError = e.message);
    } catch (e) {
      debugPrint('SyncScreen join error: $e');
      if (!mounted) return;
      setState(() => _joinError = AppStrings.syncFailed);
    } finally {
      _isProcessing = false;
    }
  }

  void _retryJoin() {
    _appPaused = false;
    // Clearing the error remounts MobileScanner, whose autoStart starts the
    // camera exactly once. Do not call start() here as well.
    setState(() {
      _joinError = null;
      _joinResult = null;
    });
  }

  Future<void> _recordLastSync() async {
    try {
      await ref
          .read(guestRepositoryProvider)
          .setSetting(
            kLastSyncSettingKey,
            DateTime.now().millisecondsSinceEpoch.toString(),
          );
    } catch (e) {
      debugPrint('SyncScreen record last sync error: $e');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  String _formatSummary(MergeResult r) {
    return '${AppStrings.syncResultPrefix}${r.added}'
        '${AppStrings.syncSummarySeparator}'
        '${AppStrings.syncResultUpdated}${r.updated}'
        '${AppStrings.syncSummarySeparator}'
        '${AppStrings.syncResultUnchanged}${r.unchanged}';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hostSub?.cancel();
    final session = _session;
    _session = null;
    if (session != null) unawaited(session.stop());
    final c = controller;
    controller = null;
    if (c != null) unawaited(c.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isJoin = _mode == _SyncMode.join;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.syncTitle),
        leading: IconButton(
          icon: Icon(_mode == _SyncMode.none ? Icons.close : Icons.arrow_back),
          tooltip: _mode == _SyncMode.none ? null : AppStrings.syncBackToChoice,
          onPressed: _mode == _SyncMode.none
              ? () => context.pop()
              : _backToChoice,
        ),
        actions: [
          if (isJoin && _permissionGranted) ...[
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

  Widget _buildBody() {
    switch (_mode) {
      case _SyncMode.none:
        return _buildChoice();
      case _SyncMode.host:
        return _buildHost();
      case _SyncMode.join:
        return _buildJoin();
    }
  }

  Widget _buildChoice() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _ChoiceCard(
          icon: Icons.wifi_tethering,
          title: AppStrings.syncHostMode,
          description: AppStrings.syncHostDescription,
          buttonLabel: AppStrings.syncHostChoose,
          onPressed: _enterHostMode,
        ),
        const SizedBox(height: 16),
        _ChoiceCard(
          icon: Icons.qr_code_scanner,
          title: AppStrings.syncJoinMode,
          description: AppStrings.syncJoinDescription,
          buttonLabel: AppStrings.syncJoinChoose,
          onPressed: () => unawaited(_enterJoinMode()),
        ),
      ],
    );
  }

  Widget _buildHost() {
    final session = _session;
    final lastResult = _lastResult;
    final hostError = _hostError;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                Icon(Icons.wifi_tethering, size: 48),
                SizedBox(height: 12),
                Text(
                  AppStrings.syncHostInstructions,
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 8),
                Text(AppStrings.syncHostReminder, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (session == null) ...[
          if (hostError != null) ...[
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  hostError,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          FilledButton.icon(
            onPressed: _startingHost ? null : () => unawaited(_startHost()),
            icon: _startingHost
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow),
            label: const Text(AppStrings.syncStart),
          ),
        ] else ...[
          Center(
            child: QrImageView(
              data: session.qrData,
              size: 240,
              backgroundColor: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              AppStrings.syncHostAddressLabel,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          const SizedBox(height: 4),
          for (final ip in session.ips)
            Center(child: Text('$ip:${session.port}')),
          const SizedBox(height: 12),
          Center(
            child: Text(
              AppStrings.syncWaiting,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          if (lastResult != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: Text(
                    _formatSummary(lastResult),
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _onStopHostPressed,
            child: const Text(AppStrings.syncStop),
          ),
        ],
      ],
    );
  }

  Widget _buildJoin() {
    if (!_permissionGranted) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.camera_alt_outlined, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(AppStrings.checkinPermissionTitle),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => unawaited(_requestPermissionAndInitialize()),
              child: const Text(AppStrings.checkinRequestPermission),
            ),
          ],
        ),
      );
    }

    final joinError = _joinError;
    if (joinError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  Text(
                    AppStrings.syncFailed,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(joinError, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _retryJoin,
                    child: const Text(AppStrings.syncTryAgain),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final joinResult = _joinResult;
    if (joinResult != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 48,
                    color: Colors.green,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _formatSummary(joinResult),
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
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
                  AppStrings.syncScanQr,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.buttonLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String description;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(description),
            const SizedBox(height: 12),
            FilledButton(onPressed: onPressed, child: Text(buttonLabel)),
          ],
        ),
      ),
    );
  }
}
