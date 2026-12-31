import 'package:material_ui/material_ui.dart';

import 'entries_screens.dart';

/// Opened from the home-screen widget (monova://app/quick-add).
/// Shows the entries list and opens the spending form straight away.
class QuickAddScreen extends StatefulWidget {
  const QuickAddScreen({super.key});

  @override
  State<QuickAddScreen> createState() => _QuickAddScreenState();
}

class _QuickAddScreenState extends State<QuickAddScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showLocalMoneyEntry(context, income: false);
    });
  }

  @override
  Widget build(BuildContext context) => const EntriesScreen();
}
