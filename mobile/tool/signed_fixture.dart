import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:monova_app/core/api_client.dart';
import 'package:monova_app/core/loans.dart';
import 'package:monova_app/core/property_store.dart';
import 'package:monova_app/core/qr_store.dart';
import 'package:monova_app/core/qr_payloads.dart';
import 'package:monova_app/state/providers.dart';

const _name = 'Sri Venkateswara General Stores and Wholesale Suppliers';

class _TestApi extends ApiClient {
  _TestApi(TokenStore store) : super(tokens: store);
  @override
  Future<Object?> post(String path, {Object? body}) async {
    if (path != '/api/v1/auth/login') throw StateError(path);
    return {
      'accessToken': 'fixture',
      'refreshToken': 'fixture',
      'user': {
        'id': '1',
        'displayName': 'Demo user',
        'email': 'qa@example.test',
        'baseCurrency': 'INR',
      },
    };
  }

  @override
  Future<Object?> get(String path, {Map<String, dynamic>? query}) async {
    final row = <String, dynamic>{
      'id': '1',
      'name': _name,
      'displayName': _name,
      'accountName': _name,
      'lender': _name,
      'personName': _name,
      'categoryName': _name,
      'description': _name,
      'title': _name,
      'cardName': _name,
      'bankName': _name,
      'currency': 'INR',
      'amount': 123456.78,
      'balance': 12000,
      'outstanding': 23000,
      'kind': 'Expense',
      'isActive': true,
      'year': 2026,
      'month': 12,
      'termMonths': 12,
      'targetAmount': 54000,
      'creditLimit': 250000,
      'last4': '1111',
      for (final key in [
        'date',
        'asOf',
        'nextRunOn',
        'occurredOn',
        'nextDueDate',
        'borrowedOn',
        'lentOn',
        'dueOn',
      ])
        key: DateTime.now().toIso8601String(),
    };
    final one = [row];
    if (path.endsWith('/history') && !path.contains('net-worth') ||
        path.endsWith('/transactions') ||
        path.endsWith('/expenses')) {
      return {'items': one, 'page': 1, 'totalPages': 1, 'totalCount': 1};
    }
    if (path.endsWith('/dashboard') ||
        path.endsWith('/monthly') ||
        path.endsWith('/budgets') ||
        path.contains('/groups/')) {
      return {
        ...row,
        'budget': {'lines': one},
        'members': one,
        'lines': one,
        'recentTransactions': one,
        'upcoming': one,
        'categorySpending': one,
        'categories': one,
        'spendingTrend': one,
      };
    }
    return one;
  }
}

Future<ProviderContainer> signedInFixture() async {
  final now = DateTime.now();
  await LoanStore.save([
    Loan(
      id: '1',
      name: _name,
      kind: 'emi',
      principalCents: 19500000,
      startDate: now,
      months: 12,
    ),
  ]);
  await QrStore.saveInvitations([
    Invitation(
      id: '1',
      bride: 'Vijaya Lakshmi',
      groom: 'Satyanarayana',
      date: now,
      venue: _name,
    ),
  ]);
  await QrStore.saveGuests([
    const GuestRecord(id: '1', eventId: '1', name: _name),
  ]);
  await PropertyStore.save(
    PropertyBook(
      properties: [
        Property(id: '1', name: _name, category: 'Hostel', address: 'Nalgonda'),
      ],
      rooms: [
        Room(
          id: '1',
          propertyId: '1',
          number: '101',
          floor: 1,
          beds: 2,
          rentCents: 300000,
        ),
      ],
      persons: [Person(id: '1', name: _name, createdAt: now)],
    ),
  );
  final tokens = MemoryTokenStore();
  final c = ProviderContainer(
    overrides: [
      tokenStoreProvider.overrideWithValue(tokens),
      apiClientProvider.overrideWithValue(_TestApi(tokens)),
    ],
  );
  final session = c.read(sessionProvider.notifier);
  await Future.value();
  await session.login('qa@example.test', 'fixture');
  if (!c.read(sessionProvider).isSignedIn) {
    throw StateError('Missing test session');
  }
  return c;
}
