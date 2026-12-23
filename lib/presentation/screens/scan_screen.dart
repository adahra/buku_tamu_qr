import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:hadir/domain/models/qr_payload.dart';

typedef PermissionRequester = Future<PermissionStatus> Function();
typedef CameraControllerFactory = MobileScannerController Function();

class ScanScreen extends StatefulWidget {
  const ScanScreen({
    super.key,
    this.permissionRequester,
    this.controllerFactory,
  });

  final PermissionRequester? permissionRequester;
  final CameraControllerFactory? controllerFactory;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  MobileScannerController? controller;
  bool _isProcessing = false;
  bool _permissionGranted = false;
  bool _torchOn = false;
  double _zoom = 1.0;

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
    // Request camera permission (Android 6+)
    final requester = widget.permissionRequester ?? Permission.camera.request;
    final status = await requester();
    if (!mounted) return;
    _permissionGranted = status.isGranted;
    if (!_permissionGranted) {
      _showError('Izin kamera diperlukan untuk scan QR');
      return;
    }
    // Initialize camera controller with autoStart=true (default)
    // MobileScanner widget will manage start/stop
    controller =
        widget.controllerFactory?.call() ??
        MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
    // Seed the zoom slider with the controller's current zoom scale.
    _zoom = (controller?.value.zoomScale ?? 1.0).clamp(0.0, 1.0);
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

  void _setZoom(double v) {
    controller?.setZoomScale(v);
    if (mounted) setState(() => _zoom = v.clamp(0.0, 1.0));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller?.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) async {
    debugPrint('onDetect called: ${capture.barcodes.length} barcodes');
    if (_isProcessing) return;

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final String? rawValue = barcodes.first.rawValue;
    debugPrint('Barcode rawValue: $rawValue');
    if (rawValue == null || rawValue.isEmpty) return;

    _isProcessing = true;

    try {
      final payload = QrPayload.fromJson(rawValue);

      if (!payload.isValid) {
        _showError('QR tidak valid: ID kosong');
        return;
      }

      if (!mounted) return;
      await controller?.stop();
      if (!mounted) return;
      await context.push('/form', extra: {'qrPayload': payload});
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
          title: const Text('Scan QR Code'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => context.pop(),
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
      appBar: AppBar(
        title: const Text('Scan QR Code'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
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
              _ScanOverlay(scanRect: scanRect),
              Positioned(
                left: 24,
                right: 24,
                bottom: 24,
                child: Slider(
                  value: _zoom,
                  onChanged: _setZoom,
                  activeColor: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ScanOverlay extends StatelessWidget {
  const _ScanOverlay({required this.scanRect});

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
        Positioned(
          left: 0,
          right: 0,
          bottom: 80,
          child: Center(
            child: Text(
              'Arahkan QR code ke area scanning',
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

    final path = Path();
    final offset = cornerThickness / 2;

    path.moveTo(radius + offset, offset);
    path.lineTo(cornerLength, offset);
    path.moveTo(offset, radius + offset);
    path.lineTo(offset, cornerLength);

    path.moveTo(size.width - radius - offset, offset);
    path.lineTo(size.width - cornerLength, offset);
    path.moveTo(size.width - offset, radius + offset);
    path.lineTo(size.width - offset, cornerLength);

    path.moveTo(radius + offset, size.height - offset);
    path.lineTo(cornerLength, size.height - offset);
    path.moveTo(offset, size.height - radius - offset);
    path.lineTo(offset, size.height - cornerLength);

    path.moveTo(size.width - radius - offset, size.height - offset);
    path.lineTo(size.width - cornerLength, size.height - offset);
    path.moveTo(size.width - offset, size.height - radius - offset);
    path.lineTo(size.width - offset, size.height - cornerLength);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
