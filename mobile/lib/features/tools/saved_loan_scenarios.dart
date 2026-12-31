import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/local_store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

const loanScenariosKey = 'monova.loanScenarios';

/// Lists and saves loan scenarios on this device. Tapping a scenario reloads its inputs into the calculator.
class SavedLoanScenarios extends StatefulWidget {
  const SavedLoanScenarios({super.key, required this.snapshot, required this.onLoad});

  /// Returns the calculator's current inputs as a map.
  final Map<String, dynamic> Function() snapshot;

  /// Puts a saved scenario's inputs back into the calculator.
  final void Function(Map<String, dynamic> scenario) onLoad;

  @override
  State<SavedLoanScenarios> createState() => _SavedLoanScenariosState();
}

class _SavedLoanScenariosState extends State<SavedLoanScenarios> {
  LocalStore? _store;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    LocalStore.open().then((store) {
      if (!mounted) return;
      setState(() {
        _store = store;
        _items = store.readList(loanScenariosKey);
      });
    });
  }

  Future<void> _save() async {
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: Text(tr('fin_lc_save_scenario')),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(labelText: tr('fin_lc_name_hint')),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('common_cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: Text(tr('common_save'))),
          ],
        );
      },
    );
    if (name == null || name.isEmpty || _store == null) return;

    final entry = <String, dynamic>{
      ...widget.snapshot(),
      'name': name,
      'savedAt': DateTime.now().toIso8601String(),
    };
    setState(() => _items = [entry, ..._items]);
    await _store!.writeList(loanScenariosKey, _items);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('fin_lc_scenario_saved'))));
  }

  Future<void> _delete(int index) async {
    if (!await confirmAction(context, title: tr('del_item_q'), body: tr('plans_delete_body'), action: tr('common_delete'))) return;
    setState(() => _items.removeAt(index));
    await _store?.writeList(loanScenariosKey, _items);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(tr('fin_lc_saved_scenarios'), style: Theme.of(context).textTheme.titleMedium),
            TextButton.icon(
              onPressed: _store == null ? null : _save,
              icon: const Icon(Icons.bookmark_add_rounded),
              label: Text(tr('fin_lc_save_current')),
            ),
          ],
        ),
        if (_items.isEmpty)
          Text(tr('fin_lc_nothing_saved'), style: TextStyle(color: c.muted, fontSize: 12))
        else
          MonovaCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < _items.length; i++)
                  ListTile(
                    onTap: () => widget.onLoad(_items[i]),
                    title: Text('${_items[i]['name'] ?? tr('fin_lc_scenario')}'),
                    subtitle: Text(
                      trf('fin_lc_loan_rate_months', {
                        'amount': money(double.tryParse('${_items[i]['amount']}'.replaceAll(',', '')) ?? 0),
                        'rate': _items[i]['rate'],
                        'months': _items[i]['tenure'],
                      }),
                      style: TextStyle(color: c.muted, fontSize: 12),
                    ),
                    trailing: IconButton(
                      tooltip: tr('common_delete'),
                      icon: Icon(Icons.delete_outline_rounded, color: c.expense),
                      onPressed: () => _delete(i),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
