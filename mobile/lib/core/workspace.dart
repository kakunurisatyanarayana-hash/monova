import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../state/providers.dart';
import 'cloud.dart';

enum Workspace {
  personal('Personal', Icons.person_outline),
  hostel('Hostel', Icons.apartment),
  commercial('Commercial business', Icons.business_center_outlined),
  vendor('Vendor', Icons.storefront);

  const Workspace(this.label, this.icon);
  final String label;
  final IconData icon;
}

extension WorkspaceNavigation on Workspace {
  List<(String, IconData, String)> get destinations => switch (this) {
      Workspace.hostel => [('Properties and rooms', Icons.apartment, '/property'), ('Rent and expenses', Icons.receipt_long, '/entries'), ('Reminders', Icons.event, '/reminders')],
      Workspace.commercial => [('Customers', Icons.people_outline, '/ledger'), ('Purchases', Icons.shopping_cart_outlined, '/purchases'), ('Monthly report', Icons.bar_chart, '/report')],
      Workspace.vendor => [('Customer bills and payments', Icons.menu_book, '/ledger'), ('Income and spending', Icons.swap_vert, '/entries'), ('Market rates', Icons.show_chart, '/market')],
      Workspace.personal => <(String, IconData, String)>[],
    };
}

final _cloudOwner = StreamProvider<User?>((ref) => FirebaseAuth.instance.authStateChanges());
final workspaceKeyProvider = Provider<String>((ref) {
  final account = ref.watch(sessionProvider).user;
  final cloudUser = cloudReady ? ref.watch(_cloudOwner).asData?.value ?? FirebaseAuth.instance.currentUser : null;
  final owner = account != null ? 'api.${account.id}' : cloudUser != null ? 'cloud.${cloudUser.uid}' : 'local';
  return 'monova.workspace.$owner';
});

final workspaceProvider = FutureProvider<Workspace>((ref) async {
  final key = ref.watch(workspaceKeyProvider);
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString(key);
  return Workspace.values.firstWhere((role) => role.name == saved, orElse: () => Workspace.personal);
});

Future<void> selectWorkspace(WidgetRef ref, Workspace role) async {
  final key = ref.read(workspaceKeyProvider);
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(key, role.name);
  if (ref.context.mounted) ref.invalidate(workspaceProvider);
}
