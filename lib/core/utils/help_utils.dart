/// Builds pre-filled feedback message for support email/share.
String buildFeedbackMessage({
  required String version,
  required String operatingSystem,
  int? guestCount,
}) {
  final buffer = StringBuffer()
    ..writeln('Halo tim Hadir,')
    ..writeln()
    ..writeln('Saya ingin menyampaikan masukan:')
    ..writeln()
    ..writeln('---')
    ..writeln('Info perangkat (otomatis):')
    ..writeln('- Versi app: $version')
    ..writeln('- OS: $operatingSystem');
  if (guestCount != null) {
    buffer.writeln('- Jumlah tamu di perangkat: $guestCount');
  }
  buffer.writeln('---');
  return buffer.toString();
}
