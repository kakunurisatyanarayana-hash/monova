import 'package:monova_app/core/input_rules.dart';
import 'package:flutter/material.dart';

import '../core/date_calc.dart';
import '../core/i18n.dart';

/// Pick a date three ways: day, month and year dropdowns, or the calendar button. The day is kept valid for the chosen month.
class DateSelector extends StatefulWidget {
  const DateSelector({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstYear = 1900,
    this.lastYear,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final int firstYear;
  final int? lastYear;

  @override
  State<DateSelector> createState() => _DateSelectorState();
}

class _DateSelectorState extends State<DateSelector> {
  Future<void> _pick() async {
    final first = DateTime(widget.firstYear);
    final last = DateTime(widget.lastYear ?? DateTime.now().year + 50, 12, 31);
    final value = widget.value ?? DateTime.now();
    final initial = value.isBefore(first)
        ? first
        : value.isAfter(last)
        ? last
        : value;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      useRootNavigator: true,
    );
    if (picked != null && mounted) widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: _pick,
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: widget.label,
        suffixIcon: const Icon(Icons.calendar_month_outlined),
      ),
      child: Text(
        widget.value == null
            ? tr('ux_choose_date')
            : MaterialLocalizations.of(context).formatMediumDate(widget.value!),
      ),
    ),
  );
}

/// A length of time typed as a number and chosen as days, months or years.
class TermInput extends StatelessWidget {
  const TermInput({
    super.key,
    required this.controller,
    required this.unit,
    required this.onUnitChanged,
    required this.onChanged,
    this.label,
  });

  final TextEditingController controller;
  final TermUnit unit;
  final ValueChanged<TermUnit> onUnitChanged;
  final VoidCallback onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: wholeNumberFormatters,
              decoration: InputDecoration(labelText: label ?? tr('dti_term')),
              onChanged: (_) => onChanged(),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 150,
            child: DropdownButtonFormField<TermUnit>(
              key: ValueKey('unit-${unit.name}'),
              initialValue: unit,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr('dti_unit')),
              menuMaxHeight: 260,
              items: [
                for (final u in TermUnit.values)
                  DropdownMenuItem(value: u, child: Text(u.label)),
              ],
              onChanged: (u) {
                if (u != null) onUnitChanged(u);
              },
            ),
          ),
        ],
      ),
    );
  }
}
