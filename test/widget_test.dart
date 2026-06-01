import 'package:flutter_test/flutter_test.dart';

import 'package:nodeseeker/main.dart';

void main() {
  testWidgets('显示应用名称', (WidgetTester tester) async {
    await tester.pumpWidget(const NodeSeekerApp());

    expect(find.text('NodeSeeker'), findsOneWidget);
  });
}
