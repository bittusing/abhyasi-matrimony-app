import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:abhyasi_matrimony/services/version_service.dart';
import 'package:abhyasi_matrimony/widgets/common/force_update_gate.dart';

void main() {
  test('versions compare number by number', () {
    expect(VersionService.compare('1.0.10', '1.0.9'), 1);
    expect(VersionService.compare('1.0.9', '1.0.10'), -1);
    expect(VersionService.compare('1.2', '1.2.0'), 0);
    expect(VersionService.compare('1.0.3+6', '1.0.3'), 0);
    expect(VersionService.compare('2.0.0', '1.9.9'), 1);
  });

  Widget app(Future<UpdateInfo?> Function() check) => MaterialApp(
        builder: (context, child) => ForceUpdateGate(check: check, child: child!),
        home: const Scaffold(body: Text('Matches')),
      );

  testWidgets('an older app is replaced by the update screen, which cannot be closed', (tester) async {
    await tester.pumpWidget(app(() async => const UpdateInfo(latest: '1.0.4', storeUrl: 'https://example.com')));
    await tester.pumpAndSettle();
    expect(find.text('Update available'), findsOneWidget);
    expect(find.text('Version 1.0.4'), findsOneWidget);
    expect(find.byKey(const Key('update-now')), findsOneWidget);
    expect(find.text('Matches'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Update available'), findsOneWidget);
  });

  testWidgets('an up-to-date app opens normally', (tester) async {
    await tester.pumpWidget(app(() async => null));
    await tester.pumpAndSettle();
    expect(find.text('Matches'), findsOneWidget);
    expect(find.text('Update available'), findsNothing);
  });
}
