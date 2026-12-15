import 'dart:typed_data';

import 'package:hadir/core/printing/printer_transport.dart';

/// Transport in-memory untuk test: merekam byte dan menghitung panggilan.
class FakePrinterTransport implements PrinterTransport {
  FakePrinterTransport({
    this.kind = PrinterKind.bluetooth,
    this.availabilityResult = const PrinterReady(),
    this.devices = const <PrinterDevice>[],
    this.failOnConnect = false,
    this.failOnWrite = false,
  });

  @override
  final PrinterKind kind;

  final PrintAvailability availabilityResult;
  final List<PrinterDevice> devices;

  final bool failOnConnect;
  final bool failOnWrite;

  final List<Uint8List> writes = <Uint8List>[];
  int connectCount = 0;
  int disconnectCount = 0;
  int discoverCount = 0;

  @override
  Future<PrintAvailability> availability() async => availabilityResult;

  @override
  Future<List<PrinterDevice>> discover() async {
    discoverCount++;
    return devices;
  }

  @override
  Future<void> connect(PrinterDevice device) async {
    connectCount++;
    if (failOnConnect) throw StateError('connect gagal (fake)');
  }

  @override
  Future<void> write(Uint8List bytes) async {
    if (failOnWrite) throw StateError('write gagal (fake)');
    writes.add(bytes);
  }

  @override
  Future<void> disconnect() async {
    disconnectCount++;
  }
}
