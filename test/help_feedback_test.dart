import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/utils/help_utils.dart';

void main() {
  test('feedback text includes version, os, guest count', () {
    final msg = buildFeedbackMessage(
      version: '1.0.0+1',
      operatingSystem: 'Android',
      guestCount: 42,
    );
    expect(msg, contains('1.0.0+1'));
    expect(msg, contains('Android'));
    expect(msg, contains('42'));
  });

  test('feedback text omits guest count when null', () {
    final msg = buildFeedbackMessage(
      version: '1.0.0+1',
      operatingSystem: 'Android',
    );
    expect(msg, contains('1.0.0+1'));
    expect(msg, contains('Android'));
    expect(msg, isNot(contains('Jumlah tamu')));
  });
}
