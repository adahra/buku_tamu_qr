import 'dart:io';
import 'dart:typed_data';

// Adaptive layout breakpoints
import 'package:registrasi_tamu/core/constants/breakpoints.dart';

import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:registrasi_tamu/core/models/badge_config.dart';
import 'package:registrasi_tamu/core/providers.dart';
import 'package:registrasi_tamu/core/utils/qr_pdf_exporter.dart';
import 'package:registrasi_tamu/core/utils/qr_layout.dart';
import 'package:registrasi_tamu/domain/models/guest.dart';
import 'package:registrasi_tamu/domain/models/qr_payload.dart';
import 'package:registrasi_tamu/presentation/widgets/badge_preview.dart';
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
  final GlobalKey _previewKey = GlobalKey();
  final TextEditingController _eventNameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _config = ref.read(badgeConfigProvider);
    _eventNameController.text = _config.eventName;
    // Load logo if path exists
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
      final file = File(path);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (mounted) {
          setState(() {
            _logoBytes = bytes;
            _logoName = path.split('/').last;
          });
        }
      }
    } catch (e) {
      debugPrint('Failed to load logo: $e');
    }
  }

  Future<void> _pickLogo() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);

      if (files.isEmpty) {
        return;
      }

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
  }

  Future<void> _exportPdf() async {
    if (_isExporting) return;

    // Get all guests (no filter for badge printing)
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

    setState(() => _isExporting = true);

    try {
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
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportQrPdf() async {
    if (_isExporting) return;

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

    setState(() => _isExporting = true);

    try {
      // Convert guests to QrPayload for QR PDF generation
      final qrPayloads = guests.map((g) {
        return QrPayload(
          id: g.qrPayload,
          nama: g.nama,
          instansi: g.instansi,
          noMeja: g.noMeja,
          kehadiran: g.kehadiran,
        );
      }).toList();

      final pdfBytes = await compute(buildQrPdf, qrPayloads);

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
    final badgeWidth = badgeWidthMm * 72 / 25.4;
    final badgeHeight = badgeHeightMm * 72 / 25.4;
    final gap = gapMm * 72 / 25.4;

    final totalWidth = badgesPerRow * badgeWidth + (badgesPerRow - 1) * gap;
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

    if (logoImage != null) {
      children.add(
        pw.Container(
          height: 40,
          alignment: pw.Alignment.center,
          child: pw.Image(logoImage, fit: pw.BoxFit.contain),
        ),
      );
      children.add(pw.SizedBox(height: 6));
    } else if (_config.eventName.isNotEmpty) {
      children.add(
        pw.Text(
          _config.eventName,
          style: pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey600,
            fontWeight: pw.FontWeight.bold,
          ),
          textAlign: _textAlign(_config.textAlign),
        ),
      );
      children.add(pw.SizedBox(height: 6));
    }

    if (_config.showNama && guest.nama.isNotEmpty) {
      children.add(
        pw.Text(
          guest.nama,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.black,
            lineSpacing: 1.2,
          ),
          textAlign: _textAlign(_config.textAlign),
          maxLines: 2,
        ),
      );
    }

    if (_config.showInstansi &&
        guest.instansi != null &&
        guest.instansi!.isNotEmpty) {
      children.add(pw.SizedBox(height: 2));
      children.add(
        pw.Text(
          guest.instansi!,
          style: pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey700,
            lineSpacing: 1.3,
          ),
          textAlign: _textAlign(_config.textAlign),
          maxLines: 1,
        ),
      );
    }

    if (_config.showNoMeja &&
        guest.noMeja != null &&
        guest.noMeja!.isNotEmpty) {
      children.add(pw.SizedBox(height: 2));
      children.add(
        pw.Text(
          'Meja: ${guest.noMeja}',
          style: pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey700,
            lineSpacing: 1.3,
          ),
          textAlign: _textAlign(_config.textAlign),
        ),
      );
    }

    if (_config.showQrCode) {
      children.add(pw.Spacer());
      final qrSize = computeQrSize(badgeWidth, _config.qrSizePercent);
      children.add(
        pw.Center(
          child: pw.Container(
            width: qrSize,
            height: qrSize,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              color: PdfColors.grey100,
            ),
            alignment: pw.Alignment.center,
            child: pw.Text(
              'QR',
              style: pw.TextStyle(fontSize: 12, color: PdfColors.grey600),
            ),
          ),
        ),
      );
    }

    return pw.Container(
      width: badgeWidth,
      height: badgeHeight,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300, width: 1),
        color: PdfColors.white,
      ),
      padding: pw.EdgeInsets.all(8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  pw.TextAlign _textAlign(TextAlign align) {
    switch (align) {
      case TextAlign.left:
        return pw.TextAlign.left;
      case TextAlign.right:
        return pw.TextAlign.right;
      case TextAlign.center:
        return pw.TextAlign.center;
      case TextAlign.justify:
        return pw.TextAlign.justify;
      default:
        return pw.TextAlign.center;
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
          final isLargeScreen = sizeClass.shouldUseTwoPane;

          if (isLargeScreen) {
            return _buildTwoPaneLayout(context, guestsAsync, constraints);
          }
          return _buildSinglePaneLayout(context, guestsAsync);
        },
      ),
    );
  }

  Widget _buildSinglePaneLayout(BuildContext context, AsyncValue<List<GuestModel>> guestsAsync) {
    return Column(
      children: [
        // Preview section
        Expanded(
          flex: 2,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: Column(
                children: [
                  // Live preview
                  RepaintBoundary(
                    key: _previewKey,
                    child: BadgePreview(
                      guest: GuestModel(
                        id: 0,
                        qrPayload: '{"id":"preview","nama":"Nama Tamu","instansi":"Instansi Contoh","noMeja":"A1"}',
                        nama: 'Nama Tamu',
                        instansi: 'Instansi Contoh',
                        noMeja: 'A1',
                        scannedAt: DateTime.now(),
                        createdAt: DateTime.now(),
                      ),
                      config: _config,
                      scale: 2.0,
                      showBorder: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Guest count info
                  guestsAsync.when(
                    data: (guests) => Text(
                      '${guests.length} tamu akan dicetak',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Settings section
        Expanded(
          flex: 3,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: _buildSettingsColumn(),
          ),
        ),
      ],
    );
  }

  Widget _buildTwoPaneLayout(
    BuildContext context,
    AsyncValue<List<GuestModel>> guestsAsync,
    BoxConstraints constraints,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Preview pane (left)
        Expanded(
          flex: 2,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxBadgePreviewWidth),
                child: Column(
                  children: [
                    // Live preview
                    RepaintBoundary(
                      key: _previewKey,
                      child: BadgePreview(
                        guest: GuestModel(
                          id: 0,
                          qrPayload: '{"id":"preview","nama":"Nama Tamu","instansi":"Instansi Contoh","noMeja":"A1"}',
                          nama: 'Nama Tamu',
                          instansi: 'Instansi Contoh',
                          noMeja: 'A1',
                          scannedAt: DateTime.now(),
                          createdAt: DateTime.now(),
                        ),
                        config: _config,
                        scale: 2.0,
                        showBorder: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Guest count info
                    guestsAsync.when(
                      data: (guests) => Text(
                        '${guests.length} tamu akan dicetak',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      loading: () => const SizedBox.shrink(),
                      error: (_, __) => const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        // Settings pane (right)
        Expanded(
          flex: 3,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: _buildSettingsColumn(),
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Logo picker
        _buildSectionTitle('Logo Event'),
        _buildLogoPicker(),
        const SizedBox(height: 16),

        // Event name
        _buildSectionTitle('Nama Event'),
        TextField(
          controller: _eventNameController,
          decoration: const InputDecoration(
            labelText: 'Nama Event',
            hintText: 'Contoh: Seminar Flutter 2024',
            border: OutlineInputBorder(),
          ),
          onChanged: (value) =>
              _updateConfig(_config.copyWith(eventName: value)),
        ),
        const SizedBox(height: 16),

        // Field visibility toggles
        _buildSectionTitle('Tampilkan Field'),
        _buildToggleTile(
          'Nama Tamu',
          _config.showNama,
          (v) => _updateConfig(_config.copyWith(showNama: v)),
        ),
        _buildToggleTile(
          'Instansi',
          _config.showInstansi,
          (v) => _updateConfig(_config.copyWith(showInstansi: v)),
        ),
        _buildToggleTile(
          'Nomor Meja',
          _config.showNoMeja,
          (v) => _updateConfig(_config.copyWith(showNoMeja: v)),
        ),
        _buildToggleTile(
          'QR Code',
          _config.showQrCode,
          (v) => _updateConfig(_config.copyWith(showQrCode: v)),
        ),
        const SizedBox(height: 16),

        // QR Size
        _buildSectionTitle('Ukuran QR Code'),
        Slider(
          value: _config.qrSizePercent,
          min: 0.2,
          max: 0.5,
          divisions: 6,
          label: '${(_config.qrSizePercent * 100).round()}%',
          onChanged: (v) =>
              _updateConfig(_config.copyWith(qrSizePercent: v)),
        ),
        Text(
          '${(_config.qrSizePercent * 100).round()}% lebar badge',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),

        // Text alignment
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<TextAlign>(
            segments: const [
              ButtonSegment(
                value: TextAlign.left,
                label: Text('Kiri'),
                icon: Icon(Icons.format_align_left),
              ),
              ButtonSegment(
                value: TextAlign.center,
                label: Text('Tengah'),
                icon: Icon(Icons.format_align_center),
              ),
              ButtonSegment(
                value: TextAlign.right,
                label: Text('Kanan'),
                icon: Icon(Icons.format_align_right),
              ),
            ],
            selected: {_config.textAlign},
            onSelectionChanged: (v) =>
                _updateConfig(_config.copyWith(textAlign: v.first)),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildLogoPicker() {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          if (_logoBytes != null) ...[
            AspectRatio(
              aspectRatio: 90 / 40,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(_logoBytes!, fit: BoxFit.cover),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: CircleAvatar(
                      radius: 14,
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        icon: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.white,
                        ),
                        onPressed: _removeLogo,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                _logoName ?? 'Logo dipilih',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ] else ...[
            InkWell(
              onTap: _pickLogo,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 100,
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_photo_alternate,
                      size: 48,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Pilih Logo Event',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    Text(
                      '(Opsional)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildToggleTile(
    String title,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return SwitchListTile(
      title: Text(title),
      value: value,
      onChanged: onChanged,
      contentPadding: EdgeInsets.zero,
      dense: true,
    );
  }
}
