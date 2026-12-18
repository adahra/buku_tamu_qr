import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/utils/card_slicer.dart';
import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';

/// Rata-rata luminance 0..255 pada kotak gambar.
double _avgLuminance(img.Image image, int x0, int x1) {
  var sum = 0.0;
  var count = 0;
  for (var y = 0; y < image.height; y += 4) {
    for (var x = x0; x < x1; x += 4) {
      final pixel = image.getPixel(x, y);
      sum += (pixel.r + pixel.g + pixel.b) / 3.0;
      count++;
    }
  }
  return sum / count;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final dpi in [150, 250]) {
    test('render halaman penuh $dpi DPI memuat kolom kanan', () async {
      final doc = await PdfDocument.openFile(
        'tool/83e-11f1-9014-af24f9360c92.pdf',
      );
      addTearDown(doc.dispose);

      final page = doc.pages.first;
      final size = CardSlicer.renderSizeFor(
        pageWidth: page.width,
        pageHeight: page.height,
        dpi: dpi,
      );

      final rendered = await page.render(
        fullWidth: size.width.toDouble(),
        fullHeight: size.height.toDouble(),
      );
      expect(rendered, isNotNull);
      if (rendered == null) return;
      addTearDown(rendered.dispose);

      final image = img.Image.fromBytes(
        width: rendered.width,
        height: rendered.height,
        bytes: rendered.pixels.buffer,
        order: img.ChannelOrder.bgra,
      );

      // Halaman cetak: kolom kiri dan kanan sama-sama berisi kartu.
      final left = _avgLuminance(image, 0, image.width ~/ 2);
      final right = _avgLuminance(image, image.width ~/ 2, image.width);
      expect(
        right,
        lessThan(250),
        reason: 'kolom kanan kosong (rata-rata $right) → render terpotong',
      );
      expect((left - right).abs(), lessThan(40));
    });
  }
}
