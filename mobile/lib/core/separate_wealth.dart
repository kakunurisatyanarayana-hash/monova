import 'card_store.dart';
import 'loans.dart';

/// Money and items kept OUT of the net position: loans still to repay, and saved cards.
/// Bank accounts are not here yet; they come when the app can read them.
/// Pure: the stores are read by the caller, so this can be tested directly.
class SeparateWealth {
  const SeparateWealth({
    required this.loanCount,
    required this.loanOutstandingCents,
    required this.cardCount,
  });

  /// Loans that still have something to repay.
  final int loanCount;

  /// Principal and interest still to repay on those loans.
  final int loanOutstandingCents;

  /// Cards saved in the app. Card balances are not tracked yet, so only the count is shown.
  final int cardCount;
}

SeparateWealth buildSeparateWealth({required List<Loan> loans, required List<CardRecord> cards}) {
  var count = 0;
  var outstanding = 0;
  for (final loan in loans) {
    final owed = loan.outstandingCents();
    if (owed > 0) {
      count++;
      outstanding += owed;
    }
  }
  return SeparateWealth(loanCount: count, loanOutstandingCents: outstanding, cardCount: cards.length);
}
