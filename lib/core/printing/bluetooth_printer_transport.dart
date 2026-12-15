import 'dart:typed_data';

import 'package:hadir/core/printing/printer_transport.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

/// Printer thermal Bluetooth yang sudah dipasangkan (paired) di Android.
class BluetoothPrinterTransport implements PrinterTransport {
  const BluetoothPrinterTransport();

  @override
  PrinterKind get kind => PrinterKind.bluetooth;

  @override
  Future<PrintAvailability> availability() async {
    try {
      final bool granted =
          await PrintBluetoothThermal.isPermissionBluetoothGranted;
      if (!granted) {
        return const PrinterUnavailable(
          PrintFailureReason.permissionDenied,
          'Izin Bluetooth ditolak. Aktifkan izin Bluetooth di pengaturan aplikasi.',
        );
      }
      final bool enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) {
        return const PrinterUnavailable(
          PrintFailureReason.bluetoothOff,
          'Bluetooth belum aktif. Nyalakan Bluetooth lalu coba lagi.',
        );
      }
      return const PrinterReady();
    } catch (e) {
      return PrinterUnavailable(
        PrintFailureReason.noPrinter,
        'Bluetooth tidak bisa diakses: $e',
      );
    }
  }

  @override
  Future<List<PrinterDevice>> discover() async {
    try {
      final List<BluetoothInfo> paired =
          await PrintBluetoothThermal.pairedBluetooths;
      return paired
          .where((BluetoothInfo p) => p.macAdress.isNotEmpty)
          .map(
            (BluetoothInfo p) => PrinterDevice(
              id: p.macAdress,
              name: p.name.isEmpty ? p.macAdress : p.name,
              kind: PrinterKind.bluetooth,
            ),
          )
          .toList(growable: false);
    } catch (e) {
      return const <PrinterDevice>[];
    }
  }

  @override
  Future<void> connect(PrinterDevice device) async {
    final bool connected = await PrintBluetoothThermal.connect(
      macPrinterAddress: device.id,
    );
    if (!connected) {
      throw StateError('Printer ${device.name} menolak koneksi');
    }
  }

  @override
  Future<void> write(Uint8List bytes) async {
    final bool written = await PrintBluetoothThermal.writeBytes(bytes);
    if (!written) {
      throw StateError('Printer menolak data');
    }
  }

  @override
  Future<void> disconnect() async {
    await PrintBluetoothThermal.disconnect;
  }
}
