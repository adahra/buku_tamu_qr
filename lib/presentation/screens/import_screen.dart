import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:registrasi_tamu/core/providers.dart';
import 'package:registrasi_tamu/domain/models/qr_payload.dart';

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  List<QrPayload> _parsedPayloads = [];
  List<String> _errors = [];
  bool _isLoading = false;

  Future<void> _pickAndParseCsv() async {
    setState(() {
      _isLoading = true;
      _parsedPayloads = [];
      _errors = [];
    });

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) {
        setState(() => _isLoading = false);
        return;
      }

      final file = result.files.first;
      final csvString = file.bytes != null
          ? utf8.decode(file.bytes!)
          : await File(file.path!).readAsString();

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
      final rows = const CsvToListConverter(
        fieldDelimiter: ',',
        eol: '\n',
      ).convert(csvString, shouldParseNumbers: false);

      if (rows.isEmpty) {
        setState(() {
          _errors.add('CSV kosong');
          _isLoading = false;
        });
        return;
      }

      final headers = rows.first.map((e) => e.toString().trim().toLowerCase()).toList();
      final requiredHeaders = ['id', 'nama'];
      final missingHeaders = requiredHeaders.where((h) => !headers.contains(h)).toList();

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
        final nama = namaIndex >= 0 && row.length > namaIndex ? row[namaIndex].toString().trim() : '';
        final instansi = instansiIndex >= 0 && row.length > instansiIndex ? row[instansiIndex].toString().trim() : '';
        final noMeja = noMejaIndex >= 0 && row.length > noMejaIndex ? row[noMejaIndex].toString().trim() : '';
        
        bool? kehadiran;
        if (kehadiranIndex >= 0 && row.length > kehadiranIndex) {
          final val = row[kehadiranIndex].toString().trim().toLowerCase();
          if (val == 'ya' || val == 'true' || val == '1' || val == 'yes') {
            kehadiran = true;
          } else if (val == 'tidak' || val == 'false' || val == '0' || val == 'no') {
            kehadiran = false;
          }
        }

        if (nama.isEmpty) {
          errors.add('Baris ${i + 1} (ID: $id): Nama kosong');
          continue;
        }

        payloads.add(QrPayload(
          id: id,
          nama: nama.isEmpty ? null : nama,
          instansi: instansi.isEmpty ? null : instansi,
          noMeja: noMeja.isEmpty ? null : noMeja,
          kehadiran: kehadiran,
        ));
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

    final csvString = const ListToCsvConverter().convert([headers, ...sampleRows]);
    final bytes = utf8.encode(csvString);

    await Share.shareXFiles(
      [XFile.fromData(bytes, name: 'template_qr_import.csv', mimeType: 'text/csv')],
      text: 'Template CSV untuk import QR Code',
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
        await repo.upsertFromQr(payload);
        success++;
      } catch (e) {
        duplicate++;
      }
    }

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
          : SingleChildScrollView(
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
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 8),
                          const Text('Header wajib: id, nama'),
                          const Text('Header opsional: instansi, noMeja, kehadiran'),
                          const Text('Nilai kehadiran: Ya/Tidak (case-insensitive)'),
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
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: Colors.red,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            ..._errors.map((e) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(e, style: const TextStyle(color: Colors.red)),
                                )),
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
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 300,
                              child: ListView.separated(
                                itemCount: _parsedPayloads.length,
                                separatorBuilder: (_, _) => const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  final p = _parsedPayloads[index];
                                  return ListTile(
                                    dense: true,
                                    leading: CircleAvatar(child: Text('${index + 1}')),
                                    title: Text(p.nama ?? '-'),
                                    subtitle: Text('ID: ${p.id}${p.instansi != null ? ' • ${p.instansi}' : ''}${p.noMeja != null ? ' • Meja ${p.noMeja}' : ''}${p.kehadiran != null ? ' • ${p.kehadiran! ? "Ya" : "Tidak"}' : ''}'),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _isLoading ? null : _saveAll,
                              icon: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.save),
                              label: Text(_isLoading ? 'Menyimpan...' : 'Simpan Semua ke Database'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(double.infinity, 48),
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
    );
  }
}