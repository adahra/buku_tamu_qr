import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';

void main() {
  group('BadgeConfig defaults', () {
    test('posisi vertikal bawaan nama/instansi/no meja', () {
      const c = BadgeConfig();
      expect(c.namaVerticalPercent, 0.24);
      expect(c.instansiVerticalPercent, 0.50);
      expect(c.noMejaVerticalPercent, 0.64);
    });

    test('qr horizontal/vertikal bawaan', () {
      const c = BadgeConfig();
      expect(c.qrHorizontalPercent, 0.5);
      expect(c.qrVerticalPercent, 0.8);
    });

    test('copyWith captures new values', () {
      const c = BadgeConfig();
      final copy = c.copyWith(
        namaVerticalPercent: 0.4,
        instansiVerticalPercent: 0.7,
        noMejaVerticalPercent: 0.9,
        qrHorizontalPercent: 0.1,
        qrVerticalPercent: 0.3,
      );
      expect(copy.namaVerticalPercent, 0.4);
      expect(copy.instansiVerticalPercent, 0.7);
      expect(copy.noMejaVerticalPercent, 0.9);
      expect(copy.qrHorizontalPercent, 0.1);
      expect(copy.qrVerticalPercent, 0.3);
      // asli tidak berubah
      expect(c.namaVerticalPercent, 0.24);
    });

    test('equals/hashCode reflect new fields', () {
      const a = BadgeConfig(namaVerticalPercent: 0.3);
      const b = BadgeConfig(namaVerticalPercent: 0.3);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      const c = BadgeConfig(namaVerticalPercent: 0.31);
      expect(a, isNot(equals(c)));
    });

    test('built-in preset does not set new fields -> default', () {
      final c = BadgePreset.fromName('Pernikahan Classic');
      expect(c.namaVerticalPercent, 0.24);
      expect(c.instansiVerticalPercent, 0.50);
      expect(c.noMejaVerticalPercent, 0.64);
    });

    test('ukuran font bawaan dan copyWith', () {
      const c = BadgeConfig();
      expect(c.namaFontSize, 14);
      expect(c.instansiFontSize, 10);
      expect(c.noMejaFontSize, 10);

      final copy = c.copyWith(
        namaFontSize: 18,
        instansiFontSize: 12,
        noMejaFontSize: 9,
      );
      expect(copy.namaFontSize, 18);
      expect(copy.instansiFontSize, 12);
      expect(copy.noMejaFontSize, 9);
      expect(copy, isNot(equals(c)));
      expect(c.namaFontSize, 14);
    });
  });
}
