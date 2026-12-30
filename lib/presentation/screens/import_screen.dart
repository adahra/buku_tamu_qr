import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/csv_importer.dart';
import 'package:hadir/core/utils/qr_pdf_exporter.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/presentation/widgets/all_qr_dialog.dart';
import 'package:hadir/presentation/widgets/import_action_buttons.dart';
import 'package:hadir/presentation/widgets/import_error_card.dart';
import 'package:hadir/presentation/widgets/import_export_actions.dart';
import 'package:hadir/presentation/widgets/import_format_card.dart';
import 'package:hadir/presentation/widgets/import_parsed_list.dart';
import 'package:hadir/presentation/widgets/csv_import_dialog.dart';
import 'package:hadir/presentation/widgets/qr_preview_dialog.dart';

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  List<QrPayload> _parsedPayloads = [];
  List<String> _errors = [];
  int _duplicateCount = 0;
  bool _isLoading = false;
  bool _isExportingPdf = false;

  Future<void> _pickAndParseCsv() async {
    setState(() {
      _isLoading = true;
      _parsedPayloads = [];
      _errors = [];
      _duplicateCount = 0;
    });

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (files.isEmpty) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        return;
      }

      final file = files.first;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final csvString = utf8.decode(bytes);

      _parseCsv(csvString);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errors.add('Error membaca file: $e');
        _isLoading = false;
      });
    }
  }

  void _parseCsv(String csvString) {
    final result = parseGuestCsv(csvString);
    setState(() {
      _parsedPayloads = result.payloads;
      _errors = result.errors;
      _duplicateCount = result.duplicates;
      _isLoading = false;
    });
  }

  Future<void> _downloadTemplate() async {
    const headers = ['id', 'nama', 'instansi', 'noMeja', 'kehadiran'];
    const sampleRows = [
      ['1', 'Budi Santoso', 'PT. Maju Jaya', 'A1', 'Ya'],
      ['2', 'Siti Rahayu', 'CV. Sejahtera', 'B2', 'Tidak'],
      ['3', 'Ahmad Fauzi', 'Perusahaan ABC', 'C3', 'Ya'],
    ];
    final csv = Csv(fieldDelimiter: ',', lineDelimiter: '\n');
    final csvString = csv.encode([headers, ...sampleRows]);
    final bytes = utf8.encode(csvString);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            name: 'template_qr_import.csv',
            mimeType: 'text/csv',
          ),
        ],
        text: 'Template CSV untuk import QR Code',
      ),
    );
  }

  Future<void> _saveAll() async {
    if (_parsedPayloads.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => CsvImportDialog(
        parsedPayloads: _parsedPayloads,
        duplicateCount: _duplicateCount,
        errors: _errors,
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isLoading = true);

    final repo = ref.read(guestRepositoryProvider);
    int success = 0;
    int duplicate = 0;
    final List<String> rowErrors = [];

    for (final payload in _parsedPayloads) {
      try {
        final result = await repo.upsertFromQr(payload);
        if (result.isDuplicate) {
          duplicate++;
        } else {
          success++;
        }
      } catch (e) {
        rowErrors.add('${payload.id}: $e');
      }
    }

    ref.invalidateGuestLists();

    if (!mounted) return;
    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          rowErrors.isNotEmpty
              ? '${AppStrings.importSuccess}$success, ${AppStrings.duplicateCount}$duplicate, ${AppStrings.importFailed}${rowErrors.length}'
              : '${AppStrings.importSuccess}$success, ${AppStrings.duplicateCount}$duplicate',
        ),
        backgroundColor: rowErrors.isNotEmpty || duplicate > 0
            ? Colors.orange
            : Colors.green,
      ),
    );

    context.go('/');
  }

  Future<void> _exportAllQrPdf() async {
    if (_isExportingPdf) return;
    setState(() => _isExportingPdf = true);
    try {
      final bytes = await compute(
        (payloads) => buildQrPdf(payloads, config: const BadgeConfig()),
        _parsedPayloads,
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: 'qr_tamu.pdf',
              mimeType: 'application/pdf',
            ),
          ],
          text: 'Daftar QR Code Tamu',
        ),
      );
    } catch (e) {
      debugPrint('Error generating QR PDF: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal membuat PDF: $e')));
    } finally {
      if (mounted) {
        setState(() => _isExportingPdf = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.importTitle),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: _downloadTemplate,
            tooltip: AppStrings.downloadTemplate,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxContentWidth),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ImportFormatCard(onDownloadTemplate: _downloadTemplate),
                      const SizedBox(height: 16),
                      ImportActionButtons(
                        onPickCsv: _pickAndParseCsv,
                        onDownloadTemplate: _downloadTemplate,
                      ),
                      if (_errors.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        ImportErrorCard(errors: _errors),
                      ],
                      if (_parsedPayloads.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        ImportParsedList(
                          payloads: _parsedPayloads,
                          onViewQr: (p) => showDialog<void>(
                            context: context,
                            builder: (_) => QrPreviewDialog(payload: p),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ImportExportActions(
                          payloadCount: _parsedPayloads.length,
                          isExporting: _isExportingPdf,
                          onGenerateAllQr: () => showDialog<void>(
                            context: context,
                            builder: (_) => AllQrDialog(
                              payloads: _parsedPayloads,
                              onExportPdf: _exportAllQrPdf,
                            ),
                          ),
                          onExportPdf: _exportAllQrPdf,
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: _isLoading ? null : _saveAll,
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save),
                          label: Text(
                            _isLoading
                                ? AppStrings.savingAll
                                : AppStrings.saveAll,
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(double.infinity, 48),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
