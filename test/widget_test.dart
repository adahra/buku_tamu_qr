// This is a basic Flutter widget test for the QR Guest Registration app.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:registrasi_tamu/main.dart';

void main() {
  testWidgets('Home screen builds without error', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const ProviderScope(child: MyApp()));

    // Verify that the app bar shows the title.
    expect(find.text('Registrasi Tamu'), findsOneWidget);

    // Verify FAB is present.
    expect(find.byIcon(Icons.qr_code_scanner), findsOneWidget);
  });
}