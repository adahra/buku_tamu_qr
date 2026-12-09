import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/models/filter_params.dart';

import 'dart:typed_data';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:hadir/core/constants/app_info.dart';
import 'package:hadir/core/utils/backup_service.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/csv_exporter.dart';
import 'package:hadir/presentation/widgets/pin_verification_dialog.dart';
import 'package:hadir/core/utils/help_utils.dart';

import 'dart:io' show Platform;

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lainnya'), centerTitle: true),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildSectionHeader(context, 'Data'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.file_upload_outlined),
                      title: const Text('Impor CSV'),
                      subtitle: const Text('Impor data tamu dari file CSV'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/csv-import'),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.download_outlined),
                      title: const Text('Ekspor CSV'),
                      subtitle: const Text(
                        'Ekspor semua data tamu ke file CSV',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _exportCsv(context, ref),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.filter_alt_outlined),
                      title: const Text('Ekspor CSV (Filter)'),
                      subtitle: const Text(
                        'Ekspor data tamu sesuai filter aktif',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _exportFilteredCsv(context, ref),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.backup_outlined),
                      title: const Text('Backup Data'),
                      subtitle: const Text('Ekspor semua data ke file JSON'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _backupData(context, ref),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.restore_outlined),
                      title: const Text('Restore Data'),
                      subtitle: const Text('Ganti semua data dari file backup'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _restoreData(context, ref),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionHeader(context, 'Badge'),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('Desain Badge'),
                  subtitle: const Text('Konfigurasi dan cetak badge tamu'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/badge-designer'),
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionHeader(context, 'Berbahaya'),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text(
                    'Kosongkan Semua Data',
                    style: TextStyle(color: Colors.red),
                  ),
                  subtitle: const Text(
                    'Hapus SEMUA data tamu (tidak dapat dibatalkan)',
                    style: TextStyle(color: Colors.red),
                  ),
                  trailing: const Icon(Icons.chevron_right, color: Colors.red),
                  onTap: () => _confirmClearAll(context, ref),
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionHeader(context, 'Keamanan'),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Ubah PIN'),
                  subtitle: const Text('Ubah PIN akses aplikasi'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/pin-change'),
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionHeader(context, 'Bantuan'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.help_outline),
                      title: const Text('FAQ & Bantuan'),
                      subtitle: const Text(
                        'Offline mode, QR format, printer, backup',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/help'),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.feedback_outlined),
                      title: const Text('Kirim Masukan'),
                      subtitle: const Text('Laporkan bug atau saran fitur'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _sendFeedback(context, ref),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }

  Future<void> _exportCsv(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(guestRepositoryProvider);
    final guests = await repo.getAll();
    final csv = exportGuestsToCsv(guests);

    final bytes = Uint8List.fromList(csv.codeUnits);
    await SharePlus.instance.share(
      ShareParams(
        text: 'Data Tamu',
        files: [
          XFile.fromData(
            bytes,
            name:
                'tamu_${DateTime.now().toIso8601String().split('T').first}.csv',
          ),
        ],
      ),
    );
  }

  Future<void> _exportFilteredCsv(BuildContext context, WidgetRef ref) async {
    final params = ref.read(filterParamsProvider);
    final exportParams = FilterParams(
      searchQuery: params.searchQuery,
      kehadiranFilter: params.kehadiranFilter,
      dateRangeStart: params.dateRangeStart,
      dateRangeEnd: params.dateRangeEnd,
      noMejaFilter: params.noMejaFilter,
      sortBy: params.sortBy,
      sortAsc: params.sortAsc,
      limit: null,
      offset: null,
    );
    try {
      final guests = await ref
          .read(guestRepositoryProvider)
          .getFiltered(exportParams);
      final csv = exportGuestsToCsv(guests);
      final bytes = Uint8List.fromList(csv.codeUnits);
      await SharePlus.instance.share(
        ShareParams(
          text: 'Data Tamu (Filter Aktif)',
          files: [
            XFile.fromData(
              bytes,
              name:
                  'tamu_filter_${DateTime.now().toIso8601String().split('T').first}.csv',
            ),
          ],
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final pinOk = await showDialog<bool>(
      context: context,
      builder: (context) => const PinVerificationDialog(),
    );

    if (pinOk == true && context.mounted) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Kosongkan Semua Data?'),
          content: const Text(
            'Tindakan ini akan menghapus SEMUA data tamu dan tidak dapat dibatalkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Hapus Semua'),
            ),
          ],
        ),
      );

      if (confirmed == true && context.mounted) {
        final repo = ref.read(guestRepositoryProvider);
        await repo.deleteAll();
        ref.invalidateGuestLists();

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Semua data tamu telah dihapus')),
          );
        }
      }
    }
  }

  Future<void> _sendFeedback(BuildContext context, WidgetRef ref) async {
    const version = '1.0.0+1';
    final os = Platform.operatingSystem;
    final msg = buildFeedbackMessage(version: version, operatingSystem: os);
    SharePlus.instance.share(ShareParams(text: msg));
  }

  Future<void> _backupData(BuildContext context, WidgetRef ref) async {
    try {
      final repo = ref.read(guestRepositoryProvider);
      final db = ref.read(databaseProvider);
      final guests = await repo.getAllGuestRows();
      final settings = await repo.getAllSettingRows();
      final json = buildBackupJson(
        appVersion: kAppVersion,
        schemaVersion: db.schemaVersion,
        guests: guests,
        settings: settings,
      );
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              utf8.encode(json),
              name: 'backup_hadir_$stamp.json',
              mimeType: 'application/json',
            ),
          ],
          text: 'Backup data Hadir',
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal backup: $e')));
      }
    }
  }

  Future<void> _restoreData(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore Data'),
        content: const Text(
          'Semua data tamu dan pengaturan saat ini akan DIHAPUS lalu diganti isi file backup. Lanjut?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (files.isEmpty) return;
      final file = files.first;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        throw const FormatException('File tidak dapat dibaca');
      }
      final payload = parseBackupJson(utf8.decode(bytes));
      await ref.read(guestRepositoryProvider).restoreFromBackup(payload);
      ref.invalidateGuestLists();
      ref.invalidate(pinProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Restore berhasil: ${payload.guests.length} tamu, ${payload.settings.length} pengaturan',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal restore: $e')));
      }
    }
  }
}
