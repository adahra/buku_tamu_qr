import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:hadir/domain/models/qr_payload.dart';

class QrPreviewDialog extends StatelessWidget {
  final QrPayload payload;

  const QrPreviewDialog({super.key, required this.payload});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(payload.nama ?? 'QR Tamu'),
      content: SizedBox(
        width: 260,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 220,
              height: 220,
              child: QrImageView(
                data: payload.toQrString(),
                version: QrVersions.auto,
                size: 220,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'ID: ${payload.id}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (payload.instansi != null && payload.instansi!.isNotEmpty)
              Text('Instansi: ${payload.instansi}'),
            if (payload.noMeja != null && payload.noMeja!.isNotEmpty)
              Text('No. Meja: ${payload.noMeja}'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Tutup'),
        ),
      ],
    );
  }
}
