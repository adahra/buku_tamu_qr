import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/presentation/widgets/badge_settings_column.dart';

void main() {
  late BadgeConfig captured;

  Widget buildWidget({required BadgeConfig config}) {
    captured = config;
    return BadgeSettingsColumn(
      config: config,
      onUpdateConfig: (c) => captured = c,
      logoBytes: null,
      logoName: null,
      onPickLogo: () {},
      onRemoveLogo: () {},
      onPickBackground: () {},
      onRemoveBackground: () {},
      onPreviewCard: () {},
    );
  }

  setUp(() {
    captured = const BadgeConfig();
  });

  testWidgets('renders 10 sliders incl. position dan font size', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Material(child: buildWidget(config: const BadgeConfig())),
          ),
        ),
      ),
    );

    final sliders = tester.widgetList<Slider>(find.byType(Slider));
    expect(sliders, hasLength(10));

    final namaSlider = sliders.firstWhere(
      (s) => s.value == 0.24,
      orElse: () => throw StateError('nama slider not found'),
    );
    expect(namaSlider.min, 0.0);
    expect(namaSlider.max, 1.0);
    expect(namaSlider.divisions, 10);

    namaSlider.onChanged!(0.7);
    expect(captured.namaVerticalPercent, 0.7);

    expect(sliders.any((s) => s.value == 0.64), isTrue);

    final namaFontSlider = sliders.firstWhere(
      (s) => s.value == 14,
      orElse: () => throw StateError('nama font slider not found'),
    );
    namaFontSlider.onChanged!(18);
    expect(captured.namaFontSize, 18);
  });
}
