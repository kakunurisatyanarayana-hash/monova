import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/data/models.dart';
import 'package:monova_app/features/home/dashboard_card_strip.dart';

void main() {
  testWidgets('long card names wrap and the next card stays reachable', (
    tester,
  ) async {
    const name = 'Family household purchases and monthly travel rewards';
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.dark),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 288,
              child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: DashboardCardStrip(
                  onOpen: () => opened = true,
                  cards: [
                    for (final label in [name, 'Travel'])
                      CardItem.fromJson({
                        'name': label,
                        'last4': '1234',
                        'utilizationPercent': 75,
                        'nextDueDate': '2027-01-15',
                      }),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining(name), findsOneWidget);
    await tester.drag(find.byType(DashboardCardStrip), const Offset(-260, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Travel'));
    expect(opened, isTrue);
  });
}
