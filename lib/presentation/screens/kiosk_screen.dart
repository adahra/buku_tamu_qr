import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:hadir/domain/models/qr_payload.dart';

typedef PermissionRequester = Future<PermissionStatus> Function();
typedef CameraControllerFactory = MobileScannerController Function();

class KioskScreen extends StatefulWidget {
  const KioskScreen({
    super.key,
    this.permissionRequester,
    this.controllerFactory,
  });

  final PermissionRequester? permissionRequester;
  final CameraControllerFactory? controllerFactory;

  @override
  State<KioskScreen> createState() => _KioskScreenState();
}

class _KioskScreenState extends State<KioskScreen> with WidgetsBindingObserver {
  MobileScannerController? controller;
  bool _isProcessing = false;
  bool _permissionGranted = false;
  bool _torchOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _requestPermissionAndInitialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        controller?.stop();
        break;
      case AppLifecycleState.resumed:
        controller?.start();
      default:
        break;
    }
  }

  Future<void> _requestPermissionAndInitialize() async {
    final requester = widget.permissionRequester ?? Permission.camera.request;
    final status = await requester();
    if (!mounted) return;
    _permissionGranted = status.isGranted;
    if (!_permissionGranted) {
      _showError('Izin kamera diperlukan untuk scan QR');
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller?.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) async {
    if (_isProcessing) return;

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final String? rawValue = barcodes.first.rawValue;
    if (rawValue == null || rawValue.isEmpty) {
      HapticFeedback.lightImpact();
      SystemSound.play(SystemSoundType.click);
      _showError('QR tidak valid');
      return;
    }

    _isProcessing = true;

    try {
      final payload = QrPayload.fromJson(rawValue);

      if (!payload.isValid) {
        _showError('QR tidak valid: ID kosong');
        return;
      }

      await controller?.stop();
      HapticFeedback.mediumImpact();
      SystemSound.play(SystemSoundType.click);
      if (!mounted) return;
      await context.push(
        '/form',
        extra: {'qrPayload': payload, 'kioskMode': true},
      );
      if (!mounted) return;
      await controller?.start();
    } catch (e) {
      _showError('QR tidak valid: Format JSON salah');
    } finally {
      _isProcessing = false;
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_permissionGranted) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Mode Kiosk'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => context.go('/'),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.camera_alt_outlined,
                size: 64,
                color: Colors.grey,
              ),
              const SizedBox(height: 16),
              const Text('Izin kamera diperlukan'),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _requestPermissionAndInitialize,
                child: const Text('Minta Izin Kamera'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Mode Kiosk'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.go('/'),
        ),
        actions: [
          IconButton(
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
            tooltip: _torchOn ? 'Matikan flash' : 'Nyalakan flash',
            onPressed: _toggleTorch,
          ),
          IconButton(
            icon: const Icon(Icons.cameraswitch),
            tooltip: 'Ganti kamera',
            onPressed: _switchCamera,
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          if (size.width <= 0 || size.height <= 0) {
            return const SizedBox.shrink();
          }
          final scanAreaSize = size.width * 0.7;
          final left = (size.width - scanAreaSize) / 2;
          final top = (size.height - scanAreaSize) / 2;
          final scanRect = Rect.fromLTWH(left, top, scanAreaSize, scanAreaSize);

          return Stack(
            children: [
              MobileScanner(
                controller: controller!,
                onDetect: _onDetect,
                scanWindow: scanRect,
              ),
              _KioskOverlay(scanRect: scanRect),
              Positioned(
                left: 24,
                right: 24,
                bottom: 24,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Arahkan QR ke dalam kotak untuk check-in otomatis',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KioskOverlay extends StatelessWidget {
  const _KioskOverlay({required this.scanRect});

  final Rect scanRect;

  @override
  Widget build(BuildContext context) {
    final left = scanRect.left;
    final top = scanRect.top;
    final scanAreaSize = scanRect.width;
    final scanAreaHeight = scanRect.height;

    return Stack(
      children: [
        ColorFiltered(
          colorFilter: ColorFilter.mode(
            Colors.black.withValues(alpha: 0.5),
            BlendMode.srcOut,
          ),
          child: Stack(
            children: [
              Container(
                decoration: const BoxDecoration(
                  color: Colors.black,
                  backgroundBlendMode: BlendMode.dstOut,
                ),
              ),
              Positioned(
                left: left,
                top: top,
                width: scanAreaSize,
                height: scanAreaHeight,
                child: Container(),
              ),
            ],
          ),
        ),
        Positioned(
          left: left,
          top: top,
          width: scanAreaSize,
          height: scanAreaHeight,
          child: CustomPaint(
            painter: _CornerPainter(
              color: Theme.of(context).colorScheme.primary,
              cornerLength: 30,
              cornerThickness: 4,
            ),
          ),
        ),
      ],
    );
  }
}

class _CornerPainter extends CustomPainter {
  final Color color;
  final double cornerLength;
  final double cornerThickness;

  const _CornerPainter({
    required this.color,
    this.cornerLength = 30,
    this.cornerThickness = 4,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = cornerThickness
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const radius = 16.0;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      const Radius.circular(radius),
    );

    canvas.drawRRect(rrect, paint..style = PaintingStyle.stroke);

    final cornerPaint = Paint()
      ..color = color
      ..strokeWidth = cornerThickness
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();

    path.moveTo(0, cornerLength);
    path.lineTo(0, radius);
    path.quadraticBezierTo(0, 0, radius, 0);
    path.lineTo(cornerLength, 0);
    canvas.drawPath(path, cornerPaint);

    path.moveTo(size.width - cornerLength, 0);
    path.lineTo(size.width - radius, 0);
    path.quadraticBezierTo(size.width, 0, size.width, radius);
    path.lineTo(size.width, cornerLength);
    canvas.drawPath(path, cornerPaint);

    path.moveTo(size.width, size.height - cornerLength);
    path.lineTo(size.width, size.height - radius);
    path.quadraticBezierTo(
      size.width,
      size.height,
      size.width - radius,
      size.height,
    );
    path.lineTo(size.width - cornerLength, size.height);
    canvas.drawPath(path, cornerPaint);

    path.moveTo(cornerLength, size.height);
    path.lineTo(radius, size.height);
    path.quadraticBezierTo(0, size.height, 0, size.height - radius);
    path.lineTo(0, size.height - cornerLength);
    canvas.drawPath(path, cornerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
