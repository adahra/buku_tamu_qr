import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/printing/printer_settings.dart';
import 'package:hadir/core/printing/printer_transport.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/domain/models/guest.dart';

class GuestDetailScreen extends ConsumerStatefulWidget {
  final GuestModel guest;

  const GuestDetailScreen({super.key, required this.guest});

  @override
  ConsumerState<GuestDetailScreen> createState() => _GuestDetailScreenState();
}

class _GuestDetailScreenState extends ConsumerState<GuestDetailScreen> {
  bool _isPrinting = false;

  Future<void> _printBadge() async {
    if (_isPrinting) return;

    final PrinterSettings settings = await ref.read(
      printerSettingsProvider.future,
    );
    if (!mounted) return;

    final PrinterDevice? device = settings.device;
    if (device == null) {
      _snack(AppStrings.printNeedDevice, isError: true);
      return;
    }

    setState(() => _isPrinting = true);
    final PrintResult result = await ref
        .read(printServiceProvider)
        .printBadge(
          guest: widget.guest,
          config: ref.read(badgeConfigProvider),
          device: device,
          paper: settings.paper,
        );
    if (!mounted) return;
    setState(() => _isPrinting = false);

    switch (result) {
      case PrintSuccess():
        _snack(AppStrings.printSuccess);
      case PrintFailure(:final String message):
        _snack(message, isError: true);
    }
  }

  void _snack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final GuestModel guest = widget.guest;
    final theme = Theme.of(context);
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');
    bool isHadir = false;
    try {
      final decoded = jsonDecode(guest.qrPayload) as Map<String, dynamic>;
      isHadir = decoded['kehadiran'] == true;
    } catch (_) {
      isHadir = false;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.detailTitle),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: AppStrings.printBadge,
            onPressed: _isPrinting ? null : _printBadge,
            icon: _isPrinting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.print),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 36,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text(
                    guest.nama.isNotEmpty ? guest.nama[0].toUpperCase() : '?',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  guest.nama,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 24),
              Card(
                child: Column(
                  children: [
                    _DetailRow(
                      icon: Icons.badge_outlined,
                      label: 'ID Tamu',
                      value: '#${guest.id}',
                    ),
                    const Divider(height: 1),
                    _DetailRow(
                      icon: Icons.business_outlined,
                      label: AppStrings.instansi,
                      value:
                          (guest.instansi != null && guest.instansi!.isNotEmpty)
                          ? guest.instansi!
                          : '-',
                    ),
                    const Divider(height: 1),
                    _DetailRow(
                      icon: Icons.table_restaurant_outlined,
                      label: 'Nomor Meja',
                      value: (guest.noMeja != null && guest.noMeja!.isNotEmpty)
                          ? guest.noMeja!
                          : '-',
                    ),
                    const Divider(height: 1),
                    _DetailRow(
                      icon: Icons.qr_code_scanner,
                      label: AppStrings.scannedAtLabel,
                      value: dateFormat.format(guest.scannedAt),
                    ),
                    const Divider(height: 1),
                    _DetailRow(
                      icon: Icons.schedule,
                      label: AppStrings.createdAtLabel,
                      value: dateFormat.format(guest.createdAt),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.event_available,
                        color: theme.colorScheme.primary,
                      ),
                      title: Text(
                        AppStrings.labelKehadiran,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      subtitle: Text(
                        isHadir ? AppStrings.hadir : AppStrings.tidakHadir,
                        style: theme.textTheme.bodyLarge,
                      ),
                      trailing: Checkbox(value: isHadir, onChanged: null),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Center(
                        child: QrImageView(
                          data: guest.qrPayload,
                          version: QrVersions.auto,
                          size: 180,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(top: 8),
                        title: Text(
                          AppStrings.qrPayloadLabel,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: SelectableText(
                              guest.qrPayload,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label, style: const TextStyle(fontSize: 13)),
      subtitle: Text(
        value,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
    );
  }
}
