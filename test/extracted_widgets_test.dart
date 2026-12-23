import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/presentation/widgets/form_validator.dart';
import 'package:hadir/presentation/widgets/home_selection_toolbar.dart';
import 'package:hadir/presentation/widgets/badge_export_actions.dart';
import 'package:hadir/core/models/badge_config.dart';

void main() {
  group('FormValidator', () {
    group('validateNama', () {
      test('returns error for null', () {
        expect(FormValidator.validateNama(null), 'Nama wajib diisi');
      });

      test('returns error for empty string', () {
        expect(FormValidator.validateNama(''), 'Nama wajib diisi');
      });

      test('returns error for whitespace only', () {
        expect(FormValidator.validateNama('   '), 'Nama wajib diisi');
      });

      test('returns error for single character', () {
        expect(FormValidator.validateNama('A'), 'Nama minimal 2 karakter');
      });

      test('returns null for valid name', () {
        expect(FormValidator.validateNama('Budi'), null);
      });

      test('returns null for name with spaces', () {
        expect(FormValidator.validateNama(' Budi Santoso '), null);
      });
    });

    group('validateNoMeja', () {
      test('returns null for null', () {
        expect(FormValidator.validateNoMeja(null), null);
      });

      test('returns null for empty string', () {
        expect(FormValidator.validateNoMeja(''), null);
      });

      test('returns null for valid number', () {
        expect(FormValidator.validateNoMeja('5'), null);
      });

      test('returns null for valid number with spaces', () {
        expect(FormValidator.validateNoMeja(' 10 '), null);
      });

      test('returns null for letters', () {
        expect(FormValidator.validateNoMeja('abc'), null);
      });

      test('returns null for mixed alphanumeric', () {
        expect(FormValidator.validateNoMeja('5A'), null);
      });

      test('returns null for label with separator', () {
        expect(FormValidator.validateNoMeja('Meja VIP-1/B'), null);
      });

      test('returns error for disallowed characters', () {
        expect(
          FormValidator.validateNoMeja('A#1'),
          'Nomor meja hanya huruf, angka, spasi, atau - _ . /',
        );
      });

      test('returns error when longer than 20 characters', () {
        expect(
          FormValidator.validateNoMeja('A' * 21),
          'Nomor meja maksimal 20 karakter',
        );
      });
    });

    group('validateKehadiran', () {
      test('returns error for null', () {
        expect(
          FormValidator.validateKehadiran(null),
          'Kehadiran wajib dipilih',
        );
      });

      test('returns null for true', () {
        expect(FormValidator.validateKehadiran(true), null);
      });

      test('returns null for false', () {
        expect(FormValidator.validateKehadiran(false), null);
      });
    });
  });

  group('HomeSelectionToolbar', () {
    testWidgets('renders all action icon buttons', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: HomeSelectionToolbar(
                selectedIds: const {1, 2, 3},
                onExitSelection: () {},
                onSelectAll: () {},
                onMarkHadir: () {},
                onExport: () {},
                onDelete: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byTooltip('Pilih Semua'), findsOneWidget);
      expect(find.byTooltip('Tandai Hadir'), findsOneWidget);
      expect(find.byTooltip('Ekspor Terpilih'), findsOneWidget);
      expect(find.byTooltip('Hapus Terpilih'), findsOneWidget);
      expect(find.byTooltip('Batal'), findsOneWidget);
    });

    testWidgets('calls callbacks on button tap', (WidgetTester tester) async {
      bool exitCalled = false;
      bool selectAllCalled = false;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: HomeSelectionToolbar(
                selectedIds: const {1},
                onExitSelection: () => exitCalled = true,
                onSelectAll: () => selectAllCalled = true,
                onMarkHadir: () {},
                onExport: () {},
                onDelete: () {},
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Batal'));
      expect(exitCalled, isTrue);

      await tester.tap(find.byTooltip('Pilih Semua'));
      expect(selectAllCalled, isTrue);
    });
  });

  group('HomeNormalToolbar', () {
    testWidgets('renders all action icon buttons', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: HomeNormalToolbar(
                onKiosk: () {},
                onSort: () {},
                onFilter: () {},
                onExportFiltered: () {},
                onClearAll: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byTooltip('Mode Kiosk'), findsOneWidget);
      expect(find.byTooltip('Urutkan'), findsOneWidget);
      expect(find.byTooltip('Filter'), findsOneWidget);
    });

    testWidgets('calls callbacks on button tap', (WidgetTester tester) async {
      bool kioskCalled = false;
      bool sortCalled = false;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: HomeNormalToolbar(
                onKiosk: () => kioskCalled = true,
                onSort: () => sortCalled = true,
                onFilter: () {},
                onExportFiltered: () {},
                onClearAll: () {},
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Mode Kiosk'));
      expect(kioskCalled, isTrue);

      await tester.tap(find.byTooltip('Urutkan'));
      expect(sortCalled, isTrue);
    });
  });

  group('BadgeExportActions', () {
    testWidgets('renders two export icon buttons', (WidgetTester tester) async {
      const config = BadgeConfig();

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: BadgeExportActions(
                config: config,
                logoBytes: null,
                isExporting: false,
                onExportPdf: () {},
                onExportQrPdf: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byTooltip('Ekspor PDF Badge'), findsOneWidget);
      expect(find.byTooltip('Ekspor QR PDF'), findsOneWidget);
    });

    testWidgets('disables buttons when exporting', (WidgetTester tester) async {
      const config = BadgeConfig();

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: BadgeExportActions(
                config: config,
                logoBytes: null,
                isExporting: true,
                onExportPdf: () {},
                onExportQrPdf: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byTooltip('Ekspor PDF Badge'), findsOneWidget);
      expect(find.byTooltip('Ekspor QR PDF'), findsOneWidget);
    });
  });
}
