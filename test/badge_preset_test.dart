import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';

void main() {
  test('BadgePreset names list has 3 presets', () {
    expect(BadgePreset.names.length, 3);
    expect(BadgePreset.names, contains('Pernikahan Classic'));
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
}
