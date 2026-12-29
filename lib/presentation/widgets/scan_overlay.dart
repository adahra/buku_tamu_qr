import 'package:material_ui/material_ui.dart';

/// Overlay pemindaian QR: area scan berlapis dengan kotak sudut dan bayangan
/// gelap di sekitarnya. Digunakan oleh layar scan, kiosk, check-in cepat,
/// dan sinkronisasi gabung agar petunjuk area scan konsisten.
class ScanOverlay extends StatelessWidget {
  const ScanOverlay({super.key, required this.scanRect, this.color});

  final Rect scanRect;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final left = scanRect.left;
    final top = scanRect.top;
    final scanAreaSize = scanRect.width;
    final scanAreaHeight = scanRect.height;
    final paintColor = color ?? Theme.of(context).colorScheme.primary;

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
              color: paintColor,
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

    canvas.drawRRect(rrect, paint);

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
