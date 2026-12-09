import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/qr_pdf_exporter.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/domain/models/qr_payload.dart';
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
  final TextEditingController _eventNameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _config = ref.read(badgeConfigProvider);
    _eventNameController.text = _config.eventName;
    if (_config.logoPath != null) {
      _loadLogoFromPath(_config.logoPath!);
    }
  }

  @override
  void dispose() {
    _eventNameController.dispose();
    super.dispose();
  }

  Future<void> _loadLogoFromPath(String path) async {
    try {
      final fileBytes = await ref.read(fileServiceProvider).readAsBytes(path);
      if (fileBytes != null && mounted) {
        final bytes = Uint8List.fromList(fileBytes);
        if (bytes.isNotEmpty) {
          setState(() {
            _logoBytes = bytes;
            _logoName = path.split('/').last;
          });
        }
      }
    } catch (e) {
      debugPrint('Failed load logo: $e');
    }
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
        _config = _config.copyWith(logoPath: file.path);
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
      _config = _config.copyWith(logoPath: null);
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
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );
    } else {
      Navigator.of(context).pop();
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

      final pdfBytes = await _generatePdfWithLogo(guests);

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

      final qrPayloads = guests.map((g) {
        return QrPayload(
          id: g.qrPayload,
          nama: g.nama,
          instansi: g.instansi,
          noMeja: g.noMeja,
          kehadiran: g.kehadiran,
        );
      }).toList();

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

  Future<Uint8List> _generatePdfWithLogo(List<GuestModel> guests) async {
    final pdf = pw.Document();

    const double badgeWidthMm = 90;
    const double badgeHeightMm = 54;
    const int badgesPerRow = 2;
    const int badgesPerCol = 5;
    const int badgesPerPage = badgesPerRow * badgesPerCol;
    const double gapMm = 3;

    final pageWidth = PdfPageFormat.a4.width;
    final pageHeight = PdfPageFormat.a4.height;
    const badgeWidth = badgeWidthMm * 72 / 25.4;
    const badgeHeight = badgeHeightMm * 72 / 25.4;
    const gap = gapMm * 72 / 25.4;

    const totalWidth = badgesPerRow * badgeWidth + (badgesPerRow - 1) * gap;
    final startX = (pageWidth - totalWidth) / 2;
    final startY =
        (pageHeight - (badgesPerCol * badgeHeight + (badgesPerCol - 1) * gap)) /
        2;

    pw.MemoryImage? logoImage;
    if (_logoBytes != null) {
      logoImage = pw.MemoryImage(_logoBytes!);
    }

    for (int i = 0; i < guests.length; i += badgesPerPage) {
      final pageGuests = guests.skip(i).take(badgesPerPage).toList();

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (context) {
            return pw.Stack(
              children: [
                pw.Container(
                  width: pageWidth,
                  height: pageHeight,
                  color: PdfColors.white,
                ),
                ...pageGuests.asMap().entries.map((entry) {
                  final index = entry.key;
                  final guest = entry.value;
                  final row = index ~/ badgesPerRow;
                  final col = index % badgesPerRow;

                  final x = startX + col * (badgeWidth + gap);
                  final y = startY + row * (badgeHeight + gap);

                  return pw.Positioned(
                    left: x,
                    top: y,
                    child: _buildBadgeWidget(
                      guest,
                      badgeWidth,
                      badgeHeight,
                      logoImage,
                    ),
                  );
                }),
              ],
            );
          },
        ),
      );
    }

    return pdf.save();
  }

  pw.Widget _buildBadgeWidget(
    GuestModel guest,
    double badgeWidth,
    double badgeHeight,
    pw.MemoryImage? logoImage,
  ) {
    final children = <pw.Widget>[];

    if (logoImage != null && _config.showQrCode) {
      children.add(
        pw.Container(
          width: badgeWidth,
          height: badgeWidth * _config.qrSizePercent,
          alignment: pw.Alignment.center,
          child: pw.Image(logoImage),
        ),
      );
    }

    children.add(pw.SizedBox(height: 8));

    if (_config.showNama) {
      children.add(
        pw.Text(
          guest.nama,
          style: const pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
          ),
          textAlign: _config.textAlign == TextAlign.left
              ? pw.TextAlign.left
              : _config.textAlign == TextAlign.center
              ? pw.TextAlign.center
              : pw.TextAlign.right,
        ),
      );
    }

    if (_config.showInstansi && guest.instansi != null) {
      children.add(pw.SizedBox(height: 4));
      children.add(
        pw.Text(
          guest.instansi!,
          style: const pw.TextStyle(fontSize: 14),
          textAlign: _config.textAlign == TextAlign.left
              ? pw.TextAlign.left
              : _config.textAlign == TextAlign.center
              ? pw.TextAlign.center
              : pw.TextAlign.right,
        ),
      );
    }

    if (_config.showNoMeja && guest.noMeja != null) {
      children.add(pw.SizedBox(height: 4));
      children.add(
        pw.Text(
          'Meja: ${guest.noMeja}',
          style: const pw.TextStyle(fontSize: 12),
          textAlign: _config.textAlign == TextAlign.left
              ? pw.TextAlign.left
              : _config.textAlign == TextAlign.center
              ? pw.TextAlign.center
              : pw.TextAlign.right,
        ),
      );
    }

    if (_config.showQrCode) {
      children.add(pw.SizedBox(height: 8));
      children.add(
        pw.Align(
          alignment: pw.Alignment(
            (_config.qrHorizontalPercent - 0.5) * 2,
            (_config.qrVerticalPercent - 0.5) * 2,
          ),
          child: pw.BarcodeWidget(
            data: guest.qrPayload,
            barcode: pw.Barcode.qrCode(),
            width: badgeWidth * _config.qrSizePercent,
            height: badgeWidth * _config.qrSizePercent,
          ),
        ),
      );
    }
    return pw.Container(
      height: badgeHeight,
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 1),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        crossAxisAlignment: _config.textAlign == TextAlign.left
            ? pw.CrossAxisAlignment.start
            : _config.textAlign == TextAlign.center
            ? pw.CrossAxisAlignment.center
            : pw.CrossAxisAlignment.end,
        children: children,
      ),
    );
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
