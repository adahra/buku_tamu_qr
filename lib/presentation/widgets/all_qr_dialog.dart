import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:hadir/domain/models/qr_payload.dart';

class AllQrDialog extends StatefulWidget {
  final List<QrPayload> payloads;
  final VoidCallback onExportPdf;

  const AllQrDialog({
    super.key,
    required this.payloads,
    required this.onExportPdf,
  });

  @override
  State<AllQrDialog> createState() => _AllQrDialogState();
}

class _AllQrDialogState extends State<AllQrDialog> {
  final bool _isExporting = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Semua QR Code (${widget.payloads.length})'),
      content: SizedBox(
        width: double.maxFinite,
        height: 420,
        child: ListView.separated(
          itemCount: widget.payloads.length,
          separatorBuilder: (_, _) => const Divider(height: 24),
          itemBuilder: (context, index) {
            final p = widget.payloads[index];
            return Column(
              children: [
                Text(
                  '${index + 1}. ${p.nama ?? '-'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                if (p.instansi != null && p.instansi!.isNotEmpty)
                  Text(p.instansi!, style: const TextStyle(fontSize: 13)),
                if (p.noMeja != null && p.noMeja!.isNotEmpty)
                  Text(
                    'Meja: ${p.noMeja}',
                    style: const TextStyle(fontSize: 13),
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: 160,
                  height: 160,
                  child: QrImageView(
                    data: p.toQrString(),
                    version: QrVersions.auto,
                    size: 160,
                    backgroundColor: Colors.white,
                  ),
                ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Tutup'),
        ),
        FilledButton.icon(
          onPressed: _isExporting ? null : widget.onExportPdf,
          icon: _isExporting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.picture_as_pdf),
          label: Text(_isExporting ? 'Membuat PDF...' : 'Simpan PDF'),
        ),
      ],
    );
  }
}
