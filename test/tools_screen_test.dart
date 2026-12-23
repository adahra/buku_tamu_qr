import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/presentation/screens/tools_screen.dart';

void main() {
  GoRouter buildRouter() => GoRouter(
    initialLocation: '/tools',
    routes: [
      GoRoute(path: '/tools', builder: (_, _) => const ToolsScreen()),
      GoRoute(
        path: '/tools/csv-convert',
        builder: (_, _) => const Scaffold(body: Text('csv-page')),
      ),
      GoRoute(
        path: '/tools/pdf-extract',
        builder: (_, _) => const Scaffold(body: Text('pdf-page')),
      ),
    ],
  );

  testWidgets('menampilkan dua sub-menu', (tester) async {
    await tester.pumpWidget(MaterialApp.router(routerConfig: buildRouter()));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.toolsCsvTitle), findsOneWidget);
    expect(find.text(AppStrings.toolsPdfTitle), findsOneWidget);
  });

  testWidgets('membuka konversi CSV', (tester) async {
    await tester.pumpWidget(MaterialApp.router(routerConfig: buildRouter()));
    await tester.pumpAndSettle();

    await tester.tap(find.text(AppStrings.toolsCsvTitle));
    await tester.pumpAndSettle();

    expect(find.text('csv-page'), findsOneWidget);
  });

  testWidgets('membuka ekstrak gambar kartu', (tester) async {
    await tester.pumpWidget(MaterialApp.router(routerConfig: buildRouter()));
    await tester.pumpAndSettle();

    await tester.tap(find.text(AppStrings.toolsPdfTitle));
    await tester.pumpAndSettle();

    expect(find.text('pdf-page'), findsOneWidget);
  });
}
