import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:platewise/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('demo app boots, creates sample data and opens capture', (
    tester,
  ) async {
    await SharedPreferencesAsync().remove('platewise.demo.v1');
    await app.main();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Explore a sample day'));
    await tester.tap(find.text('Explore a sample day'));
    await tester.pumpAndSettle();
    expect(find.text('Daily calorie estimate'), findsOneWidget);
    await tester.tap(find.text('Log meal'));
    await tester.pumpAndSettle();
    expect(find.text('What did you eat?'), findsOneWidget);
  });
}
