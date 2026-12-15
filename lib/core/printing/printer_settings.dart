import 'dart:convert';

import 'package:hadir/core/printing/printer_transport.dart';

/// Key di tabel `AppSettings`; tidak perlu migrasi schema.
const String kPrinterDeviceKey = 'printer_device';
const String kPrinterPaperKey = 'printer_paper';

typedef PrinterSettings = ({PrinterDevice? device, PaperWidth paper});

/// JSON rusak atau tidak lengkap → `null` (user diminta memilih lagi),
/// bukan crash.
PrinterDevice? parsePrinterDevice(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    final Object? id = decoded['id'];
    final Object? kind = decoded['kind'];
    if (id is! String || id.isEmpty || kind is! String) return null;
    final PrinterKind parsedKind = PrinterKind.values.firstWhere(
      (k) => k.name == kind,
      orElse: () => PrinterKind.bluetooth,
    );
    final Object? name = decoded['name'];
    return PrinterDevice(
      id: id,
      name: name is String && name.isNotEmpty ? name : id,
      kind: parsedKind,
    );
  } catch (_) {
    return null;
  }
}

String encodePrinterDevice(PrinterDevice device) => jsonEncode(<String, String>{
  'id': device.id,
  'name': device.name,
  'kind': device.kind.name,
});

/// Selain `mm80` dianggap 58 mm (default).
PaperWidth parsePaperWidth(String? raw) =>
    raw == PaperWidth.mm80.name ? PaperWidth.mm80 : PaperWidth.mm58;
