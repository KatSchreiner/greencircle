// Smoke-тест: приложение собирается и рисуется без ошибок.

import 'package:flutter_test/flutter_test.dart';

import 'package:greencircle/main.dart';

void main() {
  testWidgets('приложение запускается', (WidgetTester tester) async {
    await tester.pumpWidget(const GreenCircleApp());

    expect(find.byType(GreenCircleApp), findsOneWidget);
  });
}
