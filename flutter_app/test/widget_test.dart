import 'package:flutter_test/flutter_test.dart';
import 'package:agriculture_equipment_app/main.dart';
import 'package:agriculture_equipment_app/screens/login_screen.dart';

void main() {
  testWidgets(
    'Agriculture Equipment App launches to LoginScreen when unauthenticated',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const AgricultureEquipmentApp(),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(AgricultureEquipmentApp),
        findsOneWidget,
      );
      expect(
        find.byType(LoginScreen),
        findsOneWidget,
      );
    },
  );
}
