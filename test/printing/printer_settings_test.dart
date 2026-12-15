import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/printing/printer_settings.dart';
import 'package:hadir/core/printing/printer_transport.dart';

void main() {
  test('tanpa setting: device null, kertas default 58 mm', () {
    expect(parsePrinterDevice(null), isNull);
    expect(parsePrinterDevice(''), isNull);
    expect(parsePaperWidth(null), PaperWidth.mm58);
  });

  test('JSON rusak atau tidak lengkap tidak membuat crash', () {
    expect(parsePrinterDevice('{bukan json'), isNull);
    expect(parsePrinterDevice('{"name":"TM-m30"}'), isNull);
    expect(
      parsePrinterDevice('{"id":"","name":"x","kind":"bluetooth"}'),
      isNull,
    );
  });

  test('round-trip device tersimpan', () {
    const PrinterDevice device = PrinterDevice(
      id: '00:11:22:33:44:55',
      name: 'TM-m30',
      kind: PrinterKind.bluetooth,
    );
    final PrinterDevice? parsed = parsePrinterDevice(
      encodePrinterDevice(device),
    );

    expect(parsed?.id, device.id);
    expect(parsed?.name, device.name);
    expect(parsed?.kind, device.kind);
  });

  test('kind tak dikenal dianggap bluetooth, nama kosong pakai id', () {
    final PrinterDevice? parsed = parsePrinterDevice(
      '{"id":"AA:BB","name":"","kind":"laser"}',
    );
    expect(parsed?.kind, PrinterKind.bluetooth);
    expect(parsed?.name, 'AA:BB');
  });

  test('lebar kertas mm80 dikenali, selain itu 58 mm', () {
    expect(parsePaperWidth('mm80'), PaperWidth.mm80);
    expect(parsePaperWidth('mm58'), PaperWidth.mm58);
    expect(parsePaperWidth('a4'), PaperWidth.mm58);
  });
}
