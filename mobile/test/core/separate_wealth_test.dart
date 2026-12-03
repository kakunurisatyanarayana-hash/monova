import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/separate_wealth.dart';

void main() {
  test('with no loans or cards, nothing is shown as owed', () {
    final w = buildSeparateWealth(loans: const [], cards: const []);
    expect(w.loanCount, 0);
    expect(w.loanOutstandingCents, 0);
    expect(w.cardCount, 0);
  });
}
