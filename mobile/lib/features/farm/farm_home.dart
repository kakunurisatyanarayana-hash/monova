import '../../core/ui/page_title.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';

import 'labour_entry_screen.dart';
import 'manage_screen.dart';
import 'quick_entry_screen.dart';

/// The farm, with three top tabs: Harvest, Labour and Records.
/// Each tab keeps what was typed when you switch to another tab.
class FarmHomeScreen extends StatelessWidget {
  const FarmHomeScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: initialIndex,
      child: Scaffold(
        appBar: AppBar(
          title: MonovaPageTitle(tr('farm_title')),
          bottom: TabBar(tabs: [Tab(text: tr('farm_tab_harvest')), Tab(text: tr('farm_tab_labour')), Tab(text: tr('farm_tab_records'))]),
        ),
        body: const TabBarView(
          children: [
            _KeepAlive(child: QuickEntryScreen()),
            _KeepAlive(child: LabourEntryScreen()),
            _KeepAlive(child: ManageScreen(embedded: true)),
          ],
        ),
      ),
    );
  }
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
