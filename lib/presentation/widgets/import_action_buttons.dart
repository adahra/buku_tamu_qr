import 'package:material_ui/material_ui.dart';

class ImportActionButtons extends StatelessWidget {
  const ImportActionButtons({
    super.key,
    required this.onPickCsv,
    required this.onDownloadTemplate,
  });

  final VoidCallback onPickCsv;
  final VoidCallback onDownloadTemplate;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FilledButton.icon(
          onPressed: onPickCsv,
          icon: const Icon(Icons.upload_file),
          label: const Text('Pilih File CSV'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onDownloadTemplate,
          icon: const Icon(Icons.file_download),
          label: const Text('Download Template CSV'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      ],
    );
  }
}
