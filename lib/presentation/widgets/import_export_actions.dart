import 'package:material_ui/material_ui.dart';

class ImportExportActions extends StatelessWidget {
  const ImportExportActions({
    super.key,
    required this.payloadCount,
    required this.isExporting,
    required this.onGenerateAllQr,
    required this.onExportPdf,
  });

  final int payloadCount;
  final bool isExporting;
  final VoidCallback onGenerateAllQr;
  final VoidCallback onExportPdf;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        OutlinedButton.icon(
          onPressed: onGenerateAllQr,
          icon: const Icon(Icons.qr_code_2),
          label: Text('Generate Semua QR ($payloadCount)'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: isExporting ? null : onExportPdf,
          icon: isExporting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.picture_as_pdf),
          label: Text(isExporting ? 'Membuat PDF...' : 'Simpan PDF QR'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
          ),
        ),
      ],
    );
  }
}
