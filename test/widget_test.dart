// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oficina_digital/main.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:oficina_digital/firebase_options.dart';

void main() {
  testWidgets('App builds smoke test', (WidgetTester tester) async {
    // Ensure bindings are initialized and initialize Firebase for the test.
    TestWidgetsFlutterBinding.ensureInitialized();
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Basic smoke test: the MaterialApp should be present.
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
