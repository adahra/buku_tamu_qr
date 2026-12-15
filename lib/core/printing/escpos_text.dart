import 'package:flutter/foundation.dart';

/// Lebar karakter font A (12×24 dots) dan font B (9×17 dots) pada 203 dpi.
const int kFontADotsPerChar = 12;
const int kFontBDotsPerChar = 9;

/// Karakter yang dipetakan ke ASCII. CP437 mengacaukan teks beraksen dan
/// tanda kutip melengkung pada printer murah, jadi semuanya dilipat dulu.
const Map<String, String> _folded = <String, String>{
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'ã': 'a',
  'å': 'a',
  'Á': 'A',
  'À': 'A',
  'Â': 'A',
  'Ä': 'A',
  'Ã': 'A',
  'Å': 'A',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'É': 'E',
  'È': 'E',
  'Ê': 'E',
  'Ë': 'E',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'Í': 'I',
  'Ì': 'I',
  'Î': 'I',
  'Ï': 'I',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'ö': 'o',
  'õ': 'o',
  'Ó': 'O',
  'Ò': 'O',
  'Ô': 'O',
  'Ö': 'O',
  'Õ': 'O',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'Ú': 'U',
  'Ù': 'U',
  'Û': 'U',
  'Ü': 'U',
  'ç': 'c',
  'Ç': 'C',
  'ñ': 'n',
  'Ñ': 'N',
  'ý': 'y',
  'ÿ': 'y',
  'Ý': 'Y',
  '“': '"',
  '”': '"',
  '„': '"',
  '‘': "'",
  '’': "'",
  '–': '-',
  '—': '-',
  '…': '...',
  '•': '*',
  '×': 'x',
};

/// Ganti karakter non-ASCII. Karakter tak dikenal jadi `?` dan dicatat.
String sanitizeToAscii(String input) {
  final buffer = StringBuffer();
  for (final char in input.split('')) {
    final folded = _folded[char];
    if (folded != null) {
      buffer.write(folded);
      continue;
    }
    final int code = char.codeUnitAt(0);
    if (code >= 32 && code <= 126) {
      buffer.write(char);
      continue;
    }
    debugPrint('Karakter non-ASCII diganti "?" pada cetakan: "$char"');
    buffer.write('?');
  }
  return buffer.toString();
}

/// Jumlah karakter yang muat dalam [widthDots].
int charsForDots(int widthDots, {int fontDotsPerChar = kFontADotsPerChar}) {
  final int chars = widthDots ~/ fontDotsPerChar;
  return chars < 1 ? 1 : chars;
}

/// Potong [input] agar muat di [widthDots]; kelebihan ditandai `...`.
String truncateDots(
  String input,
  int widthDots, {
  int fontDotsPerChar = kFontADotsPerChar,
}) {
  final int maxChars = charsForDots(
    widthDots,
    fontDotsPerChar: fontDotsPerChar,
  );
  final String text = sanitizeToAscii(input);
  if (text.length <= maxChars) return text;
  if (maxChars <= 3) return text.substring(0, maxChars);
  return '${text.substring(0, maxChars - 3)}...';
}

/// Bungkus [input] jadi baris selebar [widthDots], maksimum [maxLines].
/// Baris terakhir diberi `...` bila isinya dipotong.
List<String> wrapLines(
  String input,
  int widthDots, {
  int fontDotsPerChar = kFontADotsPerChar,
  int maxLines = 2,
}) {
  if (maxLines < 1) return const <String>[];
  final int maxChars = charsForDots(
    widthDots,
    fontDotsPerChar: fontDotsPerChar,
  );
  final List<String> words = sanitizeToAscii(input.trim())
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();

  final List<String> lines = <String>[];
  String current = '';
  for (final word in words) {
    String rest = word;
    while (rest.isNotEmpty) {
      final String candidate = current.isEmpty ? rest : '$current $rest';
      if (candidate.length <= maxChars) {
        current = candidate;
        break;
      }
      if (current.isEmpty) {
        lines.add(rest.substring(0, maxChars));
        rest = rest.substring(maxChars);
        continue;
      }
      lines.add(current);
      current = '';
    }
  }
  if (current.isNotEmpty) lines.add(current);
  if (lines.isEmpty) return const <String>[];
  if (lines.length <= maxLines) return lines.take(maxLines).toList();

  final List<String> kept = lines.take(maxLines).toList();
  final String last = kept.last;
  kept[kept.length - 1] = last.length <= maxChars - 3
      ? '$last...'
      : '${last.substring(0, maxChars - 3)}...';
  return kept;
}
