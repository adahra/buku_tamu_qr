import 'package:material_ui/material_ui.dart';
import 'package:hadir/domain/models/qr_payload.dart';

class CsvImportDialog extends StatelessWidget {
  final List<QrPayload> parsedPayloads;
  final int duplicateCount;
  final List<String> errors;

  const CsvImportDialog({
    super.key,
    required this.parsedPayloads,
    required this.duplicateCount,
    required this.errors,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Konfirmasi Import'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${parsedPayloads.length} tamu siap disimpan.'),
            if (duplicateCount > 0)
              Text(
                '$duplicateCount duplikat dilewati.',
                style: const TextStyle(color: Colors.orange),
              ),
            if (errors.isNotEmpty)
              Text(
                '${errors.length} baris bermasalah dilewati.',
                style: const TextStyle(color: Colors.red),
              ),
            const Divider(),
            const Text(
              '5 baris pertama:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            ...parsedPayloads
                .take(5)
                .map(
                  (p) => Text(
                    '• ${p.nama ?? "-"} (${p.idUnik ?? p.id})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
