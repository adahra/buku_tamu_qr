import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:hadir/core/models/badge_config.dart';

/// Resolusi gambar background kartu QR.
/// Prioritas: gambar sendiri (base64) > preset (asset) > null.
Future<Uint8List?> resolveBackgroundBytes(BadgeConfig config) async {
  final custom = config.backgroundBase64;
  if (custom != null && custom.isNotEmpty) {
    try {
      final bytes = base64Decode(custom);
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  final path = config.backgroundPreset.assetPath;
  if (path == null) return null;
  try {
    final data = await rootBundle.load(path);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    return null;
  }
}
