import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mochi_fit_sleep/main.dart';

void main() {
  testWidgets('MochiFitSleepApp renders neutral scaffold placeholder', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MochiFitSleepApp());

    expect(find.text('煤球运动睡眠助手'), findsOneWidget);
    expect(find.text('双端最小工程占位'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsNothing);
    expect(find.text('0'), findsNothing);
  });
}
