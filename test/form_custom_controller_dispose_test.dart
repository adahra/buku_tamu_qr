import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/native.dart';

import 'package:hadir/core/providers.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/custom_field_config.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/main.dart';
import 'package:hadir/presentation/screens/form_screen.dart';

void main() {
  testWidgets('FormScreen with custom fields disposes without used-after-disposed',
      (WidgetTester tester) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final repo = GuestRepository(database);

    // Seed custom field config sebelum notifier menginisialisasi.
    await repo.setSetting(
      kCustomFieldConfigKey,
      jsonEncode([
        const CustomFieldConfig(
          key: 'noHp',
          label: 'No HP',
          type: CustomFieldType.text,
          required: true,
          options: [],
        ).toJson(),
      ]),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          guestRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    final router = GoRouter.of(tester.element(find.text('Registrasi Tamu')));
    router.go(
      '/form',
      extra: {
        'qrPayload': QrPayload(id: 'TAMU-001', nama: 'Budi'),
        'kioskMode': false,
      },
    );
    await tester.pumpAndSettle();

    expect(find.byType(FormScreen), findsOneWidget);
    expect(find.text('No HP *'), findsOneWidget);

    // Dispose form (navigate away) — harus tidak melempar used-after-disposed pada controller kustom.
    router.go('/');
    await tester.pumpAndSettle();

    await database.close();
  });
}