import 'dart:convert';

import 'package:hadir/data/database/app_database.dart';

class BackupPayload {
  final List<Guest> guests;
  final List<AppSetting> settings;
  final String appVersion;
  final int schemaVersion;

  const BackupPayload({
    required this.guests,
    required this.settings,
    required this.appVersion,
    required this.schemaVersion,
  });
}

String buildBackupJson({
  required String appVersion,
  required int schemaVersion,
  required List<Guest> guests,
  required List<AppSetting> settings,
}) {
  return jsonEncode({
    'format': 'hadir_backup',
    'formatVersion': 1,
    'appVersion': appVersion,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'schemaVersion': schemaVersion,
    'guests': guests
        .map(
          (g) => {
            'qrPayload': g.qrPayload,
            'nama': g.nama,
            'instansi': g.instansi,
            'noMeja': g.noMeja,
            'kehadiran': g.kehadiran,
            'idUnik': g.idUnik,
            'checkinAt': g.checkinAt,
            'scannedAt': g.scannedAt,
            'createdAt': g.createdAt,
            'customFields': g.customFields,
          },
        )
        .toList(),
    'appSettings': settings
        .map((s) => {'key': s.key, 'value': s.value})
        .toList(),
  });
}

BackupPayload parseBackupJson(String json) {
  final decoded = jsonDecode(json);
  if (decoded is! Map) {
    throw const FormatException('Backup harus berupa object JSON');
  }
  if (decoded['format'] != 'hadir_backup') {
    throw const FormatException('Format backup tidak dikenal');
  }
  if (decoded['formatVersion'] != 1) {
    throw const FormatException('Versi format backup tidak didukung');
  }
  final guestsRaw = decoded['guests'];
  final settingsRaw = decoded['appSettings'];
  if (guestsRaw is! List || settingsRaw is! List) {
    throw const FormatException('Field guests/appSettings tidak valid');
  }

  final seenQr = <String>{};
  final guests = <Guest>[];
  for (final item in guestsRaw) {
    if (item is! Map) throw const FormatException('Item guest tidak valid');
    final qr = item['qrPayload'];
    final nama = item['nama'];
    final scannedAt = item['scannedAt'];
    final createdAt = item['createdAt'];
    if (qr is! String ||
        nama is! String ||
        scannedAt is! int ||
        createdAt is! int) {
      throw const FormatException('Field guest wajib tidak lengkap');
    }
    if (!seenQr.add(qr)) {
      throw FormatException('qrPayload duplikat dalam backup: $qr');
    }
    final customFields = item['customFields'];
    final idUnikRaw = item['idUnik'];
    final idUnik = idUnikRaw is String && idUnikRaw.isNotEmpty
        ? idUnikRaw
        : null;
    final checkinAtRaw = item['checkinAt'];
    final checkinAt = checkinAtRaw is int ? checkinAtRaw : null;
    guests.add(
      Guest(
        id: 0,
        qrPayload: qr,
        nama: nama,
        instansi: item['instansi'] as String?,
        noMeja: item['noMeja'] as String?,
        kehadiran: item['kehadiran'] as bool?,
        idUnik: idUnik,
        checkinAt: checkinAt,
        scannedAt: scannedAt,
        createdAt: createdAt,
        customFields: customFields is String ? customFields : '{}',
      ),
    );
  }

  final settings = <AppSetting>[];
  for (final item in settingsRaw) {
    if (item is! Map) throw const FormatException('Item setting tidak valid');
    final key = item['key'];
    final value = item['value'];
    if (key is! String || value is! String) {
      throw const FormatException('Field setting tidak valid');
    }
    settings.add(AppSetting(key: key, value: value));
  }

  return BackupPayload(
    guests: guests,
    settings: settings,
    appVersion: decoded['appVersion'] is String
        ? decoded['appVersion'] as String
        : '',
    schemaVersion: decoded['schemaVersion'] is int
        ? decoded['schemaVersion'] as int
        : 0,
  );
}
