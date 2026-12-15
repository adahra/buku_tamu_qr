import 'dart:typed_data';

import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/printing/badge_thermal_renderer.dart';
import 'package:hadir/core/printing/printer_transport.dart';
import 'package:hadir/domain/models/guest.dart';

/// Badge → byte ESC/POS. Dipisah sebagai fungsi supaya kegagalan render bisa
/// diuji tanpa plugin printer.
typedef BadgeBytesBuilder = Future<Uint8List> Function(
  GuestModel guest,
  BadgeConfig config,
  PaperWidth paper,
  DateTime now,
);

/// Merangkai transport + renderer. Tidak membaca provider dan tidak memilih
/// printer sendiri: device datang dari pemanggil (settings).
class PrintService {
  PrintService({
    required this.transports,
    BadgeBytesBuilder? buildBadgeBytes,
    DateTime Function()? clock,
  }) : _buildBadgeBytes = buildBadgeBytes ?? _defaultBuilder,
       _clock = clock ?? DateTime.now;

  static final BadgeThermalRenderer _renderer = BadgeThermalRenderer();

  static Future<Uint8List> _defaultBuilder(
    GuestModel guest,
    BadgeConfig config,
    PaperWidth paper,
    DateTime now,
  ) => _renderer.render(guest: guest, config: config, paper: paper, now: now);

  final List<PrinterTransport> transports;
  final BadgeBytesBuilder _buildBadgeBytes;
  final DateTime Function() _clock;

  /// Printer yang bisa dipakai sekarang: transport yang siap, lalu hasil
  /// `discover()`-nya. Transport yang tidak siap dilewati, bukan menghentikan.
  Future<List<PrinterDevice>> availablePrinters() async {
    final List<PrinterDevice> devices = <PrinterDevice>[];
    for (final PrinterTransport transport in transports) {
      final PrintAvailability availability = await transport.availability();
      if (availability is! PrinterReady) continue;
      devices.addAll(await transport.discover());
    }
    return devices;
  }

  Future<PrintResult> printBadge({
    required GuestModel guest,
    required BadgeConfig config,
    required PrinterDevice device,
    required PaperWidth paper,
  }) async {
    PrinterTransport? transport;
    for (final PrinterTransport candidate in transports) {
      if (candidate.kind == device.kind) {
        transport = candidate;
        break;
      }
    }
    if (transport == null) {
      return const PrintFailure(
        PrintFailureReason.noPrinter,
        'Printer tidak dikenal. Pilih printer lagi di Pengaturan Printer.',
      );
    }

    final PrintAvailability availability = await transport.availability();
    if (availability is PrinterUnavailable) {
      return PrintFailure(availability.reason, availability.message);
    }

    final List<PrinterDevice> devices = await transport.discover();
    if (devices.isNotEmpty && !devices.any((d) => d.id == device.id)) {
      return PrintFailure(
        PrintFailureReason.noPrinter,
        'Printer ${device.name} tidak ditemukan. Pasangkan ulang lalu pilih lagi.',
      );
    }

    final Uint8List bytes;
    try {
      bytes = await _buildBadgeBytes(guest, config, paper, _clock());
    } catch (e) {
      return PrintFailure(
        PrintFailureReason.renderFailed,
        'Gagal menyiapkan badge: $e',
      );
    }

    try {
      await transport.connect(device);
    } catch (e) {
      return PrintFailure(
        PrintFailureReason.connectFailed,
        'Gagal terhubung ke ${device.name}: $e',
      );
    }

    try {
      await transport.write(bytes);
    } catch (e) {
      return PrintFailure(
        PrintFailureReason.writeFailed,
        'Gagal mengirim ke printer: $e',
      );
    } finally {
      try {
        await transport.disconnect();
      } catch (_) {
        // Koneksi yang gagal ditutup tidak boleh menutupi hasil cetak.
      }
    }

    return PrintSuccess(bytesWritten: bytes.length, printerName: device.name);
  }
}
