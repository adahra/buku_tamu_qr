import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/layout/badge_layout.dart';
import 'package:hadir/core/models/badge_config.dart';

void main() {
  group('BadgeLayout orientation', () {
    test('landscape dimensions: 90mm width × 54mm height', () {
      expect(BadgeLayout.badgeWidthMm, equals(90));
      expect(BadgeLayout.badgeHeightMm, equals(54));
    });

    test('portrait dimensions: 54mm width × 90mm height', () {
      expect(BadgeLayout.badgeWidth(BadgeOrientation.portrait), equals(54));
      expect(BadgeLayout.badgeHeight(BadgeOrientation.portrait), equals(90));
    });

    test('landscape dp at 1.0 scale ≈ 648 dp (90 × 72 / 25.4)', () {
      expect(
        BadgeLayout.badgeWidthDp(scale: 1.0, o: BadgeOrientation.landscape),
        closeTo(90 * 72 / 25.4, 0.1),
      );
      expect(
        BadgeLayout.badgeHeightDp(scale: 1.0, o: BadgeOrientation.landscape),
        closeTo(54 * 72 / 25.4, 0.1),
      );
    });

    test('portrait dp at 1.0 scale ≈ 389 dp (54 × 72 / 25.4)', () {
      expect(
        BadgeLayout.badgeWidthDp(scale: 1.0, o: BadgeOrientation.portrait),
        closeTo(54 * 72 / 25.4, 0.1),
      );
      expect(
        BadgeLayout.badgeHeightDp(scale: 1.0, o: BadgeOrientation.portrait),
        closeTo(90 * 72 / 25.4, 0.1),
      );
    });

    test('landscape dp at 2.0 scale doubles dimensions', () {
      expect(
        BadgeLayout.badgeWidthDp(scale: 2.0, o: BadgeOrientation.landscape),
        closeTo(180 * 72 / 25.4, 0.1),
      );
      expect(
        BadgeLayout.badgeHeightDp(scale: 2.0, o: BadgeOrientation.landscape),
        closeTo(108 * 72 / 25.4, 0.1),
      );
    });

    test('portrait dp at 2.0 scale doubles dimensions', () {
      expect(
        BadgeLayout.badgeWidthDp(scale: 2.0, o: BadgeOrientation.portrait),
        closeTo(108 * 72 / 25.4, 0.1),
      );
      expect(
        BadgeLayout.badgeHeightDp(scale: 2.0, o: BadgeOrientation.portrait),
        closeTo(180 * 72 / 25.4, 0.1),
      );
    });
  });
}
