import 'package:hadir/core/constants/breakpoints.dart';

import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/qr_pdf_exporter.dart';
import 'package:hadir/domain/models/qr_payload.dart';

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  List<QrPayload> _parsedPayloads = [];
  List<String> _errors = [];
  bool _isLoading = false;
  bool _isExportingPdf = false;

  Future<void> _pickAndParseCsv() async {
    setState(() {
      _isLoading = true;
      _parsedPayloads = [];
      _errors = [];
    });

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (files.isEmpty) {
        // User membatalkan — tidak perlu invalidate
        setState(() => _isLoading = false);
        return;
      }

      final file = files.first;
      final bytes = await file.readAsBytes();
      final csvString = utf8.decode(bytes);

      _parseCsv(csvString);
    } catch (e) {
      setState(() {
        _errors.add('Error membaca file: $e');
        _isLoading = false;
      });
    }
  }

  void _parseCsv(String csvString) {
    try {
      final csv = Csv(fieldDelimiter: ',', lineDelimiter: '\n');
      final rows = csv.decode(csvString);

      if (rows.isEmpty) {
        setState(() {
          _errors.add('CSV kosong');
          _isLoading = false;
        });
        return;
      }

      final headers = rows.first
          .map((e) => e.toString().trim().toLowerCase())
          .toList();
      final requiredHeaders = ['id', 'nama'];
      final missingHeaders = requiredHeaders
          .where((h) => !headers.contains(h))
          .toList();

      if (missingHeaders.isNotEmpty) {
        setState(() {
          _errors.add('Header wajib hilang: ${missingHeaders.join(", ")}');
          _isLoading = false;
        });
        return;
      }

      final idIndex = headers.indexOf('id');
      final namaIndex = headers.indexOf('nama');
      final instansiIndex = headers.indexOf('instansi');
      final noMejaIndex = headers.indexOf('nomeja');
      final kehadiranIndex = headers.indexOf('kehadiran');

      final payloads = <QrPayload>[];
      final errors = <String>[];

      for (int i = 1; i < rows.length; i++) {
        final row = rows[i];
        if (row.length <= idIndex || row[idIndex].toString().trim().isEmpty) {
          errors.add('Baris ${i + 1}: ID kosong');
          continue;
        }

        final id = row[idIndex].toString().trim();
        final nama = namaIndex >= 0 && row.length > namaIndex
            ? row[namaIndex].toString().trim()
            : '';
        final instansi = instansiIndex >= 0 && row.length > instansiIndex
            ? row[instansiIndex].toString().trim()
            : '';
        final noMeja = noMejaIndex >= 0 && row.length > noMejaIndex
            ? row[noMejaIndex].toString().trim()
            : '';

        bool? kehadiran;
        if (kehadiranIndex >= 0 && row.length > kehadiranIndex) {
          final val = row[kehadiranIndex].toString().trim().toLowerCase();
          if (val == 'ya' || val == 'true' || val == '1' || val == 'yes') {
            kehadiran = true;
          } else if (val == 'tidak' ||
              val == 'false' ||
              val == '0' ||
              val == 'no') {
            kehadiran = false;
          }
        }

        if (nama.isEmpty) {
          errors.add('Baris ${i + 1} (ID: $id): Nama kosong');
          continue;
        }

        payloads.add(
          QrPayload(
            id: id,
            nama: nama.isEmpty ? null : nama,
            instansi: instansi.isEmpty ? null : instansi,
            noMeja: noMeja.isEmpty ? null : noMeja,
            kehadiran: kehadiran ?? false,
          ),
        );
      }

      setState(() {
        _parsedPayloads = payloads;
        _errors = errors;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errors.add('Error parsing CSV: $e');
        _isLoading = false;
      });
    }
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

    setState(() => _isLoading = true);

    final repo = ref.read(guestRepositoryProvider);
    int success = 0;
    int duplicate = 0;

    for (final payload in _parsedPayloads) {
      try {
        final result = await repo.upsertFromQr(payload);
        if (result.isDuplicate) {
          duplicate++;
        } else {
          success++;
        }
      } catch (e) {
        duplicate++;
      }
    }

    // Invalidate filtered providers to refresh home screen with current filters
    ref.invalidate(filteredGuestListProvider);
    ref.invalidate(filteredGuestCountProvider);
    ref.invalidate(guestListProvider);

    setState(() => _isLoading = false);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Berhasil: $success, Duplikat: $duplicate'),
        backgroundColor: duplicate > 0 ? Colors.orange : Colors.green,
      ),
    );

    context.go('/');
  }

  void _showSingleQrDialog(QrPayload payload) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(payload.nama ?? 'QR Tamu'),
        content: SizedBox(
          width: 260,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 220,
                height: 220,
                child: QrImageView(
                  data: payload.toQrString(),
                  version: QrVersions.auto,
                  size: 220,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'ID: ${payload.id}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (payload.instansi != null && payload.instansi!.isNotEmpty)
                Text('Instansi: ${payload.instansi}'),
              if (payload.noMeja != null && payload.noMeja!.isNotEmpty)
                Text('No. Meja: ${payload.noMeja}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _showAllQrDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Semua QR Code (${_parsedPayloads.length})'),
        content: SizedBox(
          width: double.maxFinite,
          height: 420,
          child: ListView.separated(
            itemCount: _parsedPayloads.length,
            separatorBuilder: (_, _) => const Divider(height: 24),
            itemBuilder: (context, index) {
              final p = _parsedPayloads[index];
              return Column(
                children: [
                  Text(
                    '${index + 1}. ${p.nama ?? '-'}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  if (p.instansi != null && p.instansi!.isNotEmpty)
                    Text(p.instansi!, style: const TextStyle(fontSize: 13)),
                  if (p.noMeja != null && p.noMeja!.isNotEmpty)
                    Text(
                      'Meja: ${p.noMeja}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 160,
                    height: 160,
                    child: QrImageView(
                      data: p.toQrString(),
                      version: QrVersions.auto,
                      size: 160,
                      backgroundColor: Colors.white,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tutup'),
          ),
          FilledButton.icon(
            onPressed: () => _exportAllQrPdf(context),
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('Simpan PDF'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportAllQrPdf([BuildContext? dialogContext]) async {
    if (_isExportingPdf) return;
    setState(() => _isExportingPdf = true);
    try {
      final bytes = await compute(buildQrPdf, _parsedPayloads);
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
        title: const Text('Import CSV QR Code'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: _downloadTemplate,
            tooltip: 'Download Template',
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
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Format CSV',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              const Text('Header wajib: id, nama'),
                              const Text(
                                'Header opsional: instansi, noMeja, kehadiran',
                              ),
                              const Text(
                                'Nilai kehadiran: Ya/Tidak (case-insensitive)',
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: _downloadTemplate,
                                icon: const Icon(Icons.file_download),
                                label: const Text('Download Template CSV'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _pickAndParseCsv,
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Pilih File CSV'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                      if (_errors.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Card(
                          color: Colors.red.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Error (${_errors.length})',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        color: Colors.red,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                ..._errors.map(
                                  (e) => Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      e,
                                      style: const TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (_parsedPayloads.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Data Ditemukan (${_parsedPayloads.length})',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  height: 300,
                                  child: ListView.separated(
                                    itemCount: _parsedPayloads.length,
                                    separatorBuilder: (_, _) =>
                                        const Divider(height: 1),
                                    itemBuilder: (context, index) {
                                      final p = _parsedPayloads[index];
                                      return ListTile(
                                        dense: true,
                                        leading: CircleAvatar(
                                          child: Text('${index + 1}'),
                                        ),
                                        title: Text(p.nama ?? '-'),
                                        subtitle: Text(
                                          'ID: ${p.id}${p.instansi != null ? ' • ${p.instansi}' : ''}${p.noMeja != null ? ' • Meja ${p.noMeja}' : ''}${p.kehadiran != null ? ' • ${p.kehadiran! ? "Ya" : "Tidak"}' : ''}',
                                        ),
                                        trailing: IconButton(
                                          icon: const Icon(Icons.qr_code),
                                          tooltip: 'Generate QR',
                                          onPressed: () =>
                                              _showSingleQrDialog(p),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 16),
                                OutlinedButton.icon(
                                  onPressed: _showAllQrDialog,
                                  icon: const Icon(Icons.qr_code_2),
                                  label: Text(
                                    'Generate Semua QR (${_parsedPayloads.length})',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(
                                      double.infinity,
                                      48,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: _isExportingPdf
                                      ? null
                                      : () => _exportAllQrPdf(),
                                  icon: _isExportingPdf
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.picture_as_pdf),
                                  label: Text(
                                    _isExportingPdf
                                        ? 'Membuat PDF...'
                                        : 'Simpan PDF (${_parsedPayloads.length} QR)',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(
                                      double.infinity,
                                      48,
                                    ),
                                  ),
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
                                        ? 'Menyimpan...'
                                        : 'Simpan Semua ke Database',
                                  ),
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(
                                      double.infinity,
                                      48,
                                    ),
                                  ),
                                ),
                              ],
                            ),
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
