import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/csv_converter.dart';

class CsvConvertScreen extends ConsumerStatefulWidget {
  const CsvConvertScreen({super.key});

  @override
  ConsumerState<CsvConvertScreen> createState() => _CsvConvertScreenState();
}

class _CsvConvertScreenState extends ConsumerState<CsvConvertScreen> {
  List<List<String>> _source = const [];
  List<List<String>> _output = const [];
  CsvFormat? _format;
  int? _namaCol;
  int? _instansiCol;
  int? _noMejaCol;
  int? _kehadiranCol;
  String _prefix = 'TAMU-';
  bool _busy = false;

  int get _columnCount => _source.isEmpty
      ? 0
      : _source.map((row) => row.length).reduce((a, b) => a > b ? a : b);

  String _decode(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } catch (_) {
      return latin1.decode(bytes);
    }
  }

  Future<void> _pick() async {
    setState(() => _busy = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );
      if (!mounted) return;
      if (files.isEmpty) {
        setState(() => _busy = false);
        return;
      }
      final rows = CsvConverter.decode(
        _decode(await files.first.readAsBytes()),
      );
      if (!mounted) return;
      if (rows.length <= 1) {
        setState(() {
          _busy = false;
          _source = rows;
          _format = null;
          _output = const [];
        });
        _snack(AppStrings.toolsNoRows);
        return;
      }
      final format = CsvConverter.detect(rows);
      setState(() {
        _source = rows;
        _format = format;
        _namaCol = format == CsvFormat.generic && rows.isNotEmpty ? 0 : null;
        _instansiCol = null;
        _noMejaCol = null;
        _kehadiranCol = null;
        _busy = false;
        _rebuild();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack('${AppStrings.toolsReadFailed}: $e');
    }
  }

  void _rebuild() {
    if (_format == CsvFormat.seating) {
      _output = CsvConverter.convertSeating(_source);
    } else if (_format == CsvFormat.generic && _namaCol != null) {
      _output = CsvConverter.convertGeneric(
        _source,
        ColumnMapping(
          nama: _namaCol!,
          instansi: _instansiCol,
          noMeja: _noMejaCol,
          kehadiran: _kehadiranCol,
          idPrefix: _prefix,
        ),
      );
    } else {
      _output = const [];
    }
  }

  String _stamp() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final micros = now.microsecond.toString().padLeft(3, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}$micros';
  }

  Future<String?> _writeFile() async {
    if (_output.length <= 1) return null;
    final service = ref.read(fileServiceProvider);
    final dir = await service.toolsDir();
    final path = '$dir/import_${_stamp()}.csv';
    final ok = await service.writeAsBytes(
      path,
      utf8.encode(CsvConverter.encode(_output)),
    );
    if (!ok) {
      _snack(AppStrings.toolsWriteFailed);
      return null;
    }
    return path;
  }

  Future<void> _exportAndShare() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final path = await _writeFile();
      if (path == null) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: 'text/csv')],
          text: AppStrings.toolsCsvShareText,
        ),
      );
    } catch (e) {
      debugPrint('tools csv export error: $e');
      _snack('${AppStrings.toolsWriteFailed}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveToFolder() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final path = await _writeFile();
      if (path == null) return;
      final saved = await FlutterFileDialog.saveFile(
        params: SaveFileDialogParams(sourceFilePath: path),
      );
      if (saved != null) _snack(AppStrings.toolsSaved);
    } catch (e) {
      debugPrint('tools csv export error: $e');
      _snack('${AppStrings.toolsWriteFailed}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _columnLabel(int index) {
    final header = _source.isEmpty || index >= _source.first.length
        ? ''
        : _source.first[index];
    final name = header.isEmpty ? 'kolom ${index + 1}' : header;
    return '$index — $name';
  }

  Widget _columnDropdown({
    required String label,
    required int? value,
    required ValueChanged<int?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DropdownButtonFormField<int?>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        items: [
          const DropdownMenuItem<int?>(value: null, child: Text('—')),
          for (var i = 0; i < _columnCount; i++)
            DropdownMenuItem<int?>(value: i, child: Text(_columnLabel(i))),
        ],
        onChanged: onChanged,
      ),
    );
  }

  List<Widget> _mappingFields() {
    if (_format != CsvFormat.generic) return const [];
    return [
      _columnDropdown(
        label: 'Kolom nama *',
        value: _namaCol,
        onChanged: (v) => setState(() {
          _namaCol = v;
          _rebuild();
        }),
      ),
      _columnDropdown(
        label: 'Kolom instansi',
        value: _instansiCol,
        onChanged: (v) => setState(() {
          _instansiCol = v;
          _rebuild();
        }),
      ),
      _columnDropdown(
        label: 'Kolom no. meja',
        value: _noMejaCol,
        onChanged: (v) => setState(() {
          _noMejaCol = v;
          _rebuild();
        }),
      ),
      _columnDropdown(
        label: 'Kolom kehadiran',
        value: _kehadiranCol,
        onChanged: (v) => setState(() {
          _kehadiranCol = v;
          _rebuild();
        }),
      ),
      TextFormField(
        initialValue: _prefix,
        decoration: const InputDecoration(
          labelText: AppStrings.toolsIdPrefix,
          border: OutlineInputBorder(),
        ),
        onChanged: (v) => setState(() {
          _prefix = v;
          _rebuild();
        }),
      ),
    ];
  }

  Widget _preview() {
    final rows = _output.skip(1).take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_output.length <= 1 ? 0 : _output.length - 1}'
          '${AppStrings.toolsRowsFound}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(row.join(' | '), style: const TextStyle(fontSize: 12)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final canExport = _output.length > 1;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.toolsCsvTitle),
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
                icon: const Icon(Icons.folder_open),
                label: const Text(AppStrings.toolsPickFile),
              ),
              if (_format != null) ...[
                const SizedBox(height: 16),
                Text(
                  _format == CsvFormat.seating
                      ? AppStrings.toolsFormatSeating
                      : AppStrings.toolsFormatGeneric,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
              const SizedBox(height: 16),
              ..._mappingFields(),
              if (_format == CsvFormat.generic && _namaCol == null)
                const Text(AppStrings.toolsPickNamaColumn),
              if (!canExport &&
                  (_format == CsvFormat.seating ||
                      (_format == CsvFormat.generic && _namaCol != null)))
                const Text(AppStrings.toolsNoRowsHint),
              if (canExport) _preview(),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: canExport && !_busy ? _exportAndShare : null,
                child: const Text(AppStrings.toolsExportShare),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: canExport && !_busy ? _saveToFolder : null,
                child: const Text(AppStrings.toolsSaveToFolder),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.push('/csv-import'),
                child: const Text(AppStrings.toolsOpenImport),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
