import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/badge_background.dart';
import 'package:hadir/core/utils/badge_pdf_exporter.dart';
import 'package:hadir/core/utils/qr_pdf_exporter.dart';
import 'package:hadir/core/models/badge_config.dart';

class BadgeExportActions extends ConsumerWidget {
  final BadgeConfig config;
  final Uint8List? logoBytes;
  final bool isExporting;
  final VoidCallback onExportPdf;
  final VoidCallback onExportQrPdf;

  const BadgeExportActions({
    super.key,
    required this.config,
    required this.logoBytes,
    required this.isExporting,
    required this.onExportPdf,
    required this.onExportQrPdf,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.qr_code_2),
          onPressed: isExporting ? null : onExportQrPdf,
          tooltip: 'Ekspor QR PDF',
        ),
        IconButton(
          icon: const Icon(Icons.picture_as_pdf),
          onPressed: isExporting ? null : onExportPdf,
          tooltip: 'Ekspor PDF Badge',
        ),
      ],
    );
  }

  static Future<void> exportBadgePdf({
    required BuildContext context,
    required WidgetRef ref,
    required BadgeConfig config,
    required Uint8List? logoBytes,
    required VoidCallback showProgress,
    required VoidCallback hideProgress,
  }) async {
    showProgress();
    try {
      final repo = ref.read(guestRepositoryProvider);
      final guests = await repo.getAll();

      if (guests.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tidak ada tamu untuk dicetak')),
          );
        }
        return;
      }

      final backgroundBytes = await resolveBackgroundBytes(config);

      final pdfBytes = await BadgePdfExporter.generate(
        guests: guests,
        config: config,
        logoBytes: logoBytes,
        backgroundBytes: backgroundBytes,
      );

      final fileName =
          'badges_${config.eventName.replaceAll(' ', '_')}_${DateTime.now().toIso8601String().split('T').first}.pdf';

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              pdfBytes,
              name: fileName,
              mimeType: 'application/pdf',
            ),
          ],
          text: 'Badge PDF untuk ${config.eventName}',
        ),
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF diekspor: ${guests.length} badge')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal ekspor PDF: $e')));
      }
    } finally {
      hideProgress();
    }
  }

  static Future<void> exportQrPdf({
    required BuildContext context,
    required WidgetRef ref,
    required BadgeConfig config,
    required Uint8List? logoBytes,
    required VoidCallback showProgress,
    required VoidCallback hideProgress,
  }) async {
    showProgress();
    try {
      final repo = ref.read(guestRepositoryProvider);
      final guests = await repo.getAll();

      if (guests.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tidak ada tamu untuk dicetak')),
          );
        }
        return;
      }

      final qrPayloads = guests.map((g) => g.toQrPayload()).toList();

      final backgroundBytes = await resolveBackgroundBytes(config);

      final pdfBytes = await buildQrPdf(
        qrPayloads,
        config: config,
        logoBytes: logoBytes,
        backgroundBytes: backgroundBytes,
      );

      final fileName =
          'qr_${config.eventName.replaceAll(' ', '_')}_${DateTime.now().toIso8601String().split('T').first}.pdf';

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              pdfBytes,
              name: fileName,
              mimeType: 'application/pdf',
            ),
          ],
          text: 'QR Code Tamu untuk ${config.eventName}',
        ),
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('QR PDF diekspor: ${guests.length} kode')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal ekspor QR PDF: $e')));
      }
    } finally {
      hideProgress();
    }
  }
}
