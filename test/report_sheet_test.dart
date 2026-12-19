import 'package:abhyasi_matrimony/member/widgets/report_sheet.dart';
import 'package:abhyasi_matrimony/services/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens the sheet from a button, like the app does, and keeps what it gives back.
Future<List<ReportDone?>> _open(WidgetTester tester, ReportSubmit submit, {String? messageId}) async {
  final results = <ReportDone?>[];
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async => results.add(await ReportSheet.show(context,
              name: 'Asha', targetUserId: 'u1', submit: submit, where: 'chat', messageId: messageId)),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

FilledButton _submitButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.ancestor(of: find.text('Submit'), matching: find.byType(FilledButton)));

void main() {
  group('ReportRequest', () {
    test('sends the server values and leaves out empty details', () {
      const r = ReportRequest(targetUserId: 'u1', reason: ReportReason.inappropriatePhoto, details: '  ');
      expect(r.toJson(), {'targetUserId': 'u1', 'reason': 'inappropriate_photo', 'context': 'profile'});
    });

    test('a chat message report carries the message id and trimmed details', () {
      const r = ReportRequest(
          targetUserId: 'u1', reason: ReportReason.money, details: ' asked for UPI ', where: 'chat', messageId: 'm9');
      expect(r.toJson(), {
        'targetUserId': 'u1',
        'reason': 'money',
        'details': 'asked for UPI',
        'context': 'chat',
        'messageId': 'm9',
      });
    });

    test('every reason maps to what the server accepts', () {
      expect(ReportReason.values.map((r) => r.value),
          ['abusive', 'fake', 'money', 'inappropriate_photo', 'harassment', 'other']);
    });
  });

  testWidgets('shows the reasons and keeps Submit off until one is picked', (tester) async {
    await _open(tester, (_) async => 'ok');
    expect(find.text('Report Asha'), findsOneWidget);
    for (final label in [
      'Abusive or offensive',
      'Fake profile',
      'Asking for money',
      'Inappropriate photo',
      'Harassment',
      'Something else'
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(_submitButton(tester).onPressed, isNull);
    await tester.tap(find.text('Fake profile'));
    await tester.pump();
    expect(_submitButton(tester).onPressed, isNotNull);
  });

  testWidgets('details stop at 500 characters', (tester) async {
    await _open(tester, (_) async => 'ok');
    await tester.enterText(find.byKey(const ValueKey('report-details')), 'a' * 600);
    await tester.pump();
    final field = tester.widget<TextField>(find.byKey(const ValueKey('report-details')));
    expect(field.maxLength, 500);
    expect(field.controller!.text.length, 500);
  });

  testWidgets('submits the chosen reason and closes with the server message', (tester) async {
    ReportRequest? sent;
    final results = await _open(tester, (r) async {
      sent = r;
      return 'Thank you. Our team will review this within 24 hours.';
    }, messageId: 'm1');
    await tester.tap(find.text('Harassment'));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('report-details')), 'keeps messaging');
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(sent!.toJson(), {
      'targetUserId': 'u1',
      'reason': 'harassment',
      'details': 'keeps messaging',
      'context': 'chat',
      'messageId': 'm1',
    });
    expect(find.text('Report Asha'), findsNothing);
    expect(results.single!.reason, ReportReason.harassment);
    expect(results.single!.message, 'Thank you. Our team will review this within 24 hours.');
  });

  testWidgets('shows the server error and stays open', (tester) async {
    final results = await _open(
        tester,
        (_) async =>
            throw ApiException('You can send up to 10 reports a day. Please try again tomorrow.', statusCode: 429));
    await tester.tap(find.text('Something else'));
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(find.text('You can send up to 10 reports a day. Please try again tomorrow.'), findsOneWidget);
    expect(find.text('Report Asha'), findsOneWidget);
    expect(results, isEmpty);
  });
}
