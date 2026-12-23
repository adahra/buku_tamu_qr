import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/printing/printer_settings.dart';
import 'package:hadir/core/printing/printer_transport.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/badge_background.dart';
import 'package:hadir/presentation/widgets/badge_export_actions.dart';
import 'package:hadir/presentation/widgets/badge_preview.dart';
import 'package:hadir/presentation/widgets/badge_preview_section.dart';
import 'package:hadir/presentation/widgets/badge_settings_column.dart';
import 'package:hadir/presentation/widgets/qr_card_preview.dart';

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
  final bool _isExporting = false;
  bool _progressVisible = false;
  bool _isPrinting = false;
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

  /// Cetak badge contoh supaya layout thermal bisa diuji tanpa data nyata.
  Future<void> _testPrint() async {
    if (_isPrinting) return;

    final PrinterSettings settings = await ref.read(
      printerSettingsProvider.future,
    );
    if (!mounted) return;

    final PrinterDevice? device = settings.device;
    if (device == null) {
      _testPrintSnack(AppStrings.printNeedDevice, isError: true);
      return;
    }

    setState(() => _isPrinting = true);
    final PrintResult result = await ref
        .read(printServiceProvider)
        .printBadge(
          guest: BadgePreview.sampleGuest(),
          config: _config,
          device: device,
          paper: settings.paper,
        );
    if (!mounted) return;
    setState(() => _isPrinting = false);

    switch (result) {
      case PrintSuccess():
        _testPrintSnack(AppStrings.printSuccess);
      case PrintFailure(:final String message):
        _testPrintSnack(message, isError: true);
    }
  }

  void _testPrintSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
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

  Future<void> _pickBackground() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      if (!mounted) return;
      setState(() {
        _config = _config.copyWith(backgroundBase64: base64Encode(bytes));
      });
      ref.read(badgeConfigProvider.notifier).state = _config;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memuat background: $e')));
      }
    }
  }

  void _removeBackground() {
    setState(() => _config = _config.copyWith(backgroundBase64: null));
    ref.read(badgeConfigProvider.notifier).state = _config;
  }

  Future<void> _previewCard() async {
    final backgroundBytes = await resolveBackgroundBytes(_config);
    if (!mounted) return;
    await showQrCardPreview(
      context,
      config: _config,
      backgroundBytes: backgroundBytes,
    );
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

  Future<void> _exportPdf() => BadgeExportActions.exportBadgePdf(
    context: context,
    ref: ref,
    config: _config,
    logoBytes: _logoBytes,
    showProgress: () => _showExportProgress(true),
    hideProgress: () => _showExportProgress(false),
  );

  Future<void> _exportQrPdf() => BadgeExportActions.exportQrPdf(
    context: context,
    ref: ref,
    config: _config,
    logoBytes: _logoBytes,
    showProgress: () => _showExportProgress(true),
    hideProgress: () => _showExportProgress(false),
  );

  @override
  Widget build(BuildContext context) {
    final guestsAsync = ref.watch(guestListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.badgeTitle),
        actions: [
          IconButton(
            tooltip: AppStrings.testPrint,
            onPressed: _isPrinting ? null : _testPrint,
            icon: _isPrinting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.print),
          ),
          BadgeExportActions(
            config: _config,
            logoBytes: _logoBytes,
            isExporting: _isExporting,
            onExportPdf: _exportPdf,
            onExportQrPdf: _exportQrPdf,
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
                        onPickBackground: _pickBackground,
                        onRemoveBackground: _removeBackground,
                        onPreviewCard: _previewCard,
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
                    onPickBackground: _pickBackground,
                    onRemoveBackground: _removeBackground,
                    onPreviewCard: _previewCard,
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
