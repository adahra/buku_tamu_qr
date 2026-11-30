import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:registrasi_tamu/core/providers.dart';
import 'package:registrasi_tamu/core/utils/csv_exporter.dart';
import 'package:registrasi_tamu/presentation/widgets/guest_tile.dart';
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _exportCsv(BuildContext context, WidgetRef ref) async {
    try {
      final guests = await ref.read(guestRepositoryProvider).getAll();
      if (!context.mounted) return;
      if (guests.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Belum ada data tamu untuk diekspor')),
        );
        return;
      }

      final csvString = exportGuestsToCsv(guests);
      final bytes = utf8.encode(csvString);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, name: 'daftar_tamu.csv', mimeType: 'text/csv')],
          text: 'Ekspor Daftar Tamu',
        ),
      );
    } catch (e) {
      debugPrint('Error exporting CSV: $e');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengekspor CSV: $e')),
      );
    }
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kosongkan Daftar Tamu?'),
        content: const Text(
          'Semua data tamu yang tersimpan akan dihapus permanen. Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const Text('Hapus Semua'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(guestRepositoryProvider).deleteAll();
      ref.invalidate(guestListProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Daftar tamu berhasil dikosongkan')),
      );
    } catch (e) {
      debugPrint('Error clearing guests: $e');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengosongkan daftar tamu: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guestsAsync = ref.watch(guestListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Tamu'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download),
            onPressed: () => _exportCsv(context, ref),
            tooltip: 'Export CSV',
          ),
          IconButton(
            icon: const Icon(Icons.file_upload),
            onPressed: () => context.push('/csv-import'),
            tooltip: 'Import CSV',
          ),
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            onPressed: () => _confirmClearAll(context, ref),
            tooltip: 'Kosongkan Daftar Tamu',
          ),
        ],
      ),
      body: guestsAsync.when(
        data: (guests) {
          if (guests.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.people_outline, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('Belum ada tamu terdaftar', style: TextStyle(fontSize: 16, color: Colors.grey)),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: guests.length,
            itemBuilder: (context, index) {
              final guest = guests[index];
              return Dismissible(
                key: ValueKey(guest.id),
                direction: DismissDirection.startToEnd,
                background: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.error,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Icon(
                    Icons.delete,
                    color: Theme.of(context).colorScheme.onError,
                  ),
                ),
                confirmDismiss: (_) async {
                  return showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Hapus Tamu?'),
                      content: Text('Hapus "${guest.nama}" dari daftar tamu?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Batal'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          style: FilledButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.error,
                            foregroundColor: Theme.of(context).colorScheme.onError,
                          ),
                          child: const Text('Hapus'),
                        ),
                      ],
                    ),
                  );
                },
                onDismissed: (_) async {
                  try {
                    await ref.read(guestRepositoryProvider).deleteById(guest.id);
                    ref.invalidate(guestListProvider);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('"${guest.nama}" dihapus')),
                    );
                  } catch (e) {
                    debugPrint('Error deleting guest: $e');
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Gagal menghapus tamu: $e')),
                    );
                  }
                },
                child: GuestTile(guest: guest),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text('Error: $err', textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/scan'),
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Scan QR'),
      ),
    );
  }
}