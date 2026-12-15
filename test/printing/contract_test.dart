import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/printing/printer_transport.dart';

void main() {
  group('PaperWidth', () {
    test('mm58 = 384 dots, mm80 = 576 dots (203 dpi)', () {
      expect(PaperWidth.mm58.dots, 384);
      expect(PaperWidth.mm80.dots, 576);
    });
  });

  group('PrintResult', () {
    test('PrintFailure membawa reason dan pesan', () {
      const PrintFailure failure = PrintFailure(
        PrintFailureReason.permissionDenied,
        'Izin Bluetooth ditolak',
      );
      expect(failure.reason, PrintFailureReason.permissionDenied);
      expect(failure.message, isNotEmpty);
      expect(failure, isA<PrintResult>());
    });

    test('PrintSuccess membawa jumlah byte dan nama printer', () {
      const PrintSuccess success = PrintSuccess(
        bytesWritten: 128,
        printerName: 'TM-m30',
      );
      expect(success.bytesWritten, 128);
      expect(success.printerName, 'TM-m30');
    });
  });

  group('PrintAvailability', () {
    test('membedakan izin ditolak, bluetooth mati, dan tidak ada printer', () {
      const PrinterUnavailable denied = PrinterUnavailable(
        PrintFailureReason.permissionDenied,
        'Izin Bluetooth ditolak',
      );
      const PrinterUnavailable off = PrinterUnavailable(
        PrintFailureReason.bluetoothOff,
        'Bluetooth mati',
      );
      const PrinterUnavailable none = PrinterUnavailable(
        PrintFailureReason.noPrinter,
        'Tidak ada printer',
      );
      expect(denied.reason, PrintFailureReason.permissionDenied);
      expect(off.reason, PrintFailureReason.bluetoothOff);
      expect(none.reason, PrintFailureReason.noPrinter);
      expect(const PrinterReady(), isA<PrintAvailability>());
    });
  });

  group('PrinterDevice', () {
    test('menyimpan id, nama, dan jenis', () {
      const PrinterDevice device = PrinterDevice(
        id: '00:11:22:33:44:55',
        name: 'TM-m30',
        kind: PrinterKind.bluetooth,
      );
      expect(device.id, '00:11:22:33:44:55');
      expect(device.kind, PrinterKind.bluetooth);
    });
  });
}
