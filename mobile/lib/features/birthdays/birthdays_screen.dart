import 'package:flutter/material.dart';

import '../../core/birthdays.dart';
import '../../core/i18n.dart';
import '../../core/morning_digest.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Saved birthdays. Each one repeats every year and shows in the morning digest.
class BirthdaysScreen extends StatefulWidget {
  const BirthdaysScreen({super.key, this.draftName});
  final String? draftName;

  @override
  State<BirthdaysScreen> createState() => _BirthdaysScreenState();
}

class _BirthdaysScreenState extends State<BirthdaysScreen> {
  List<Birthday> _all = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load().then((_) {
      if (!mounted || !_loaded || widget.draftName == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          _add(draft: widget.draftName!);
        }
      });
    });
  }

  Future<void> _load() async {
    final list = await loadBirthdays();
    if (mounted) {
      setState(() {
        _all = list;
        _loaded = true;
      });
    }
  }

  Future<void> _store(List<Birthday> next) async {
    setState(() => _all = next);
    await saveBirthdays(next);
    await refreshMorningDigest();
  }

  Future<void> _add({String draft = ''}) async {
    final result = await showDialog<Birthday>(context: context, builder: (_) => _BirthdayDialog(draft: draft));
    if (result == null) return;
    await _store([..._all, result]);
  }

  Future<void> _delete(Birthday b) async {
    if (!await confirmAction(context, title: tr('del_item_q'), body: tr('plans_delete_body'), action: tr('common_delete'))) return;
    await _store([for (final x in _all) if (x.id != b.id) x]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    // Sorted by month and day, so the list reads as a calendar year.
    final sorted = [..._all]
      ..sort((a, b) => a.month != b.month ? a.month.compareTo(b.month) : a.day.compareTo(b.day));
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('bd_title'))),
      floatingActionButton: _loaded && _all.isNotEmpty
          ? FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.cake_outlined), label: Text(tr('bd_add')))
          : null,
      body: !_loaded
          ? const LoadingBox()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                if (_all.isEmpty)
                  EmptyState(
                    icon: Icons.cake_outlined,
                    title: tr('bd_title'),
                    message: tr('bd_empty'),
                    actionLabel: tr('bd_add'),
                    onAction: _add,
                  )
                else ...[
                  Text(tr('bd_sub'), style: TextStyle(color: c.muted, fontSize: 12, height: 1.4)),
                  const SizedBox(height: 12),
                  for (final b in sorted)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: MonovaCard(
                        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                        child: Row(
                          children: [
                            Icon(Icons.cake_outlined, color: c.accentStart),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${b.day.toString().padLeft(2, '0')}/${b.month.toString().padLeft(2, '0')}',
                                    style: TextStyle(color: c.muted, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: tr('bd_delete'),
                              icon: Icon(Icons.delete_outline_rounded, color: c.muted),
                              onPressed: () => _delete(b),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

/// Name and day-month. The year is picked only to get the calendar; it is not stored.
class _BirthdayDialog extends StatefulWidget {
  const _BirthdayDialog({required this.draft});
  final String draft;

  @override
  State<_BirthdayDialog> createState() => _BirthdayDialogState();
}

class _BirthdayDialogState extends State<_BirthdayDialog> {
  late final _name = TextEditingController(text: widget.draft);
  DateTime? _date;
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime(2000, 1, 1),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty || _date == null) {
      setState(() => _error = tr('bd_need_name'));
      return;
    }
    Navigator.of(context).pop(Birthday(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      month: _date!.month,
      day: _date!.day,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final d = _date;
    return AlertDialog(
      title: Text(tr('bd_add')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(onChanged: (_) => _clearError(), 
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: tr('bd_name')),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.event_rounded, size: 18),
            label: Text(d == null ? tr('bd_pick_date') : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}'),
          ),
          FormErrorLine(_error, gap: 10),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('common_cancel'))),
        FilledButton(onPressed: _save, child: Text(tr('bd_save'))),
      ],
    );
  }
}
