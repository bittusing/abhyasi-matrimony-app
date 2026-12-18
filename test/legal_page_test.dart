import 'package:abhyasi_matrimony/screens/legal/legal_page_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Map<String, dynamic>> _offline(String key) async => throw Exception('no network');

void main() {
  testWidgets('shows the saved copy when the server cannot be reached', (tester) async {
    SharedPreferences.setMockInitialValues({
      'legal_privacy':
          '{"key":"privacy","title":"Privacy Policy","content":"## Saved heading\\n\\n- First point with **bold**\\n\\nWrite to [us](mailto:abhyasihelpdesk@gmail.com)","updatedAt":"2026-12-18T10:00:00Z"}',
    });
    await tester.pumpWidget(MaterialApp(home: const LegalPageScreen(keyName: 'privacy', fetch: _offline)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    expect(find.text('Saved heading', findRichText: true), findsOneWidget);
    expect(find.textContaining('Last updated on 18 Dec 2026'), findsOneWidget);
    expect(find.textContaining('offline'), findsOneWidget);
  });

  testWidgets('falls back to the built-in note with the support email', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(home: const LegalPageScreen(keyName: 'terms', fetch: _offline)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    expect(find.textContaining('abhyasihelpdesk@gmail.com', findRichText: true), findsOneWidget);
  });
}
