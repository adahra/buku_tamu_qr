import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/domain/models/guest.dart';

/// Bottom sheet yang menampilkan daftar tamu Hadir dan Tidak Hadir untuk satu
/// instansi.
class InstansiDetailSheet extends ConsumerWidget {
  const InstansiDetailSheet({super.key, required this.instansi});

  final String instansi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guestsAsync = ref.watch(instansiGuestsProvider(instansi));

    return SafeArea(
      child: guestsAsync.when(
        data: (guests) {
          final hadir = guests.where((g) => g.kehadiran == true).toList();
          final tidak = guests.where((g) => g.kehadiran != true).toList();
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  instansi,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                _Section(
                  title: 'Hadir (${hadir.length})',
                  guests: hadir,
                  emptyText: 'Belum ada yang hadir',
                ),
                const SizedBox(height: 16),
                _Section(
                  title: 'Tidak Hadir (${tidak.length})',
                  guests: tidak,
                  emptyText: 'Semua sudah hadir',
                ),
              ],
            ),
          );
        },
        loading: () => const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Gagal memuat tamu: $err'),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.guests,
    required this.emptyText,
  });

  final String title;
  final List<GuestModel> guests;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        if (guests.isEmpty)
          Text(
            emptyText,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          )
        else
          for (final g in guests)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(g.nama)),
                  if (g.noMeja != null && g.noMeja!.trim().isNotEmpty)
                    Text(
                      'Meja ${g.noMeja}',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
      ],
    );
  }
}
