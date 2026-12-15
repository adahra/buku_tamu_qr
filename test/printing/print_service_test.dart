import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/printing/fake_printer_transport.dart';
import 'package:hadir/core/printing/print_service.dart';
import 'package:hadir/core/printing/printer_transport.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/domain/models/qr_payload.dart';

const PrinterDevice kDevice = PrinterDevice(
  id: 'AA:BB:CC',
  name: 'TM-m30',
  kind: PrinterKind.bluetooth,
);

GuestModel guest() {
  final DateTime when = DateTime(2026, 12, 15, 9, 30);
  return GuestModel(
    id: 1,
    qrPayload: QrPayload(id: 'g1', nama: 'Budi').toJson(),
    nama: 'Budi',
    scannedAt: when,
    createdAt: when,
  );
}

PrintService service(
  FakePrinterTransport transport, {
  BadgeBytesBuilder? builder,
}) => PrintService(
  transports: <PrinterTransport>[transport],
  buildBadgeBytes:
      builder ?? (g, c, p, n) async => Uint8List.fromList(<int>[1, 2, 3, 4, 5]),
  clock: () => DateTime(2026, 12, 15, 9, 30),
);

Future<PrintResult> print(PrintService s) => s.printBadge(
  guest: guest(),
  config: const BadgeConfig(),
  device: kDevice,
  paper: PaperWidth.mm58,
);

void main() {
  test(
    'transport tidak tersedia → PrintFailure tanpa memanggil write',
    () async {
      final FakePrinterTransport transport = FakePrinterTransport(
        availabilityResult: const PrinterUnavailable(
          PrintFailureReason.permissionDenied,
          'Izin Bluetooth ditolak',
        ),
      );
      final PrintResult result = await print(service(transport));

      expect(result, isA<PrintFailure>());
      expect(
        (result as PrintFailure).reason,
        PrintFailureReason.permissionDenied,
      );
      expect(result.message, 'Izin Bluetooth ditolak');
      expect(transport.writes, isEmpty);
      expect(transport.connectCount, 0);
    },
  );

  test('tidak ada transport dengan kind yang cocok → noPrinter', () async {
    final FakePrinterTransport transport = FakePrinterTransport(
      kind: PrinterKind.builtin,
      devices: const <PrinterDevice>[kDevice],
    );
    final PrintResult result = await print(service(transport));

    expect((result as PrintFailure).reason, PrintFailureReason.noPrinter);
    expect(transport.connectCount, 0);
  });

  test('sukses: byte terkirim dan dilaporkan utuh', () async {
    final FakePrinterTransport transport = FakePrinterTransport(
      devices: const <PrinterDevice>[kDevice],
    );
    final PrintResult result = await print(service(transport));

    expect(result, isA<PrintSuccess>());
    expect((result as PrintSuccess).bytesWritten, 5);
    expect(result.printerName, 'TM-m30');
    expect(transport.writes.single, <int>[1, 2, 3, 4, 5]);
    expect(transport.connectCount, 1);
    expect(transport.disconnectCount, 1);
  });

  test('connect gagal → connectFailed, write tidak jalan', () async {
    final FakePrinterTransport transport = FakePrinterTransport(
      devices: const <PrinterDevice>[kDevice],
      failOnConnect: true,
    );
    final PrintResult result = await print(service(transport));

    expect((result as PrintFailure).reason, PrintFailureReason.connectFailed);
    expect(transport.writes, isEmpty);
  });

  test('write gagal → writeFailed dan disconnect tetap dipanggil', () async {
    final FakePrinterTransport transport = FakePrinterTransport(
      devices: const <PrinterDevice>[kDevice],
      failOnWrite: true,
    );
    final PrintResult result = await print(service(transport));

    expect((result as PrintFailure).reason, PrintFailureReason.writeFailed);
    expect(transport.disconnectCount, 1);
  });

  test('render gagal → renderFailed, printer tidak dihubungi', () async {
    final FakePrinterTransport transport = FakePrinterTransport(
      devices: const <PrinterDevice>[kDevice],
    );
    final PrintResult result = await print(
      service(
        transport,
        builder: (g, c, p, n) async => throw StateError('QR terlalu besar'),
      ),
    );

    expect((result as PrintFailure).reason, PrintFailureReason.renderFailed);
    expect(transport.connectCount, 0);
  });

  test('device tersimpan tidak ada di discover() → noPrinter', () async {
    final FakePrinterTransport transport = FakePrinterTransport(
      devices: const <PrinterDevice>[
        PrinterDevice(
          id: 'ZZ:ZZ',
          name: 'Printer Lain',
          kind: PrinterKind.bluetooth,
        ),
      ],
    );
    final PrintResult result = await print(service(transport));

    expect((result as PrintFailure).reason, PrintFailureReason.noPrinter);
    expect(transport.connectCount, 0);
  });

  test('availablePrinters menggabungkan transport yang siap saja', () async {
    final FakePrinterTransport ready = FakePrinterTransport(
      devices: const <PrinterDevice>[kDevice],
    );
    final FakePrinterTransport off = FakePrinterTransport(
      availabilityResult: const PrinterUnavailable(
        PrintFailureReason.bluetoothOff,
        'Bluetooth mati',
      ),
      devices: const <PrinterDevice>[
        PrinterDevice(
          id: 'ZZ',
          name: 'Tidak Terpakai',
          kind: PrinterKind.bluetooth,
        ),
      ],
    );
    final PrintService s = PrintService(
      transports: <PrinterTransport>[off, ready],
    );

    expect(await s.availablePrinters(), <PrinterDevice>[kDevice]);
    expect(off.discoverCount, 0);
  });
}
