import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Wraps [dart:io] file operations so UI layers stay platform-agnostic.
class FileService {
  const FileService();

  Future<bool> exists(String path) async {
    return await File(path).exists();
  }

  Future<List<int>?> readAsBytes(String path) async {
    try {
      return await File(path).readAsBytes();
    } catch (e) {
      debugPrint('FileService.readAsBytes error: $e');
      return null;
    }
  }

  Future<bool> writeAsBytes(String path, List<int> bytes) async {
    try {
      final file = File(path);
      await file.writeAsBytes(bytes);
      return true;
    } catch (e) {
      debugPrint('FileService.writeAsBytes error: $e');
      return false;
    }
  }

  /// Folder kerja menu Alat. [dirName] opsional untuk sub-folder per ekspor.
  /// Mengembalikan root bila [dirName] gagal dibuat (pemanggil tetap harus
  /// memeriksa hasil `writeAsBytes`).
  Future<String> toolsDir({String? dirName}) async {
    final base = await getApplicationDocumentsDirectory();
    final root = p.join(base.path, 'Hadir', 'alat');
    final path = dirName == null ? root : p.join(root, dirName);
    return await createDir(path) ?? root;
  }

  Future<String?> createDir(String path) async {
    try {
      await Directory(path).create(recursive: true);
      return path;
    } catch (e) {
      debugPrint('FileService.createDir error: $e');
      return null;
    }
  }

  Future<bool> delete(String path) async {
    try {
      await File(path).delete();
      return true;
    } catch (e) {
      debugPrint('FileService.delete error: $e');
      return false;
    }
  }
}
