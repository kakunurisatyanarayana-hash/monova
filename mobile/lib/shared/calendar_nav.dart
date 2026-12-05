import 'package:flutter/material.dart';

const monthLongNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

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
          tooltip: 'Previous month',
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
        TextButton(onPressed: onToday, child: const Text('Today')),
        IconButton(
          tooltip: 'Next month',
          onPressed: () =>
              onPicked(DateTime.utc(month.year, month.month + 1, 1)),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

/// Date fields: year and month dropdowns, then the day calendar. Same parameters as [showDatePicker].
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
      title: helpText ?? 'Choose date',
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
    this.title = 'Go to',
  });

  final DateTime month;
  final int firstYear;
  final int lastYear;

  /// Bounds for the day calendar when used for a date field.
  final DateTime? minDate;
  final DateTime? maxDate;

  /// True for date fields: the dialog must return a day, not a month.
  final bool dayOnly;

  final String title;

  @override
  State<_MonthYearDialog> createState() => _MonthYearDialogState();
}

class _MonthYearDialogState extends State<_MonthYearDialog> {
  late int _m = widget.month.month;
  late int _y = widget.month.year.clamp(widget.firstYear, widget.lastYear);

  /// The year can be typed; the chips below are quick picks around the selected year.
  late final TextEditingController _yearText = TextEditingController(
    text: '$_y',
  );

  /// Seven years: the selected one and three either side, kept inside the allowed range.
  List<int> get _nearYears {
    var from = _y - 3;
    if (from < widget.firstYear) from = widget.firstYear;
    if (from > widget.lastYear - 6) from = widget.lastYear - 6;
    return [for (var y = from; y <= from + 6; y++) y];
  }

  void _setYear(int y) {
    setState(() => _y = y);
    _yearText.text = '$y';
  }

  @override
  void dispose() {
    _yearText.dispose();
    super.dispose();
  }

  /// Shown under the year field once four digits are typed outside the allowed range.
  String? _yearError() {
    final text = _yearText.text;
    if (text.length < 4) return null;
    final y = int.tryParse(text);
    if (y != null && y >= widget.firstYear && y <= widget.lastYear) return null;
    return 'Enter a year from ${widget.firstYear} to ${widget.lastYear}';
  }

  Future<void> _pickDay() async {
    var initial = (_y == widget.month.year && _m == widget.month.month)
        ? widget.month
        : DateTime(_y, _m, 1);
    final first = widget.minDate ?? DateTime(widget.firstYear);
    final last = widget.maxDate ?? DateTime(widget.lastYear, 12, 31);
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
    return AlertDialog(
      title: Text(widget.title),
      // Months and years are tappable chips that wrap onto several rows, so nothing overlaps on a narrow phone.
      // Scrolls on short phones instead of overflowing the dialog.
      content: SingleChildScrollView(
        child: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Month',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 1; i <= 12; i++)
                    ChoiceChip(
                      label: Text(monthLongNames[i - 1].substring(0, 3)),
                      selected: _m == i,
                      onSelected: (_) => setState(() => _m = i),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Year', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              TextField(
                controller: _yearText,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: InputDecoration(
                  isDense: true,
                  counterText: '',
                  hintText: 'Type a year',
                  errorText: _yearError(),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (text) {
                  final y = int.tryParse(text);
                  if (y != null &&
                      y >= widget.firstYear &&
                      y <= widget.lastYear) {
                    setState(() => _y = y);
                  } else {
                    setState(() {});
                  }
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final y in _nearYears)
                    ChoiceChip(
                      label: Text('$y'),
                      selected: _y == y,
                      onSelected: (_) => _setYear(y),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        if (widget.dayOnly)
          FilledButton(onPressed: _pickDay, child: const Text('Choose day'))
        else ...[
          TextButton(onPressed: _pickDay, child: const Text('Pick a day')),
          FilledButton(
            onPressed: () => Navigator.pop(context, DateTime.utc(_y, _m, 1)),
            child: const Text('Show month'),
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
    helpText: 'Time',
  );
  final time =
      t ?? TimeOfDay(hour: initialDate.hour, minute: initialDate.minute);
  return DateTime(d.year, d.month, d.day, time.hour, time.minute);
}
