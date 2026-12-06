
import 'package:flutter_test/flutter_test.dart';
import 'package:ispanak/main.dart';

void main() {
  testWidgets('Ispanak ana sayfasi acilir', (WidgetTester tester) async {
    await tester.pumpWidget(const IspanakApp());

    expect(find.text('ıspanak'), findsOneWidget);
  });
}
