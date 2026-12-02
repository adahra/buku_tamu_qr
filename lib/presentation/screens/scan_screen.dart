import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:hadir/domain/models/qr_payload.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  MobileScannerController? controller;
  bool _isProcessing = false;
  bool _permissionGranted = false;

  @override
  void initState() {
    super.initState();
    _requestPermissionAndInitialize();
  }

  Future<void> _requestPermissionAndInitialize() async {
    // Request camera permission (Android 6+)
    final status = await Permission.camera.request();
    if (!mounted) return;
    _permissionGranted = status.isGranted;
    if (!_permissionGranted) {
      _showError('Izin kamera diperlukan untuk scan QR');
      return;
    }
    // Initialize camera controller with autoStart=true (default)
    // MobileScanner widget will manage start/stop
    controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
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
      if (mounted) {
        await controller?.start();
      }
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
      ),
      body: Stack(
        children: [
          MobileScanner(controller: controller!, onDetect: _onDetect),
          _ScanOverlay(),
        ],
      ),
    );
  }
}

class _ScanOverlay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final scanAreaSize = size.width * 0.7;
    final left = (size.width - scanAreaSize) / 2;
    final top = (size.height - scanAreaSize) / 2;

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
                height: scanAreaSize,
                child: Container(),
              ),
            ],
          ),
        ),
        Positioned(
          left: left,
          top: top,
          width: scanAreaSize,
          height: scanAreaSize,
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

    final radius = 16.0;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(radius),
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
