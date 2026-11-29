// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/widgets.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:reference_ptt/main.dart';

void main() {
  testWidgets('local lab connects and stops', (tester) async {
    await tester.pumpWidget(const Call10App());
    expect(find.text('Live audio experiment'), findsOneWidget);
    await tester.tap(find.text('Synthetic policy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No microphone'), findsOneWidget);
    await tester.ensureVisible(find.text('Connect / recover'));
    await tester.tap(find.text('Connect / recover'));
    await tester.pump();
    expect(find.text('CONNECTING'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('HEALTHY'), findsOneWidget);
    await tester.ensureVisible(find.text('Stop'));

    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.text('STOPPED'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
