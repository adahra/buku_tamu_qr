import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/services/file_service.dart';
import 'package:path/path.dart' as p;

void main() {
  test('createDir membuat folder baru secara rekursif', () async {
    const service = FileService();
    final base = Directory.systemTemp.createTempSync('hadir_tools_');
    addTearDown(() => base.deleteSync(recursive: true));

    final target = p.join(base.path, 'Hadir', 'alat');
    final result = await service.createDir(target);

    expect(result, target);
    expect(Directory(target).existsSync(), isTrue);
  });

  test('createDir mengembalikan null bila path tidak bisa dibuat', () async {
    const service = FileService();
    final base = Directory.systemTemp.createTempSync('hadir_tools_');
    addTearDown(() => base.deleteSync(recursive: true));
    final blocker = File(p.join(base.path, 'blocked'))..writeAsStringSync('x');

    final result = await service.createDir(p.join(blocker.path, 'sub'));

    expect(result, isNull);
  });
}
