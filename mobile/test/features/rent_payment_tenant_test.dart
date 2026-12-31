import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/property_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/property/property_payments.dart';

Tenancy _stay(String id, String person, String name) => Tenancy(
      id: id,
      propertyId: 'prop',
      roomId: 'room-$id',
      bed: 1,
      name: name,
      personId: person,
      checkIn: DateTime(2026, 1, 1),
      rentCents: 500000,
    );

/// Opens the payment form on its own route and captures the payment it returns.
Future<void> _openForm(WidgetTester tester, List<Tenancy> tenants, void Function(Payment?) onResult) async {
  tester.view.physicalSize = const Size(900, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    theme: MonovaTheme.build(Brightness.light),
    home: Scaffold(
      body: Builder(
        builder: (ctx) => Center(
          child: FilledButton(
            onPressed: () async {
              final p = await Navigator.of(ctx).push<Payment>(MaterialPageRoute(
                builder: (_) => Scaffold(
                  body: SingleChildScrollView(
                    child: PaymentForm(propertyId: 'prop', tenants: tenants),
                  ),
                ),
              ));
              onResult(p);
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('rent from several tenants needs a choice, then links the payment to that stay', (tester) async {
    Payment? saved;
    var closed = false;
    await _openForm(tester, [_stay('stay-a', 'p-a', 'Ravi'), _stay('stay-b', 'p-b', 'Asha')], (p) {
      saved = p;
      closed = true;
    });

    await tester.enterText(find.byType(TextField).first, '5000');
    await tester.tap(find.text('Save payment'));
    await tester.pumpAndSettle();
    expect(find.text('Choose which tenant this rent is from.'), findsOneWidget);
    expect(closed, isFalse, reason: 'the form must stay open until a tenant is chosen');

    await tester.tap(find.byType(DropdownButtonFormField<Tenancy>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asha').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save payment'));
    await tester.pumpAndSettle();

    expect(closed, isTrue);
    expect(saved, isNotNull);
    expect(saved!.tenancyId, 'stay-b');
    expect(saved!.personId, 'p-b');
    expect(saved!.roomId, 'room-stay-b');
    expect(saved!.amountCents, 500000);
  });

  testWidgets('a single active tenant is chosen automatically', (tester) async {
    Payment? saved;
    await _openForm(tester, [_stay('stay-a', 'p-a', 'Ravi')], (p) => saved = p);

    await tester.enterText(find.byType(TextField).first, '5000');
    await tester.tap(find.text('Save payment'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.tenancyId, 'stay-a');
    expect(saved!.personId, 'p-a');
  });
}
