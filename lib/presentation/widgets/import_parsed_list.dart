import 'package:material_ui/material_ui.dart';
import 'package:hadir/domain/models/qr_payload.dart';

class ImportParsedList extends StatelessWidget {
  const ImportParsedList({
    super.key,
    required this.payloads,
    required this.onViewQr,
  });

  final List<QrPayload> payloads;
  final void Function(QrPayload) onViewQr;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Data Ditemukan (${payloads.length})',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 300,
          child: ListView.separated(
            itemCount: payloads.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final p = payloads[index];
              return ListTile(
                dense: true,
                leading: CircleAvatar(child: Text('${index + 1}')),
                title: Text(p.nama ?? '-'),
                subtitle: Text(
                  'ID: ${p.id}${p.instansi != null ? ' • ${p.instansi}' : ''}${p.noMeja != null ? ' • Meja ${p.noMeja}' : ''}${p.kehadiran != null ? ' • ${p.kehadiran! ? "Ya" : "Tidak"}' : ''}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.qr_code),
                  tooltip: 'Generate QR',
                  onPressed: () => onViewQr(p),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
