import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:hadir/core/providers.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/presentation/screens/stats_screen.dart';

void main() {
  testWidgets('tap baris instansi membuka bottom sheet detail', (tester) async {
    final guest = GuestModel(
      id: 1,
      qrPayload: '{}',
      nama: 'Zara',
      instansi: 'PT ABC',
      noMeja: '5',
      kehadiran: true,
      scannedAt: DateTime(2024),
      createdAt: DateTime(2024),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          statsProvider.overrideWith(
            (ref) async => (
              total: 1,
              hadir: 1,
              tidak: 0,
              rate: 100.0,
              peakHour: null,
              todayCount: 1,
              thisWeekCount: 1,
              uniqueInstansiCount: 1,
            ),
          ),
          statsByInstansiProvider.overrideWith(
            (ref) async => {
              'PT ABC': (total: 1, hadir: 1, tidak: 0, rate: 100.0),
            },
          ),
          hourlyScanCountProvider.overrideWith((ref) async => <int, int>{}),
          instansiGuestsProvider.overrideWith((ref, instansi) async => [guest]),
        ],
        child: const MaterialApp(home: StatsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PT ABC'), findsOneWidget);
    await tester.ensureVisible(find.text('PT ABC'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PT ABC'));
    await tester.pumpAndSettle();

    expect(find.text('Hadir (1)'), findsOneWidget);
    expect(find.text('Tidak Hadir (0)'), findsOneWidget);
    expect(find.text('Zara'), findsOneWidget);
  });
}
