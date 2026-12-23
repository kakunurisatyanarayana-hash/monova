import 'package:monova_app/core/input_rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/bill_store.dart';
import '../../core/finance_calc.dart';
import '../../core/i18n.dart';
import '../../core/widgets.dart';

/// Changes a saved bill: what it was for, the amount, who paid, who shared it, and notes.
/// The amount is split equally among the people listed, and who pays whom is worked out again.
class BillEditForm extends StatefulWidget {
  const BillEditForm({super.key, required this.bill});

  final SavedBill bill;

  @override
  State<BillEditForm> createState() => _BillEditFormState();
}

class _BillEditFormState extends State<BillEditForm> {
  late final _title = TextEditingController(text: widget.bill.title);
  late final _total = TextEditingController(text: (widget.bill.totalCents / 100).toStringAsFixed(2));
  late final _people = TextEditingController(text: widget.bill.people.join(', '));
  late final _notes = TextEditingController(text: widget.bill.notes);
  late String _payer = widget.bill.payer;
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _total.dispose();
    _people.dispose();
    _notes.dispose();
    super.dispose();
  }

  List<String> get _names => _people.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().toList();

  void _save() {
    final names = _names;
    final amount = double.tryParse(_total.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = tr('fin_bill_err_amount'));
      return;
    }
    if (names.length < 2) {
      setState(() => _error = tr('fin_bill_err_people'));
      return;
    }
    final payer = names.contains(_payer) ? _payer : names.first;
    final totalCents = (amount * 100).round();
    final shares = FinanceCalc.splitCents(
      totalCents: totalCents,
      mode: 'equal',
      values: List<double?>.filled(names.length, null),
    );
    final net = <String, int>{for (var i = 0; i < names.length; i++) names[i]: -shares[i]};
    net[payer] = (net[payer] ?? 0) + totalCents;
    final payments = FinanceCalc.settle(net);

    Navigator.of(context).pop(SavedBill(
      id: widget.bill.id,
      title: _title.text.trim(),
      createdAt: widget.bill.createdAt,
      totalCents: totalCents,
      payer: payer,
      people: names,
      notes: _notes.text.trim(),
      groupId: widget.bill.groupId,
      settlements: [for (final p in payments) Settlement(from: p.from, to: p.to, cents: p.cents)],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final names = _names;
    final payerValue = names.contains(_payer) ? _payer : (names.isEmpty ? null : names.first);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), textInputAction: TextInputAction.next, controller: _title, decoration: InputDecoration(labelText: tr('fin_bill_what_for'))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), textInputAction: TextInputAction.next, 
          controller: _total,
          keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters,
          decoration: InputDecoration(labelText: tr('fin_bill_total_amount'), prefixText: '₹ '),
        ),
        const SizedBox(height: 12),
        TextField(textInputAction: TextInputAction.next, 
          controller: _people,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: tr('fin_bill_people'), helperText: tr('fin_bill_equal_note')),
        ),
        const SizedBox(height: 12),
        if (names.length >= 2)
          DropdownButtonFormField<String>(
            isExpanded: true,
            isDense: false,
            itemHeight: null,
            initialValue: payerValue,
            menuMaxHeight: 260,
            decoration: InputDecoration(labelText: tr('fin_bill_who_paid')),
            items: [for (final n in names) DropdownMenuItem(value: n, child: Text(n))],
            onChanged: (v) => setState(() => _payer = v ?? _payer),
          ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _notes,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(labelText: tr('fin_tools_notes_opt'), alignLabelWithHint: true),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(tr('fin_bill_save_changes'))),
      ],
    );
  }
}

/// Opens the edit form for a saved bill and returns the changed bill, or null if cancelled.
Future<SavedBill?> editSavedBill(BuildContext context, SavedBill bill) {
  return FormSheet.show<SavedBill>(context, title: tr('fin_bill_edit'), child: BillEditForm(bill: bill));
}
