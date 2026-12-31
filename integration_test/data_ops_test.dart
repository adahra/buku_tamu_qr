import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:hadir/core/constants/app_info.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/backup_service.dart';
import 'package:hadir/domain/models/qr_payload.dart';

import 'app_bootstrap.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('On-device: data ops', () {
    testWidgets('stats menampilkan angka sesuai data', (tester) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Navigator).first),
      );
      final repo = container.read(guestRepositoryProvider);
      await repo.upsertFromQr(
        QrPayload(id: 'st1', nama: 'Hadir Satu', kehadiran: true),
      );
      await repo.upsertFromQr(
        QrPayload(id: 'st2', nama: 'Tidak Satu', kehadiran: false),
      );
      refreshGuestData(container);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Statistik').last);
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.statsTitle), findsOneWidget);
      expect(find.text('2'), findsWidgets); // total
    });

    testWidgets('backup → restore memulihkan data (alur repo on-device)', (
      tester,
    ) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Navigator).first),
      );
      final repo = container.read(guestRepositoryProvider);
      final appDb = container.read(databaseProvider);
      await repo.upsertFromQr(QrPayload(id: 'b1', nama: 'Backup A'));
      await repo.upsertFromQr(QrPayload(id: 'b2', nama: 'Backup B'));

      final guests = await repo.getAllGuestRows();
      final settings = await repo.getAllSettingRows();
      final json = buildBackupJson(
        appVersion: kAppVersion,
        schemaVersion: appDb.schemaVersion,
        guests: guests,
        settings: settings,
      );
      expect(json, contains('Backup A'));

      await repo.deleteAll();
      final payload = parseBackupJson(json);
      await repo.restoreFromBackup(payload);

      refreshGuestData(container);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tamu').last);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 300));
      await tester.pumpAndSettle();

      expect(find.text('Backup A'), findsOneWidget);
      expect(find.text('Backup B'), findsOneWidget);
    });

    testWidgets('hapus semua data via More → dialog konfirmasi', (
      tester,
    ) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Navigator).first),
      );
      final repo = container.read(guestRepositoryProvider);
      await repo.upsertFromQr(QrPayload(id: 'c1', nama: 'Akan Dihapus'));
      refreshGuestData(container);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Lainnya').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Kosongkan Semua Data'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Kosongkan Semua Data'));
      await tester.pumpAndSettle();

      // Gerbang PIN dulu (default 123456)
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '123456');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Lanjut'));
      await tester.pumpAndSettle();
      // ignore: avoid_print
      print('TEXTS: ' + tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).where((d) => d != null).join(' | '));

      expect(find.text(AppStrings.clearAllTitle), findsOneWidget);
      await tester.tap(
        find.widgetWithText(FilledButton, AppStrings.clearAllConfirmLabel),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tamu').last);
      await tester.pumpAndSettle();
      expect(find.text('Akan Dihapus'), findsNothing);
    });
  });
}
