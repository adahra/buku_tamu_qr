import 'dart:io';

import 'package:flutter/foundation.dart';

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
