import 'support/journey_app_fixture.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('library opens seven orders', (tester) async {
    await pumpReadyJourney(tester);
    await tester.ensureVisible(find.text('Explore Fidel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore Fidel'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ሀ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ሀ'));
    await tester.pumpAndSettle();
    expect(find.text('ሁ'), findsOneWidget);
    expect(find.text('ሆ'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Close'), findsNothing);
  });
}
