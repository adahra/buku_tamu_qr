import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:hadir/core/models/badge_config.dart';

/// Mini-preview kartu QR yang meniru tata letak kartu pada Ekspor QR PDF.
class QrCardPreview extends StatelessWidget {
  const QrCardPreview({super.key, required this.config, this.backgroundBytes});

  final BadgeConfig config;
  final Uint8List? backgroundBytes;

  @override
  Widget build(BuildContext context) {
    final opacity = config.backgroundOpacity.clamp(0.0, 1.0);
    final logo = _decode(config.logoBase64);
    final qrSize = 90.0 * config.qrSizePercent;

    return AspectRatio(
      aspectRatio: 265 / 252,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Colors.white),
            if (backgroundBytes != null)
              Opacity(
                opacity: opacity,
                child: Image.memory(
                  backgroundBytes!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: _crossAxisAlignment(config.textAlign),
                children: [
                  if (config.showLogo && logo != null)
                    SizedBox(
                      height: 32,
                      child: Image.memory(logo, fit: BoxFit.contain),
                    ),
                  if (config.showNama)
                    Text(
                      'Nama Tamu',
                      style: Theme.of(context).textTheme.titleSmall,
                      textAlign: config.textAlign,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (config.showInstansi)
                    Text(
                      'Instansi Contoh',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: config.textAlign,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (config.showNoMeja)
                    Text(
                      'Meja: A1',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: config.textAlign,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (config.showQrCode)
                    Expanded(
                      child: Align(
                        alignment: Alignment(
                          (config.qrHorizontalPercent - 0.5) * 2,
                          (config.qrVerticalPercent - 0.5) * 2,
                        ),
                        child: Container(
                          color: Colors.white,
                          padding: const EdgeInsets.all(2),
                          child: QrImageView(
                            data: '{"id":"preview"}',
                            size: qrSize,
                            backgroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade400, width: 0.8),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static CrossAxisAlignment _crossAxisAlignment(TextAlign align) =>
      switch (align) {
        TextAlign.left => CrossAxisAlignment.start,
        TextAlign.right => CrossAxisAlignment.end,
        _ => CrossAxisAlignment.center,
      };

  static Uint8List? _decode(String? encoded) {
    if (encoded == null || encoded.isEmpty) return null;
    try {
      final bytes = base64Decode(encoded);
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }
}

/// Membuka dialog mini-preview kartu QR.
Future<void> showQrCardPreview(
  BuildContext context, {
  required BadgeConfig config,
  Uint8List? backgroundBytes,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Preview Kartu QR'),
      content: QrCardPreview(config: config, backgroundBytes: backgroundBytes),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Tutup'),
        ),
      ],
    ),
  );
}
