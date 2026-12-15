import 'dart:typed_data';

/// Jenis transport printer. `builtin` disediakan untuk adapter Sunmi (004b);
/// belum ada implementasinya di rilis ini.
enum PrinterKind { bluetooth, builtin }

class PrinterDevice {
  /// Bluetooth: MAC address. Builtin: `sunmi_builtin`.
  final String id;

  /// Nama yang ditampilkan ke user.
  final String name;

  final PrinterKind kind;

  const PrinterDevice({
    required this.id,
    required this.name,
    required this.kind,
  });

  @override
  String toString() => 'PrinterDevice($name, $id, ${kind.name})';
}

enum PrintFailureReason {
  permissionDenied,
  bluetoothOff,
  noPrinter,
  connectFailed,
  writeFailed,
  renderFailed,
  paperOut,
}

/// Ketersediaan transport. Bukan `bool`: pemanggil harus bisa membedakan
/// "izin ditolak" dari "Bluetooth mati" dari "tidak ada printer".
sealed class PrintAvailability {
  const PrintAvailability();
}

final class PrinterReady extends PrintAvailability {
  const PrinterReady();
}

final class PrinterUnavailable extends PrintAvailability {
  final PrintFailureReason reason;

  /// Bahasa Indonesia, siap ditampilkan ke user.
  final String message;

  const PrinterUnavailable(this.reason, this.message);
}

sealed class PrintResult {
  const PrintResult();
}

final class PrintSuccess extends PrintResult {
  final int bytesWritten;
  final String printerName;

  const PrintSuccess({required this.bytesWritten, required this.printerName});
}

final class PrintFailure extends PrintResult {
  final PrintFailureReason reason;
  final String message;

  const PrintFailure(this.reason, this.message);
}

/// Lebar kertas thermal, dalam dots (203 dpi → 8 dots/mm).
enum PaperWidth {
  mm58(384),
  mm80(576);

  final int dots;

  const PaperWidth(this.dots);
}

/// Port ke printer. Transport hanya tahu byte, tidak tahu layout badge.
abstract interface class PrinterTransport {
  PrinterKind get kind;

  Future<PrintAvailability> availability();

  Future<List<PrinterDevice>> discover();

  /// Gagal → lempar exception; [PrintService] memetakannya ke `connectFailed`.
  Future<void> connect(PrinterDevice device);

  /// Gagal → lempar exception; dipetakan ke `writeFailed`.
  Future<void> write(Uint8List bytes);

  Future<void> disconnect();
}
