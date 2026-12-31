import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

import 'package:hadir/core/constants/app_strings.dart';

import 'app_bootstrap.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('On-device: navigasi & smoke layar', () {
    testWidgets('tab Tamu/Statistik/Lainnya', (tester) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());

      expect(find.text('Registrasi Tamu'), findsOneWidget);

      await tester.tap(find.text('Statistik').last);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.statsTitle), findsOneWidget);

      await tester.tap(find.text('Lainnya').last);
      await tester.pumpAndSettle();
      expect(find.text('Impor CSV'), findsOneWidget);

      await tester.tap(find.text('Tamu').last);
      await tester.pumpAndSettle();
      expect(find.text('Registrasi Tamu'), findsOneWidget);
    });

    testWidgets('buka layar dari More: tools/help/badge/pin/printer/import', (
      tester,
    ) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());
      final router = GoRouter.of(tester.element(find.byType(Navigator).first));

      Future<void> openAndBack(String route, Finder expected) async {
        router.push(route);
        await tester.pumpAndSettle();
        expect(expected, findsWidgets);
        router.pop();
        await tester.pumpAndSettle();
      }

      await openAndBack('/tools', find.text(AppStrings.toolsTitle));
      await openAndBack('/help', find.text('Bantuan'));
      await openAndBack('/badge-designer', find.text(AppStrings.badgeTitle));
      await openAndBack('/pin-change', find.text(AppStrings.pinChangeTitle));
      await openAndBack('/printer', find.text('Pengaturan Printer'));
      await openAndBack('/csv-import', find.text(AppStrings.importTitle));
    });

    testWidgets('More screen menampilkan menu utama', (tester) async {
      final db = await pumpTestApp(tester);
      addTearDown(() => db.close());

      await tester.tap(find.text('Lainnya').last);
      await tester.pumpAndSettle();

      expect(find.text('Impor CSV'), findsOneWidget);
      expect(find.text('Desain Badge'), findsOneWidget);

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Alat'),
        200,
        scrollable: scrollable,
      );
      expect(find.text('Alat'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('FAQ & Bantuan'),
        200,
        scrollable: scrollable,
      );
      expect(find.text('FAQ & Bantuan'), findsOneWidget);
      expect(find.text('Kirim Masukan'), findsOneWidget);
    });
  });
}
