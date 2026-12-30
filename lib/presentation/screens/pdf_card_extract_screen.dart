import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/card_name_extractor.dart';
import 'package:hadir/core/utils/card_slicer.dart';

/// Layar alat yang memotong halaman PDF kartu menjadi gambar JPG per kartu.
///
/// Pengguna memilih PDF, menyesuaikan baris/kolom/DPI, lalu memotong semua
/// kartu. Nama berkas dapat memakai prefix manual atau nama yang terbaca dari
/// teks tiap kartu.
class PdfCardExtractScreen extends ConsumerStatefulWidget {
  const PdfCardExtractScreen({super.key});

  @override
  ConsumerState<PdfCardExtractScreen> createState() =>
      _PdfCardExtractScreenState();
}

class _PdfCardExtractScreenState extends ConsumerState<PdfCardExtractScreen> {
  static const _previewDpi = 150;
  static const _dpiOptions = [150, 250, 300];

  PdfDocument? _doc;
  CardGrid _grid = CardGrid.uniform(
    CardSlicer.fallbackCols,
    CardSlicer.fallbackRows,
  );
  Uint8List? _preview;
  int _dpi = 250;
  String _prefix = 'KARTU';
  bool _autoPrefix = false;
  bool _busy = false;
  bool _cutting = false;
  bool _cancel = false;
  String? _status;
  List<String> _written = const [];

  @override
  void dispose() {
    _doc?.dispose();
    super.dispose();
  }

  Future<img.Image> _render(PdfDocument doc, int pageIndex, int dpi) async {
    final page = doc.pages[pageIndex];
    final size = CardSlicer.renderSizeFor(
      pageWidth: page.width,
      pageHeight: page.height,
      dpi: dpi,
    );
    final rendered = await page.render(
      fullWidth: size.width.toDouble(),
      fullHeight: size.height.toDouble(),
    );
    if (rendered == null) throw StateError('render gagal');
    final image = img.Image.fromBytes(
      width: rendered.width,
      height: rendered.height,
      bytes: rendered.pixels.buffer,
      order: img.ChannelOrder.bgra,
    );
    rendered.dispose();
    return image;
  }

  Future<void> _pick() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (files.isEmpty || !mounted) return;

    setState(() {
      _busy = true;
      _status = null;
      _written = const [];
      _preview = null;
    });

    PdfDocument? doc;
    try {
      doc = await PdfDocument.openFile(files.first.path!);
      if (doc.pages.isEmpty) {
        doc.dispose();
        if (!mounted) return;
        setState(() {
          _busy = false;
          _status = AppStrings.toolsPdfOpenFailed;
        });
        return;
      }
      final page = await _render(doc, 0, _previewDpi);
      final grid = CardSlicer.detectGrid(page);
      final png = img.encodePng(page);
      if (!mounted) {
        doc.dispose();
        return;
      }
      _doc?.dispose();
      setState(() {
        _doc = doc;
        _grid = grid;
        _preview = Uint8List.fromList(png);
        _busy = false;
      });
    } catch (e) {
      doc?.dispose();
      debugPrint('pdf open error: $e');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = AppStrings.toolsPdfOpenFailed;
      });
    }
  }

  void _setGrid(int cols, int rows) {
    setState(() => _grid = CardGrid.uniform(cols, rows));
  }

  List<CardTextGlyph> _glyphsFromRaw(PdfPageRawText raw, PdfPage page) {
    final glyphs = <CardTextGlyph>[];
    final n = raw.fullText.length < raw.charRects.length
        ? raw.fullText.length
        : raw.charRects.length;
    for (var i = 0; i < n; i++) {
      final ch = raw.fullText[i];
      if (ch.trim().isEmpty) continue;
      final rect = raw.charRects[i];
      glyphs.add(
        CardTextGlyph(
          char: ch,
          left: rect.left / page.width,
          top: 1 - rect.top / page.height,
          right: rect.right / page.width,
          bottom: 1 - rect.bottom / page.height,
        ),
      );
    }
    return glyphs;
  }

  Future<void> _cutAll() async {
    final doc = _doc;
    if (doc == null || _busy) return;

    setState(() {
      _busy = true;
      _cutting = true;
      _cancel = false;
      _written = const [];
    });

    final service = ref.read(fileServiceProvider);
    final dir = await service.toolsDir(dirName: 'kartu_${_stamp()}');
    final prefix = CardSlicer.sanitizePrefix(_prefix);
    final written = <String>[];
    var cardNo = 0;
    var skippedPages = 0;
    var skippedBlankTotal = 0;

    for (var p = 0; p < doc.pages.length; p++) {
      if (_cancel) break;
      try {
        final page = await _render(doc, p, _dpi);
        var glyphs = const <CardTextGlyph>[];
        if (_autoPrefix) {
          try {
            final raw = await doc.pages[p].loadText();
            if (raw != null) glyphs = _glyphsFromRaw(raw, doc.pages[p]);
          } catch (e) {
            debugPrint('page ${p + 1} text extract gagal: $e');
          }
        }
        final result = CardSlicer.slice(page, _grid);
        skippedBlankTotal += result.skippedBlank;
        for (final item in result.items) {
          if (_cancel) break;
          final card = item.image;
          final nextNo = cardNo + 1;
          final cardPrefix = _autoPrefix
              ? CardSlicer.sanitizePrefix(
                  CardNameExtractor.nameForCell(
                        glyphs: glyphs,
                        grid: _grid,
                        row: item.row,
                        col: item.col,
                      ) ??
                      prefix,
                )
              : prefix;
          final name =
              'kartu_${nextNo.toString().padLeft(3, '0')}_$cardPrefix.jpg';
          final path = '$dir/$name';
          final ok = await service.writeAsBytes(
            path,
            img.encodeJpg(card, quality: 90),
          );
          if (!ok) continue;
          cardNo = nextNo;
          written.add(path);
          if (mounted) {
            setState(() {
              _status =
                  '${AppStrings.toolsPdfPages} ${p + 1}/'
                  '${doc.pages.length} · ${AppStrings.toolsPdfCards} $cardNo';
            });
          }
        }
      } catch (e) {
        skippedPages++;
        debugPrint('page ${p + 1} gagal: $e');
      }
    }

    if (!mounted) return;
    final cards = '${written.length} ${AppStrings.toolsPdfCards}';
    final skipped = skippedPages == 0
        ? ''
        : ' · $skippedPages ${AppStrings.toolsPdfPages} '
              '${AppStrings.toolsPdfSkipped}';
    final blank = skippedBlankTotal == 0
        ? ''
        : ' · $skippedBlankTotal ${AppStrings.toolsPdfBlankSkipped}';
    final cancelled = _cancel ? ' (dibatalkan)' : '';
    setState(() {
      _busy = false;
      _cutting = false;
      _written = written;
      _status = '$cards$skipped$blank$cancelled';
    });
  }

  String _stamp() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}'
        '${now.microsecond.toString().padLeft(6, '0')}';
  }

  Future<void> _shareAll() async {
    if (_written.isEmpty) {
      _snack(AppStrings.toolsPdfNoCards);
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [
          for (final path in _written) XFile(path, mimeType: 'image/jpeg'),
        ],
        text: AppStrings.toolsPdfShareText,
      ),
    );
  }

  Future<void> _saveAll() async {
    if (_written.isEmpty) {
      _snack(AppStrings.toolsPdfNoCards);
      return;
    }
    if (_busy) return;

    setState(() => _busy = true);
    var saved = 0;
    try {
      final directory = await FlutterFileDialog.pickDirectory();
      if (directory == null) return;
      final service = ref.read(fileServiceProvider);
      for (final path in _written) {
        final bytes = await service.readAsBytes(path);
        if (bytes == null) continue;
        if (!mounted) break;
        try {
          await FlutterFileDialog.saveFileToDirectory(
            directory: directory,
            data: Uint8List.fromList(bytes),
            fileName: p.basename(path),
            mimeType: 'image/jpeg',
          );
          saved++;
        } catch (e) {
          debugPrint('save ${p.basename(path)} gagal: $e');
        }
        if (mounted) {
          setState(() {
            _status = '$saved/${_written.length} ${AppStrings.toolsPdfCards}';
          });
        }
      }
      if (mounted) {
        _snack(
          saved == _written.length
              ? AppStrings.toolsSaved
              : '${AppStrings.toolsWriteFailed} ($saved/${_written.length})',
        );
      }
    } catch (e) {
      debugPrint('save all error: $e');
      if (mounted) _snack('${AppStrings.toolsWriteFailed}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _previewArea() {
    final doc = _doc;
    final ratio = doc == null
        ? 1 / 1.414
        : doc.pages.first.width / doc.pages.first.height;
    return AspectRatio(
      aspectRatio: ratio,
      child: Stack(
        children: [
          if (_preview != null)
            Positioned.fill(
              child: Image.memory(_preview!, fit: BoxFit.contain),
            ),
          Positioned.fill(
            child: CustomPaint(painter: _GridLinesPainter(_grid)),
          ),
        ],
      ),
    );
  }

  Widget _numberDropdown({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return DropdownButtonFormField<int>(
      key: ValueKey('$label-$value'),
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (var i = 1; i <= 10; i++)
          DropdownMenuItem(value: i, child: Text('$i')),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = _doc?.pages.length ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.toolsPdfTitle),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text(AppStrings.toolsPickPdf),
              ),
              if (pages > 0) ...[
                const SizedBox(height: 16),
                _previewArea(),
                const SizedBox(height: 8),
                Text(
                  '${_grid.cols} × ${_grid.rows}'
                  '${_grid.autoDetected ? '' : ' (perkiraan)'} · $pages '
                  '${AppStrings.toolsPdfPages}',
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _numberDropdown(
                        label: AppStrings.toolsPdfRows,
                        value: _grid.rows,
                        onChanged: (v) => _setGrid(_grid.cols, v),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _numberDropdown(
                        label: AppStrings.toolsPdfCols,
                        value: _grid.cols,
                        onChanged: (v) => _setGrid(v, _grid.rows),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  key: ValueKey('dpi-$_dpi'),
                  initialValue: _dpi,
                  decoration: const InputDecoration(
                    labelText: AppStrings.toolsPdfDpi,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final dpi in _dpiOptions)
                      DropdownMenuItem(value: dpi, child: Text('$dpi')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _dpi = v);
                  },
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  expandedInsets: EdgeInsets.zero,
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: Text(AppStrings.toolsPdfPrefixManual),
                      icon: Icon(Icons.edit),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text(AppStrings.toolsPdfPrefixAuto),
                      icon: Icon(Icons.auto_awesome),
                    ),
                  ],
                  selected: {_autoPrefix},
                  onSelectionChanged: (selection) =>
                      setState(() => _autoPrefix = selection.first),
                ),
                const SizedBox(height: 8),
                if (_autoPrefix)
                  Text(
                    AppStrings.toolsPdfPrefixAutoHint,
                    style: Theme.of(context).textTheme.bodySmall,
                  )
                else
                  TextFormField(
                    initialValue: _prefix,
                    decoration: const InputDecoration(
                      labelText: AppStrings.toolsPdfPrefix,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => _prefix = v,
                  ),
                const SizedBox(height: 16),
                if (_busy) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                ],
                if (_status != null) Text(_status!),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _busy ? null : _cutAll,
                  child: const Text(AppStrings.toolsPdfCutAll),
                ),
                if (_cutting)
                  OutlinedButton(
                    onPressed: () => setState(() => _cancel = true),
                    child: const Text(AppStrings.toolsPdfCancel),
                  ),
                if (!_busy && _written.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _shareAll,
                    child: const Text(AppStrings.toolsPdfShareAll),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _saveAll,
                    child: const Text(AppStrings.toolsSaveToFolder),
                  ),
                ],
              ] else if (_status != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(_status!),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GridLinesPainter extends CustomPainter {
  _GridLinesPainter(this.grid);

  final CardGrid grid;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFF1744)
      ..strokeWidth = 1;
    for (final f in grid.cutX) {
      final x = f * size.width;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (final f in grid.cutY) {
      final y = f * size.height;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridLinesPainter oldDelegate) =>
      oldDelegate.grid.cutX != grid.cutX || oldDelegate.grid.cutY != grid.cutY;
}
