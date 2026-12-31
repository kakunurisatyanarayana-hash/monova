import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/widgets.dart';

void main() {
  testWidgets('rapid Save taps write once, then allow another save', (
    tester,
  ) async {
    var writes = 0;
    var pending = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => runAction(context, () async {
                writes++;
                await pending.future;
              }),
              child: const Text('Save'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.tap(find.text('Save'));
    expect(writes, 1);
    pending.complete();
    await tester.pump();
    pending = Completer<void>();
    await tester.tap(find.text('Save'));
    expect(writes, 2);
    pending.complete();
    await tester.pump();
  });

  testWidgets('a save can finish after its screen is disposed', (tester) async {
    final pending = Completer<void>();
    late Future<bool> result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () =>
                  result = runAction(context, () => pending.future),
              child: const Text('Save'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pumpWidget(const SizedBox.shrink());
    pending.complete();
    await tester.pump();
    expect(await result, isTrue);
    expect(tester.takeException(), isNull);
  });
}
