import 'package:material_ui/material_ui.dart';

/// Preset background kartu QR. [assetPath] null berarti tanpa background.
enum BadgeBackgroundPreset {
  none('Tanpa', null),
  batik('Batik', 'assets/backgrounds/batik.png'),
  floral('Floral', 'assets/backgrounds/floral.png'),
  geometric('Geometris', 'assets/backgrounds/geometric.png');

  const BadgeBackgroundPreset(this.label, this.assetPath);

  final String label;
  final String? assetPath;
}

class BadgeConfig {
  /// Logo event sebagai base64 dari bytes gambar (persisten antar sesi).
  final String? logoBase64;
  final bool showLogo;
  final BadgeBackgroundPreset backgroundPreset;
  final String? backgroundBase64;
  final double backgroundOpacity;
  final String eventName;
  final bool showNama;
  final bool showInstansi;
  final bool showNoMeja;
  final bool showQrCode;
  final double qrSizePercent; // 0.0 - 1.0 of badge width
  final EdgeInsets margins; // inner margins
  final TextAlign textAlign;
  final double qrHorizontalPercent; // 0.0 - 1.0 (0=kiri, 0.5=tengah, 1=kanan)
  final double qrVerticalPercent; // 0.0 - 1.0 (0=atas, 0.5=tengah, 1=bawah)

  const BadgeConfig({
    this.logoBase64,
    this.showLogo = true,
    this.backgroundPreset = BadgeBackgroundPreset.none,
    this.backgroundBase64,
    this.backgroundOpacity = 0.25,
    this.eventName = 'Event',
    this.showNama = true,
    this.showInstansi = true,
    this.showNoMeja = true,
    this.showQrCode = true,
    this.qrSizePercent = 0.35,
    this.margins = const EdgeInsets.all(8),
    this.textAlign = TextAlign.center,
    this.qrHorizontalPercent = 0.5,
    this.qrVerticalPercent = 0.8,
  });

  BadgeConfig copyWith({
    Object? logoBase64 = const _Unset(),
    bool? showLogo,
    BadgeBackgroundPreset? backgroundPreset,
    Object? backgroundBase64 = const _Unset(),
    double? backgroundOpacity,
    Object? eventName = const _Unset(),
    bool? showNama,
    bool? showInstansi,
    bool? showNoMeja,
    bool? showQrCode,
    double? qrSizePercent,
    EdgeInsets? margins,
    TextAlign? textAlign,
    double? qrHorizontalPercent,
    double? qrVerticalPercent,
  }) {
    return BadgeConfig(
      logoBase64: logoBase64 is _Unset
          ? this.logoBase64
          : logoBase64 as String?,
      showLogo: showLogo ?? this.showLogo,
      backgroundPreset: backgroundPreset ?? this.backgroundPreset,
      backgroundBase64: backgroundBase64 is _Unset
          ? this.backgroundBase64
          : backgroundBase64 as String?,
      backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
      eventName: eventName is _Unset ? this.eventName : eventName as String,
      showNama: showNama ?? this.showNama,
      showInstansi: showInstansi ?? this.showInstansi,
      showNoMeja: showNoMeja ?? this.showNoMeja,
      showQrCode: showQrCode ?? this.showQrCode,
      qrSizePercent: qrSizePercent ?? this.qrSizePercent,
      margins: margins ?? this.margins,
      textAlign: textAlign ?? this.textAlign,
      qrHorizontalPercent: qrHorizontalPercent ?? this.qrHorizontalPercent,
      qrVerticalPercent: qrVerticalPercent ?? this.qrVerticalPercent,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BadgeConfig &&
          runtimeType == other.runtimeType &&
          logoBase64 == other.logoBase64 &&
          showLogo == other.showLogo &&
          backgroundPreset == other.backgroundPreset &&
          backgroundBase64 == other.backgroundBase64 &&
          backgroundOpacity == other.backgroundOpacity &&
          eventName == other.eventName &&
          showNama == other.showNama &&
          showInstansi == other.showInstansi &&
          showNoMeja == other.showNoMeja &&
          showQrCode == other.showQrCode &&
          qrSizePercent == other.qrSizePercent &&
          margins == other.margins &&
          textAlign == other.textAlign &&
          qrHorizontalPercent == other.qrHorizontalPercent &&
          qrVerticalPercent == other.qrVerticalPercent;

  @override
  int get hashCode => Object.hash(
    logoBase64,
    showLogo,
    backgroundPreset,
    backgroundBase64,
    backgroundOpacity,
    eventName,
    showNama,
    showInstansi,
    showNoMeja,
    showQrCode,
    qrSizePercent,
    margins,
    textAlign,
    qrHorizontalPercent,
    qrVerticalPercent,
  );

  @override
  String toString() =>
      'BadgeConfig(logoBase64: ${logoBase64 != null}, showLogo: $showLogo, backgroundPreset: $backgroundPreset, backgroundBase64: ${backgroundBase64 != null}, backgroundOpacity: $backgroundOpacity, eventName: $eventName, showNama: $showNama, showInstansi: $showInstansi, showNoMeja: $showNoMeja, showQrCode: $showQrCode, qrSizePercent: $qrSizePercent, qrHorizontalPercent: $qrHorizontalPercent, qrVerticalPercent: $qrVerticalPercent)';
}

class _Unset {
  const _Unset();
}

/// Registry of built-in badge design presets. Pure config factory, no IO.
class BadgePreset {
  static const List<String> names = [
    'Pernikahan Classic',
    'Seminar Corporate',
    'Ultah Minimalis',
  ];

  static BadgeConfig fromName(String name) => switch (name) {
    'Pernikahan Classic' => const BadgeConfig(
      eventName: 'Pernikahan Classic',
      qrSizePercent: 0.30,
      margins: EdgeInsets.all(10),
      textAlign: TextAlign.center,
    ),
    'Seminar Corporate' => const BadgeConfig(
      eventName: 'Seminar Corporate',
      qrSizePercent: 0.35,
      margins: EdgeInsets.all(8),
      textAlign: TextAlign.start,
    ),
    'Ultah Minimalis' => const BadgeConfig(
      eventName: 'Ultah Minimalis',
      qrSizePercent: 0.40,
      margins: EdgeInsets.all(6),
      textAlign: TextAlign.center,
    ),
    _ => const BadgeConfig(),
  };
}
