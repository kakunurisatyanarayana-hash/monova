import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';

List<String> get monthLongNames => [for (var m = 1; m <= 12; m++) tr('mcal_m_$m')];

/// Month and year navigation for every calendar view.
///
/// Arrows step one month. Tapping the month name opens a dialog with month and year dropdowns, and a
/// "Pick a day" button for the full calendar. Today returns to the current month.
class MonthYearNav extends StatelessWidget {
  const MonthYearNav({
    super.key,
    required this.month,
    required this.onPicked,
    required this.onToday,
    this.firstYear = 1900,
    this.lastYear = 3000,
  });

  /// Any date in the month shown.
  final DateTime month;

  /// Receives the 1st of the chosen month, or the exact day when "Pick a day" is used.
  final ValueChanged<DateTime> onPicked;
  final VoidCallback onToday;
  final int firstYear;
  final int lastYear;

  Future<void> _open(BuildContext context) async {
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (_) => _MonthYearDialog(
        month: month,
        firstYear: firstYear,
        lastYear: lastYear,
      ),
    );
    if (picked != null) onPicked(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: tr('mcal_prev_month'),
          onPressed: () =>
              onPicked(DateTime.utc(month.year, month.month - 1, 1)),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _open(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Scales the title down on narrow screens instead of overflowing the row.
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${monthLongNames[month.month - 1]} ${month.year}',
                        maxLines: 1,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down_rounded),
                ],
              ),
            ),
          ),
        ),
        TextButton(onPressed: onToday, child: Text(tr('mcal_today'))),
        IconButton(
          tooltip: tr('mcal_next_month'),
          onPressed: () =>
              onPicked(DateTime.utc(month.year, month.month + 1, 1)),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

/// Date fields: day, month and year dropdowns. Same parameters as [showDatePicker].
/// Returns the chosen day (local midnight), or null when cancelled.
Future<DateTime?> pickDate({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (_) => _MonthYearDialog(
      month: initialDate,
      firstYear: firstDate.year,
      lastYear: lastDate.year,
      minDate: firstDate,
      maxDate: lastDate,
      dayOnly: true,
      title: helpText ?? tr('mcal_choose_date'),
    ),
  );
}

class _MonthYearDialog extends StatefulWidget {
  const _MonthYearDialog({
    required this.month,
    required this.firstYear,
    required this.lastYear,
    this.minDate,
    this.maxDate,
    this.dayOnly = false,
    this.title,
  });

  final DateTime month;
  final int firstYear;
  final int lastYear;

  /// Bounds for the day when used for a date field.
  final DateTime? minDate;
  final DateTime? maxDate;

  /// True for date fields: the dialog returns a full date, chosen from day, month and year dropdowns.
  final bool dayOnly;

  final String? title;

  @override
  State<_MonthYearDialog> createState() => _MonthYearDialogState();
}

class _MonthYearDialogState extends State<_MonthYearDialog> {
  late int _d;
  late int _m;
  late int _y;

  @override
  void initState() {
    super.initState();
    // Start inside the allowed range, so the chosen date is never out of bounds on open.
    final first = widget.minDate ?? DateTime(widget.firstYear);
    final last = widget.maxDate ?? DateTime(widget.lastYear, 12, 31);
    var start = widget.month;
    if (start.isBefore(first)) start = first;
    if (start.isAfter(last)) start = last;
    _d = start.day;
    _m = start.month;
    _y = start.year;
  }

  int get _daysInMonth => DateTime.utc(_y, _m + 1, 0).day;

  DateTime? get _chosenDay {
    final day = _d > _daysInMonth ? _daysInMonth : _d;
    final date = DateTime(_y, _m, day);
    final first = widget.minDate ?? DateTime(widget.firstYear);
    final last = widget.maxDate ?? DateTime(widget.lastYear, 12, 31);
    if (date.isBefore(first) || date.isAfter(last)) return null;
    return date;
  }

  Widget _dropdown<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: const OutlineInputBorder(),
      ),
      child: DropdownButtonHideUnderline(
        child: Theme(
          // Hover and highlight use the app's accent instead of Flutter's grey.
          data: Theme.of(context).copyWith(
            hoverColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
            highlightColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.18),
            focusColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
          ),
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            isDense: true,
            menuMaxHeight: 320,
            style: const TextStyle(fontSize: 15, color: Colors.black87),
            items: items,
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }

  Widget get _dayField => _dropdown<int>(
        label: tr('mcal_label_day'),
        value: _d > _daysInMonth ? _daysInMonth : _d,
        items: [
          for (var d = 1; d <= _daysInMonth; d++) DropdownMenuItem(value: d, child: Text('$d')),
        ],
        onChanged: (v) => setState(() => _d = v ?? _d),
      );

  Widget get _monthField => _dropdown<int>(
        label: tr('mcal_label_month'),
        value: _m,
        items: [
          for (var i = 1; i <= 12; i++) DropdownMenuItem(value: i, child: Text(monthLongNames[i - 1])),
        ],
        onChanged: (v) => setState(() => _m = v ?? _m),
      );

  Widget get _yearField => _dropdown<int>(
        label: tr('mcal_label_year'),
        value: _y,
        items: [
          for (var y = widget.firstYear; y <= widget.lastYear; y++) DropdownMenuItem(value: y, child: Text('$y')),
        ],
        onChanged: (v) => setState(() => _y = v ?? _y),
      );

  /// Opens the calendar for the chosen month, then closes this dialog with the exact day picked.
  Future<void> _pickDay() async {
    final first = widget.minDate ?? DateTime(widget.firstYear);
    final last = widget.maxDate ?? DateTime(widget.lastYear, 12, 31);
    var initial = DateTime(_y, _m, _d > _daysInMonth ? _daysInMonth : _d);
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null && mounted) {
      Navigator.pop(context, DateTime(picked.year, picked.month, picked.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final chosen = _chosenDay;
    // A compact panel of at most 320 px, narrower when the screen is narrower.
    final room = MediaQuery.sizeOf(context).width - 120;
    final panelWidth = room < 320 ? room : 320.0;

    return AlertDialog(
      title: Text(widget.title ?? tr('mcal_go_to')),
      // Fills whatever width the dialog gives on a phone, so the dropdowns never overflow.
      content: SizedBox(
        width: panelWidth,
        child: widget.dayOnly
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(flex: 2, child: _dayField),
                      const SizedBox(width: 8),
                      Expanded(flex: 3, child: _yearField),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _monthField,
                ],
              )
            : Row(
                children: [
                  Expanded(child: _monthField),
                  const SizedBox(width: 8),
                  Expanded(child: _yearField),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('common_cancel')),
        ),
        if (widget.dayOnly)
          FilledButton(
            onPressed: chosen == null ? null : () => Navigator.pop(context, chosen),
            child: Text(tr('mcal_choose')),
          )
        else ...[
          TextButton(
            onPressed: _pickDay,
            child: Text(tr('mcal_pick_day')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, DateTime.utc(_y, _m, 1)),
            child: Text(tr('mcal_show_month')),
          ),
        ],
      ],
    );
  }
}

/// Clock picker in the app's colours. Uses the phone's 12 or 24 hour setting.
Future<TimeOfDay?> pickTime({
  required BuildContext context,
  TimeOfDay? initial,
  String? helpText,
}) {
  return showTimePicker(
    context: context,
    initialTime: initial ?? TimeOfDay.now(),
    helpText: helpText,
  );
}

/// A date and a time, chosen in turn with the calendar and then the clock. Returns null when the date is cancelled.
Future<DateTime?> pickDateTime({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
}) async {
  final d = await pickDate(
    context: context,
    initialDate: initialDate,
    firstDate: firstDate,
    lastDate: lastDate,
    helpText: helpText,
  );
  if (d == null || !context.mounted) return null;
  final t = await pickTime(
    context: context,
    initial: TimeOfDay(hour: initialDate.hour, minute: initialDate.minute),
    helpText: tr('mcal_time'),
  );
  final time =
      t ?? TimeOfDay(hour: initialDate.hour, minute: initialDate.minute);
  return DateTime(d.year, d.month, d.day, time.hour, time.minute);
}
