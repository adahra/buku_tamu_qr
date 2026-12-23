import 'package:material_ui/material_ui.dart';

class ImportFormatCard extends StatelessWidget {
  const ImportFormatCard({super.key, required this.onDownloadTemplate});

  final VoidCallback onDownloadTemplate;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Format CSV',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text('Header wajib: id, nama'),
            const Text('Header opsional: instansi, noMeja, kehadiran'),
            const Text('Nilai kehadiran: Ya/Tidak (case-insensitive)'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onDownloadTemplate,
              icon: const Icon(Icons.file_download),
              label: const Text('Download Template CSV'),
            ),
          ],
        ),
      ),
    );
  }
}
