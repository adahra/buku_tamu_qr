import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/utils/csv_exporter.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/utils/stats_pdf_exporter.dart';
import 'package:hadir/presentation/widgets/instansi_detail_sheet.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(statsProvider);
    final instansiStatsAsync = ref.watch(statsByInstansiProvider);
    final hourlyCountsAsync = ref.watch(hourlyScanCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistik Kehadiran'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Ekspor Statistik CSV',
            onPressed: () => _exportStatsCsv(context, ref),
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Ekspor Laporan PDF',
            onPressed: () => _exportStatsPdf(context, ref),
          ),
        ],
      ),
      body: statsAsync.when(
        data: (stats) => _buildStatsContent(
          context,
          stats,
          instansiStatsAsync,
          hourlyCountsAsync,
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 16),
              Text('Gagal memuat statistik: $err'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  ref.invalidate(statsProvider);
                  ref.invalidate(hourlyScanCountProvider);
                },
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<_ReportMeta?> _showReportMetaDialog(BuildContext context) {
    return showDialog<_ReportMeta>(
      context: context,
      builder: (_) => const _ReportMetaDialog(),
    );
  }

  Future<void> _exportStatsCsv(BuildContext context, WidgetRef ref) async {
    try {
      final meta = await _showReportMetaDialog(context);
      if (meta == null || !context.mounted) return;
      final instansiStats = await ref.read(statsByInstansiProvider.future);
      final stats = await ref.read(statsProvider.future);
      final hourlyCounts = await ref.read(hourlyScanCountProvider.future);
      final guests = await ref.read(guestListProvider.future);
      if (!context.mounted) return;
      if (guests.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Belum ada data tamu')));
        return;
      }
      final csv = exportFinalReportCsv(
        eventName: meta.eventName,
        eventDate: meta.eventDate,
        eventLocation: meta.eventLocation,
        stats: stats,
        instansiStats: instansiStats,
        hourlyCounts: hourlyCounts,
        guests: guests,
      );
      final bytes = Uint8List.fromList(csv.codeUnits);
      await SharePlus.instance.share(
        ShareParams(
          text: 'Laporan Kehadiran - ${meta.eventName}',
          files: [
            XFile.fromData(
              bytes,
              name:
                  'laporan_${_slug(meta.eventName)}_${DateTime.now().toIso8601String().split('T').first}.csv',
            ),
          ],
        ),
      );
    } catch (e) {
      debugPrint('Export CSV error: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal ekspor CSV: $e')));
      }
    }
  }

  Future<void> _exportStatsPdf(BuildContext context, WidgetRef ref) async {
    try {
      final meta = await _showReportMetaDialog(context);
      if (meta == null || !context.mounted) return;
      final instansiStats = await ref.read(statsByInstansiProvider.future);
      final stats = await ref.read(statsProvider.future);
      final hourlyCounts = await ref.read(hourlyScanCountProvider.future);
      final guests = await ref.read(guestListProvider.future);
      if (!context.mounted) return;
      if (guests.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Belum ada data tamu')));
        return;
      }
      final bytes = await buildFinalReportPdf(
        eventName: meta.eventName,
        eventDate: meta.eventDate,
        eventLocation: meta.eventLocation,
        stats: stats,
        instansiStats: instansiStats,
        hourlyCounts: hourlyCounts,
        guests: guests,
      );
      await SharePlus.instance.share(
        ShareParams(
          text: 'Laporan Kehadiran - ${meta.eventName}',
          files: [
            XFile.fromData(
              bytes,
              name:
                  'laporan_${_slug(meta.eventName)}_${DateTime.now().toIso8601String().split('T').first}.pdf',
            ),
          ],
        ),
      );
    } catch (e) {
      debugPrint('Export PDF error: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal ekspor PDF: $e')));
      }
    }
  }

  String _slug(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');

  Widget _buildStatsContent(
    BuildContext context,
    ({
      int total,
      int hadir,
      int tidak,
      double rate,
      int? peakHour,
      int todayCount,
      int thisWeekCount,
      int uniqueInstansiCount,
    })
    stats,
    AsyncValue<Map<String, ({int total, int hadir, int tidak, double rate})>>
    instansiStatsAsync,
    AsyncValue<Map<int, int>> hourlyCountsAsync,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxContentWidth),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Summary cards
              _buildSummaryCards(context, stats),
              const SizedBox(height: 12),
              _buildAdditionalStatsCards(context, stats),
              const SizedBox(height: 24),

              // Hourly timeline
              hourlyCountsAsync.when(
                data: (hourCounts) =>
                    _buildHourlyTimelineCard(context, hourCounts),
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              ),

              // Attendance rate
              _buildRateCard(context, stats),
              const SizedBox(height: 24),

              // Peak hour
              if (stats.peakHour != null) ...[
                _buildPeakHourCard(context, stats),
                const SizedBox(height: 24),
              ],

              // Details
              _buildDetailsCard(context, stats),
              const SizedBox(height: 24),

              // Instansi breakdown
              _buildInstansiBreakdown(context, instansiStatsAsync),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCards(
    BuildContext context,
    ({
      int total,
      int hadir,
      int tidak,
      double rate,
      int? peakHour,
      int todayCount,
      int thisWeekCount,
      int uniqueInstansiCount,
    })
    stats,
  ) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            label: 'Total Tamu',
            value: stats.total.toString(),
            icon: Icons.people,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Hadir',
            value: stats.hadir.toString(),
            icon: Icons.check_circle,
            color: Colors.green,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Tidak Hadir',
            value: stats.tidak.toString(),
            icon: Icons.cancel,
            color: Colors.red,
          ),
        ),
      ],
    );
  }

  Widget _buildAdditionalStatsCards(
    BuildContext context,
    ({
      int total,
      int hadir,
      int tidak,
      double rate,
      int? peakHour,
      int todayCount,
      int thisWeekCount,
      int uniqueInstansiCount,
    })
    stats,
  ) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            label: 'Hari Ini',
            value: stats.todayCount.toString(),
            icon: Icons.today,
            color: Colors.blue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Minggu Ini',
            value: stats.thisWeekCount.toString(),
            icon: Icons.date_range,
            color: Colors.teal,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Instansi',
            value: stats.uniqueInstansiCount.toString(),
            icon: Icons.business,
            color: Colors.indigo,
          ),
        ),
      ],
    );
  }

  /// Card showing per-hour scan counts (0-23) sorted by hour.
  Widget _buildHourlyTimelineCard(
    BuildContext context,
    Map<int, int> hourCounts,
  ) {
    if (hourCounts.isEmpty) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;
    final maxCount = hourCounts.values.fold<int>(0, (a, b) => a > b ? a : b);
    final hours = hourCounts.keys.toList()..sort();
    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.schedule, color: colorScheme.primary, size: 24),
                const SizedBox(width: 8),
                Text(
                  'Timeline Kedatangan per Jam',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...hours.map((hour) {
              final count = hourCounts[hour] ?? 0;
              final frac = maxCount > 0 ? count / maxCount : 0.0;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${hour.toString().padLeft(2, '0')}:00',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: frac,
                          minHeight: 10,
                          backgroundColor: colorScheme.surfaceContainer,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 28,
                      child: Text(
                        '$count',
                        textAlign: TextAlign.right,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 4),
            Text(
              'Total scan tercatat: ${hourCounts.values.fold<int>(0, (a, b) => a + b)}',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRateCard(
    BuildContext context,
    ({
      int total,
      int hadir,
      int tidak,
      double rate,
      int? peakHour,
      int todayCount,
      int thisWeekCount,
      int uniqueInstansiCount,
    })
    stats,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.trending_up, color: colorScheme.primary, size: 24),
                const SizedBox(width: 8),
                Text(
                  'Persentase Kehadiran',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: stats.rate / 100,
                    minHeight: 12,
                    borderRadius: BorderRadius.circular(6),
                    backgroundColor: colorScheme.surfaceContainer,
                    color: stats.rate >= 75
                        ? Colors.green
                        : stats.rate >= 50
                        ? Colors.orange
                        : Colors.red,
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  '${stats.rate.toStringAsFixed(1)}%',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: stats.rate >= 75
                        ? Colors.green
                        : stats.rate >= 50
                        ? Colors.orange
                        : Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              stats.total > 0
                  ? '${stats.hadir} dari ${stats.total} tamu hadir'
                  : 'Belum ada data tamu',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeakHourCard(
    BuildContext context,
    ({
      int total,
      int hadir,
      int tidak,
      double rate,
      int? peakHour,
      int todayCount,
      int thisWeekCount,
      int uniqueInstansiCount,
    })
    stats,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.access_time,
                color: colorScheme.onPrimaryContainer,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Jam Sibuk',
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${stats.peakHour!.toString().padLeft(2, '0')}:00',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Jam dengan scan terbanyak',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailsCard(
    BuildContext context,
    ({
      int total,
      int hadir,
      int tidak,
      double rate,
      int? peakHour,
      int todayCount,
      int thisWeekCount,
      int uniqueInstansiCount,
    })
    stats,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Detail',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            _DetailRow(label: 'Total terdaftar', value: stats.total.toString()),
            const Divider(height: 24),
            _DetailRow(
              label: 'Kehadiran tercatat',
              value: '${stats.hadir + stats.tidak}',
            ),
            const Divider(height: 24),
            _DetailRow(
              label: 'Belum konfirmasi',
              value: '${stats.total - stats.hadir - stats.tidak}',
            ),
            const Divider(height: 24),
            _DetailRow(
              label: 'Rate kehadiran',
              value: '${stats.rate.toStringAsFixed(1)}%',
            ),
            if (stats.peakHour != null) ...[
              const Divider(height: 24),
              _DetailRow(
                label: 'Jam sibuk',
                value: '${stats.peakHour!.toString().padLeft(2, '0')}:00',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInstansiBreakdown(
    BuildContext context,
    AsyncValue<Map<String, ({int total, int hadir, int tidak, double rate})>>
    instansiStatsAsync,
  ) {
    return instansiStatsAsync.when(
      data: (instansiStats) {
        if (instansiStats.isEmpty) return const SizedBox.shrink();
        final colorScheme = Theme.of(context).colorScheme;
        final entries = instansiStats.entries.toList()
          ..sort((a, b) => b.value.total.compareTo(a.value.total));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Statistik per Instansi',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              color: colorScheme.surfaceContainerHighest,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: entries.length,
                separatorBuilder: (context, index) =>
                    const Divider(height: 1, color: Colors.transparent),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  final stat = entry.value;
                  final rateColor = stat.rate >= 75
                      ? Colors.green
                      : stat.rate >= 50
                      ? Colors.orange
                      : Colors.red;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (_) => InstansiDetailSheet(instansi: entry.key),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.key,
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Total: ${stat.total} | Hadir: ${stat.hadir} | Tidak: ${stat.tidak}',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${stat.rate.toStringAsFixed(1)}%',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: rateColor,
                                ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (err, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Gagal memuat statistik instansi: $err',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _ReportMeta {
  final String eventName;
  final String eventDate;
  final String eventLocation;
  const _ReportMeta({
    required this.eventName,
    required this.eventDate,
    required this.eventLocation,
  });
}

/// Dialog info laporan acara. Stateful agar controller dimiliki dan di-dispose
/// bersama State, bukan langsung setelah `showDialog` selesai (saat animasi
/// penutupan dialog masih membangun ulang TextField).
class _ReportMetaDialog extends StatefulWidget {
  const _ReportMetaDialog();

  @override
  State<_ReportMetaDialog> createState() => _ReportMetaDialogState();
}

class _ReportMetaDialogState extends State<_ReportMetaDialog> {
  final _nameCtrl = TextEditingController();
  final _dateCtrl = TextEditingController(
    text: DateTime.now().toIso8601String().split('T').first,
  );
  final _locationCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dateCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Info Laporan Acara'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama acara *',
                hintText: 'Contoh: Resepsi Pernikahan',
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _dateCtrl,
              decoration: const InputDecoration(
                labelText: 'Tanggal',
                hintText: 'YYYY-MM-DD',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _locationCtrl,
              decoration: const InputDecoration(
                labelText: 'Lokasi / Catatan (opsional)',
              ),
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(
              context,
              _ReportMeta(
                eventName: name,
                eventDate: _dateCtrl.text.trim(),
                eventLocation: _locationCtrl.text.trim(),
              ),
            );
          },
          child: const Text('Lanjut'),
        ),
      ],
    );
  }
}
