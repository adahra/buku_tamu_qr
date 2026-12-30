import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/presentation/widgets/instansi_detail_sheet.dart';

GuestModel guest(int id, String nama, {String? noMeja, bool? hadir}) =>
    GuestModel(
      id: id,
      qrPayload: '{}',
      nama: nama,
      instansi: 'PT ABC',
      noMeja: noMeja,
      kehadiran: hadir,
      scannedAt: DateTime(2024),
      createdAt: DateTime(2024),
    );

void main() {
  testWidgets('menampilkan tamu Hadir dan Tidak Hadir', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          instansiGuestsProvider.overrideWith(
            (ref, instansi) async => [
              guest(1, 'Zara', noMeja: '5', hadir: true),
              guest(2, 'Budi', noMeja: null, hadir: false),
              guest(3, 'Ani', hadir: null),
            ],
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InstansiDetailSheet(instansi: 'PT ABC')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hadir (1)'), findsOneWidget);
    expect(find.text('Tidak Hadir (2)'), findsOneWidget);
    expect(find.text('Zara'), findsOneWidget);
    expect(find.text('Budi'), findsOneWidget);
    expect(find.text('Ani'), findsOneWidget);
    expect(find.text('Meja 5'), findsOneWidget);
  });

  testWidgets('menampilkan pesan kosong bila tidak ada tamu', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          instansiGuestsProvider.overrideWith((ref, instansi) async => []),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InstansiDetailSheet(instansi: 'CV Kosong')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Belum ada yang hadir'), findsOneWidget);
    expect(find.text('Semua sudah hadir'), findsOneWidget);
  });
}
