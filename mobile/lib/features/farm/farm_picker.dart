import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';

import '../../core/agri/farm_hierarchy.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/theme.dart';

/// A saved farm chosen from the list: its customer and field name.
typedef SavedFarm = ({String customer, String field});

/// Shows every saved farm (field) with its customer, location and crops, so the form can be filled by tapping.
/// Returns null when nothing is chosen.
Future<SavedFarm?> showFarmPicker(BuildContext context) {
  return showModalBottomSheet<SavedFarm>(
    useRootNavigator: true,
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    builder: (_) => const _FarmPickerSheet(),
  );
}

/// The crops used before, so they can be picked as well as the usual ones.
Future<List<String>> savedCrops() async {
  final periods = await FarmStore().periods();
  return {for (final p in periods) p.crop.trim()}.where((c) => c.isNotEmpty).toList();
}

/// The widest the picker gets. On tablets and web it stays at phone width instead of stretching.
const _maxWidth = 560.0;

class _FarmPickerSheet extends StatefulWidget {
  const _FarmPickerSheet();

  @override
  State<_FarmPickerSheet> createState() => _FarmPickerSheetState();
}

class _FarmPickerSheetState extends State<_FarmPickerSheet> {
  final _search = TextEditingController();
  List<_Entry> _all = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final store = FarmStore();
    final customers = await store.customers();
    final fields = await store.fields();
    final periods = await store.periods();
    final entries = <_Entry>[];
    for (final f in fields) {
      final customer = customers.where((c) => c.id == f.customerId).map((c) => c.name).firstOrNull ?? '-';
      final crops = {for (final p in periods) if (p.fieldId == f.id) p.crop}.toList();
      entries.add(_Entry(customer: customer, field: f, crops: crops));
    }
    entries.sort((a, b) => a.customer.toLowerCase().compareTo(b.customer.toLowerCase()));
    if (mounted) {
      setState(() {
        _all = entries;
        _loaded = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final media = MediaQuery.of(context);
    final q = _search.text.trim().toLowerCase();
    final shown = _all.where((e) => q.isEmpty || '${e.customer} ${e.field.name} ${e.field.village} ${e.field.location}'.toLowerCase().contains(q)).toList();
    final width = media.size.width < _maxWidth + 32 ? media.size.width - 32 : _maxWidth;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, media.viewInsets.bottom + 16),
        child: Center(
          child: SizedBox(
            width: width,
            height: media.size.height * 0.7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('farm_choose_saved'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.ink)),
                const SizedBox(height: 10),
                TextField(
                  controller: _search,
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: tr('farm_picker_search'), isDense: true),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: !_loaded
                      ? const Center(child: CircularProgressIndicator())
                      : shown.isEmpty
                          ? Center(
                              child: Text(
                                _all.isEmpty ? tr('farm_picker_empty') : tr('farm_picker_nomatch'),
                                style: TextStyle(color: c.muted),
                                textAlign: TextAlign.center,
                              ),
                            )
                          : ListView(
                              children: [
                                for (final e in shown)
                                  // Rows are separated by a line, not boxed. Shorter and easier to scan.
                                  Container(
                                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                                      onTap: () => Navigator.pop<SavedFarm>(context, (customer: e.customer, field: e.field.name)),
                                      title: Text('${e.field.name}  ·  ${e.customer}', style: TextStyle(fontWeight: FontWeight.w700, color: c.ink)),
                                      subtitle: Text(
                                        [
                                          if (e.field.village.isNotEmpty) e.field.village,
                                          if (e.field.location.isNotEmpty) e.field.location,
                                          if (e.field.areaAcres != null) trf('farm_acres', {'n': e.field.areaAcres}),
                                          if (e.crops.isNotEmpty) trf('farm_crops_list', {'list': e.crops.join(', ')}),
                                        ].join('  ·  '),
                                        style: TextStyle(color: c.muted, fontSize: 12),
                                      ),
                                      trailing: const Icon(Icons.chevron_right, size: 20),
                                    ),
                                  ),
                              ],
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Entry {
  const _Entry({required this.customer, required this.field, required this.crops});
  final String customer;
  final Field field;
  final List<String> crops;
}
