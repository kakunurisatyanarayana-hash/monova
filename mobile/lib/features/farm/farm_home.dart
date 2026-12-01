import 'package:flutter/material.dart';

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
          title: const Text('Farm'),
          bottom: const TabBar(tabs: [Tab(text: 'Harvest'), Tab(text: 'Labour'), Tab(text: 'Records')]),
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
