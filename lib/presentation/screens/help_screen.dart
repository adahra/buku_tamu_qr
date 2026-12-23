import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'dart:io' show Platform;

import 'package:hadir/core/constants/app_info.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/utils/help_utils.dart';

class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const version = kAppVersion;

    return Scaffold(
      appBar: AppBar(title: const Text('Bantuan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSection(context, 'Fitur Offline'),
            _buildFaqItem(
              context,
              'QR Code format',
              'QR berisi JSON {id, nama?, instansi?, noMeja?, kehadiran?}. Scan langsung mendefinisikan form tamu. Tidak butuh koneksi internet.',
            ),
            _buildFaqItem(
              context,
              'Cetak Badge',
              'Gunakan menu Desain Badge → Cetak. QR di-render sebagai raster scannable 200dpi pada thermal printer ESC/POS 58mm/80mm.',
            ),
            _buildFaqItem(
              context,
              'Backup & Restore',
              'Data disimpan lokal SQLite. Belum ada fitur auto-backup. Untuk mengamankan data, hubungi support@hadir.id.',
            ),
            _buildFaqItem(
              context,
              'Printer Bluetooth',
              'Koneksi via Bluetooth ke printer ESC/POS (Sunmi V2, Epson TM-m30). Aplikasi scan → desain badge → cetak langsung.',
            ),
            const SizedBox(height: 24),

            _buildSection(context, 'Aplikasi'),
            _buildFaqItem(
              context,
              'Versi aplikasi',
              '${AppStrings.helpVersion}: $version. Lihat update di Play Store.',
            ),
            _buildFaqItem(
              context,
              'Changelog',
              'Lihat riwayat perubahan di GitHub Releases.',
              onTap: () => SharePlus.instance.share(
                ShareParams(
                  text: 'https://github.com/adahra/buku_tamu_qr/releases',
                ),
              ),
            ),
            const SizedBox(height: 24),

            _buildSection(context, 'Kontak'),
            _buildFaqItem(
              context,
              'Kirim Masukan',
              'Kirim masukan ke tim Hadir.',
              onTap: () {
                final msg = buildFeedbackMessage(
                  version: version,
                  operatingSystem: Platform.isAndroid ? 'Android' : 'iOS',
                );
                SharePlus.instance.share(ShareParams(text: msg));
              },
            ),
            _buildFaqItem(context, 'Email Support', 'support@hadir.id'),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }

  Widget _buildFaqItem(
    BuildContext context,
    String title,
    String body, {
    String? url,
    VoidCallback? onTap,
  }) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Theme.of(context).colorScheme.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: 0.7),
                ),
              ),
              if (url != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Lihat di: $url',
                  style: TextStyle(
                    fontSize: 10,
                    color: Theme.of(context).colorScheme.primary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
