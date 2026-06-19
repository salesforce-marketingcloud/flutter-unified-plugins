import 'package:flutter_test/flutter_test.dart';

import 'package:sfmc_example/main.dart';

void main() {
  testWidgets('App renders initializing state', (WidgetTester tester) async {
    await tester.pumpWidget(const SFMCExampleApp());

    expect(find.text('Initializing SFMC SDK…'), findsOneWidget);
  });
}
