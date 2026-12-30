import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/utils/badge_background.dart';

void main() {
  test('gambar sendiri (base64) menang atas preset', () async {
    final bytes = await resolveBackgroundBytes(
      const BadgeConfig(
        backgroundPreset: BadgeBackgroundPreset.batik,
        backgroundBase64: 'AQID',
      ),
    );
    expect(bytes, [1, 2, 3]);
  });

  test('base64 tidak valid diabaikan', () async {
    final bytes = await resolveBackgroundBytes(
      const BadgeConfig(backgroundBase64: 'bukan-base64!!'),
    );
    expect(bytes, isNull);
  });

  test('tanpa preset dan tanpa gambar -> null', () async {
    expect(await resolveBackgroundBytes(const BadgeConfig()), isNull);
  });

  test('preset memuat aset yang dideklarasikan', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await resolveBackgroundBytes(
      const BadgeConfig(backgroundPreset: BadgeBackgroundPreset.floral),
    );
    expect(bytes, isNotNull);
    expect(bytes!.isNotEmpty, isTrue);
    expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]); // signature PNG
  });

  test('preset templatePortrait memuat aset PNG valid', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await resolveBackgroundBytes(
      const BadgeConfig(
        backgroundPreset: BadgeBackgroundPreset.templatePortrait,
      ),
    );
    expect(bytes, isNotNull);
    expect(bytes!.isNotEmpty, isTrue);
    expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]); // signature PNG
  });
}
