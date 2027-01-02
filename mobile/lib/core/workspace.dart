import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../state/providers.dart';
import 'business/business_profile.dart';
import 'cloud.dart';
import 'record_book.dart';
import 'cloud_status.dart';
import 'i18n.dart';

final homeKindProvider = FutureProvider.autoDispose<BusinessKind>(
  (ref) => BusinessProfileStore.load(),
);

enum Workspace {
  personal('Personal', Icons.person_outline),
  hostel('Hostel', Icons.apartment),
  commercial('Commercial business', Icons.business_center_outlined),
  vendor('Vendor', Icons.storefront);

  const Workspace(this.label, this.icon);
  final String label;
  final IconData icon;

  /// The name shown on screen, in the app language. [label] stays English as the id.
  String get text => tr('ws_$name');
}

extension WorkspaceNavigation on Workspace {
  /// Sidebar and home shortcuts: (shown name, icon, route). Names are looked up in the app language.
  List<(String, IconData, String)> get destinations => switch (this) {
      Workspace.hostel => [(tr('ws_dest_properties'), Icons.apartment, '/property'), (tr('ws_dest_rent'), Icons.receipt_long, '/entries'), (tr('reminders_title'), Icons.event, '/reminders')],
      Workspace.commercial => [(tr('ws_dest_customers'), Icons.people_outline, '/ledger'), (tr('ws_dest_purchases'), Icons.shopping_cart_outlined, '/purchases'), (tr('money_report'), Icons.bar_chart, '/report')],
      Workspace.vendor => [(tr('ws_dest_bills'), Icons.menu_book, '/ledger'), (tr('money_income_spending'), Icons.swap_vert, '/entries'), (tr('ws_dest_market'), Icons.show_chart, '/market')],
      Workspace.personal => <(String, IconData, String)>[],
    };
}

final _cloudOwner = StreamProvider<User?>((ref) => FirebaseAuth.instance.authStateChanges());
final workspaceKeyProvider = Provider<String>((ref) {
  final account = ref.watch(sessionProvider).user;
  // Rebuilds once cloud has started in the background (see cloud_status.dart).
  ref.watch(cloudStatusProvider);
  final cloudUser = cloudReady ? ref.watch(_cloudOwner).asData?.value ?? FirebaseAuth.instance.currentUser : null;
  final owner = account != null ? 'api.${account.id}' : cloudUser != null ? 'cloud.${cloudUser.uid}' : 'local';
  return RecordBook.current.key('monova.workspace.$owner');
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
