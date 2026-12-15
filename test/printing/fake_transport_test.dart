import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/printing/fake_printer_transport.dart';
import 'package:hadir/core/printing/printer_transport.dart';

void main() {
  const PrinterDevice device = PrinterDevice(
    id: 'AA:BB',
    name: 'Printer Uji',
    kind: PrinterKind.bluetooth,
  );

  test('merekam byte dan menghitung connect/disconnect', () async {
    final FakePrinterTransport transport = FakePrinterTransport(
      devices: const <PrinterDevice>[device],
    );

    expect(await transport.availability(), isA<PrinterReady>());
    expect(await transport.discover(), <PrinterDevice>[device]);
    await transport.connect(device);
    await transport.write(Uint8List.fromList(<int>[1, 2, 3]));
    await transport.disconnect();

    expect(transport.writes.single, <int>[1, 2, 3]);
    expect(transport.connectCount, 1);
    expect(transport.disconnectCount, 1);
    expect(transport.discoverCount, 1);
  });

  test('bisa disetel gagal di connect', () async {
    final FakePrinterTransport transport = FakePrinterTransport(
      failOnConnect: true,
    );
    expect(() => transport.connect(device), throwsStateError);
  });

  test('bisa disetel gagal di write', () async {
    final FakePrinterTransport transport = FakePrinterTransport(
      failOnWrite: true,
    );
    expect(
      () => transport.write(Uint8List.fromList(<int>[1])),
      throwsStateError,
    );
    expect(transport.writes, isEmpty);
  });

  test('bisa disetel tidak tersedia beserta alasannya', () async {
    final FakePrinterTransport transport = FakePrinterTransport(
      availabilityResult: const PrinterUnavailable(
        PrintFailureReason.bluetoothOff,
        'Bluetooth mati',
      ),
    );
    final PrintAvailability availability = await transport.availability();
    expect(availability, isA<PrinterUnavailable>());
    expect(
      (availability as PrinterUnavailable).reason,
      PrintFailureReason.bluetoothOff,
    );
  });
}
