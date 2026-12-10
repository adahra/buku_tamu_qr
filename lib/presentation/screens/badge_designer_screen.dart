import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/badge_pdf_exporter.dart';
import 'package:hadir/core/utils/qr_pdf_exporter.dart';
import 'package:hadir/presentation/widgets/badge_preview_section.dart';
import 'package:hadir/presentation/widgets/badge_settings_column.dart';

class BadgeDesignerScreen extends ConsumerStatefulWidget {
  const BadgeDesignerScreen({super.key});

  @override
  ConsumerState<BadgeDesignerScreen> createState() =>
      _BadgeDesignerScreenState();
}

class _BadgeDesignerScreenState extends ConsumerState<BadgeDesignerScreen> {
  late BadgeConfig _config;
  Uint8List? _logoBytes;
  String? _logoName;
  bool _isExporting = false;
  bool _progressVisible = false;
  final TextEditingController _eventNameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _config = ref.read(badgeConfigProvider);
    _eventNameController.text = _config.eventName;
    final logo = _config.logoBase64;
    if (logo != null && logo.isNotEmpty) {
      _logoBytes = base64Decode(logo);
      _logoName = 'Logo tersimpan';
    }
  }

  @override
  void dispose() {
    _eventNameController.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;
      final file = files.first;
      final bytes = await file.readAsBytes();
      setState(() {
        _logoBytes = bytes;
        _logoName = file.name;
        _config = _config.copyWith(logoBase64: base64Encode(bytes));
      });
      ref.read(badgeConfigProvider.notifier).state = _config;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal memilih logo: $e')));
      }
    }
  }

  void _removeLogo() {
    setState(() {
      _logoBytes = null;
      _logoName = null;
      _config = _config.copyWith(logoBase64: null);
    });
    ref.read(badgeConfigProvider.notifier).state = _config;
  }

  void _updateConfig(BadgeConfig newConfig) {
    setState(() => _config = newConfig);
    ref.read(badgeConfigProvider.notifier).state = newConfig;
    if (_eventNameController.text != newConfig.eventName) {
      _eventNameController.text = newConfig.eventName;
    }
  }

  void _showExportProgress(bool show) {
    if (!mounted) return;
    if (show) {
      if (_progressVisible) return;
      _progressVisible = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      ).then((_) => _progressVisible = false);
    } else if (_progressVisible) {
      // Hanya tutup dialog progres yang memang masih terbuka, agar tidak
      // salah menutup halaman saat dialog sudah di-dismiss (mis. tombol back).
      _progressVisible = false;
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  Future<void> _exportPdf() async {
    if (_isExporting) return;

    setState(() => _isExporting = true);
    _showExportProgress(true);

    try {
      final repo = ref.read(guestRepositoryProvider);
      final guests = await repo.getAll();

      if (guests.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tidak ada tamu untuk dicetak')),
          );
        }
        return;
      }

      final pdfBytes = await BadgePdfExporter.generate(
        guests: guests,
        config: _config,
        logoBytes: _logoBytes,
      );

      final fileName =
          'badges_${_config.eventName.replaceAll(' ', '_')}_${DateTime.now().toIso8601String().split('T').first}.pdf';

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              pdfBytes,
              name: fileName,
              mimeType: 'application/pdf',
            ),
          ],
          text: 'Badge PDF untuk ${_config.eventName}',
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF diekspor: ${guests.length} badge')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal ekspor PDF: $e')));
      }
    } finally {
      _showExportProgress(false);
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportQrPdf() async {
    if (_isExporting) return;

    setState(() => _isExporting = true);
    _showExportProgress(true);

    try {
      final repo = ref.read(guestRepositoryProvider);
      final guests = await repo.getAll();

      if (guests.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tidak ada tamu untuk dicetak')),
          );
        }
        return;
      }

      final qrPayloads = guests.map((g) => g.toQrPayload()).toList();

      final pdfBytes = await buildQrPdf(
        qrPayloads,
        config: _config,
        logoBytes: _logoBytes,
      );

      final fileName =
          'qr_${_config.eventName.replaceAll(' ', '_')}_${DateTime.now().toIso8601String().split('T').first}.pdf';

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              pdfBytes,
              name: fileName,
              mimeType: 'application/pdf',
            ),
          ],
          text: 'QR Code Tamu untuk ${_config.eventName}',
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('QR PDF diekspor: ${guests.length} kode')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal ekspor QR PDF: $e')));
      }
    } finally {
      _showExportProgress(false);
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final guestsAsync = ref.watch(guestListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Desain Badge'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_2),
            onPressed: _isExporting ? null : _exportQrPdf,
            tooltip: 'Ekspor QR PDF',
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _isExporting ? null : _exportPdf,
            tooltip: 'Ekspor PDF Badge',
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final sizeClass = WindowSizeClass.fromWidth(constraints.maxWidth);
          final isTwoPane = sizeClass.shouldUseTwoPane;

          if (isTwoPane) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: BadgePreviewSection(
                    config: _config,
                    logoBytes: _logoBytes,
                    guestsAsync: guestsAsync,
                    maxWidth: constraints.maxWidth * 0.6,
                    isTwoPane: true,
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  flex: 3,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: BadgeSettingsColumn(
                        config: _config,
                        onUpdateConfig: _updateConfig,
                        logoBytes: _logoBytes,
                        logoName: _logoName,
                        onPickLogo: _pickLogo,
                        onRemoveLogo: _removeLogo,
                        eventNameController: _eventNameController,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          return Column(
            children: [
              Expanded(
                flex: 2,
                child: BadgePreviewSection(
                  config: _config,
                  logoBytes: _logoBytes,
                  guestsAsync: guestsAsync,
                  maxWidth: constraints.maxWidth,
                  isTwoPane: false,
                ),
              ),
              Expanded(
                flex: 3,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: BadgeSettingsColumn(
                    config: _config,
                    onUpdateConfig: _updateConfig,
                    logoBytes: _logoBytes,
                    logoName: _logoName,
                    onPickLogo: _pickLogo,
                    onRemoveLogo: _removeLogo,
                    eventNameController: _eventNameController,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
