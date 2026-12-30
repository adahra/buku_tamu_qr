import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';

void main() {
  test('BadgePreset names list has 4 presets', () {
    expect(BadgePreset.names.length, 4);
    expect(BadgePreset.names, contains('Pernikahan Classic'));
    expect(BadgePreset.names, contains('Template Portrait'));
  });
  test('fromName returns config for known preset', () {
    final c = BadgePreset.fromName('Pernikahan Classic');
    expect(c.eventName, 'Pernikahan Classic');
    expect(c.qrSizePercent, 0.30);
  });
  test('fromName returns default for unknown', () {
    final c = BadgePreset.fromName('Bukan Ada');
    expect(c.eventName, 'Event');
  });
  test(
    'Template Portrait menempatkan QR di kotak putih dan teks di atasnya',
    () {
      final c = BadgePreset.fromName('Template Portrait');
      expect(c.badgeOrientation, BadgeOrientation.portrait);
      expect(c.qrVerticalPercent, 0.75);
      expect(c.qrHorizontalPercent, 0.5);
      expect(c.namaVerticalPercent, lessThan(c.instansiVerticalPercent));
      expect(c.instansiVerticalPercent, lessThan(c.noMejaVerticalPercent));
      expect(c.noMejaVerticalPercent, lessThan(0.45));
    },
  );
}
