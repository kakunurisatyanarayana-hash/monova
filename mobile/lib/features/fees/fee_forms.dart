import '../desk/live_host.dart';
import '../../core/fees/fee_structure.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/fees/fee_plan.dart';
import '../../core/fees/fee_store.dart';
import '../../core/widgets.dart';
import '../../core/format.dart';
import '../../core/input_rules.dart';
import '../../core/i18n.dart';

/// One input in a fee form.
class FeeField {
  const FeeField(
    this.key,
    this.label, {
    this.visible,
    this.number = false,
    this.maxPaise,
    this.date = false,
    this.optional = false,
    this.initial = '',
    this.choices = const {},
  });

  final bool Function(Map<String, String> choices)? visible;
  final String key;
  final String label;

  /// Amount in rupees; must be more than zero when filled in.
  final bool number;
  final int? maxPaise;

  /// Shows a date picker. The value is returned as yyyy-mm-dd.
  final bool date;
  final bool optional;
  final String initial;

  /// When set, shows a dropdown. Maps the value returned to the label shown.
  final Map<String, String> choices;
}

/// Rupees typed by the user, as paise. Null when the text is not a positive amount.
int? rupeesToPaise(String text) {
  final v = double.tryParse(text.trim().replaceAll(',', ''));
  if (v == null || !v.isFinite || v < 0.01 || v * 100 > 9007199254740991) {
    return null;
  }
  return (v * 100).round();
}

String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Shows a form and returns the typed values by key, or null when cancelled.
Future<Map<String, String>?> showFeeForm(
  BuildContext context, {
  required String title,
  required List<FeeField> fields,
}) => FormSheet.show<Map<String, String>>(
  context,
  title: title,
  child: _FeeFormBody(fields: fields),
);

class _FeeFormBody extends StatefulWidget {
  const _FeeFormBody({required this.fields});

  final List<FeeField> fields;

  @override
  State<_FeeFormBody> createState() => _FeeFormBodyState();
}

class _FeeFormBodyState extends State<_FeeFormBody> {
  late final Map<String, TextEditingController> _text = {
    for (final f in widget.fields)
      if (!f.date && f.choices.isEmpty)
        f.key: TextEditingController(text: f.initial),
  };
  late final Map<String, DateTime> _dates = {
    for (final f in widget.fields)
      if (f.date) f.key: DateTime.tryParse(f.initial) ?? DateTime.now(),
  };
  late final Map<String, String> _choice = {
    for (final f in widget.fields)
      if (f.choices.isNotEmpty)
        f.key: f.choices.containsKey(f.initial)
            ? f.initial
            : f.choices.keys.first,
  };
  String? _error;

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate(String key) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dates[key]!,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _dates[key] = picked);
  }

  void _save() {
    final out = <String, String>{};
    for (final f in widget.fields) {
      if (f.visible?.call(_choice) == false) continue;
      if (_choice.containsKey('schedule') &&
          ['from', 'months', 'day'].contains(f.key)) {
        if (_choice['schedule'] == '') continue;
        if (!f.date) {
          final n = int.tryParse(_text[f.key]!.text.trim()) ?? 0;
          if (n < 1 || n > (f.key == 'months' ? 24 : 28)) {
            setState(() => _error = f.label);
            return;
          }
        }
      }
      if (f.date) {
        out[f.key] = ymd(_dates[f.key]!);
        continue;
      }
      if (f.choices.isNotEmpty) {
        out[f.key] = _choice[f.key]!;
        continue;
      }
      final v = _text[f.key]!.text.trim();
      if (v.isEmpty && !f.optional) {
        setState(() => _error = trf('fee_required', {'field': f.label}));
        return;
      }
      if (f.number && v.isNotEmpty && rupeesToPaise(v) == null) {
        setState(() => _error = trf('fee_positive', {'field': f.label}));
        return;
      }
      if (f.maxPaise != null &&
          v.isNotEmpty &&
          (rupeesToPaise(v) ?? 0) > f.maxPaise!) {
        setState(() => _error = tr('trade_limit'));
        return;
      }
      out[f.key] = v;
    }
    Navigator.of(context).pop(out);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final f in widget.fields)
          if (f.visible?.call(_choice) != false &&
              (_choice['schedule'] != '' ||
                  !['from', 'months', 'day'].contains(f.key)))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!f.date) ...[
                    Text(
                      f.optional
                          ? trf('fee_optional_label', {'label': f.label})
                          : f.label,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 6),
                  ],
                  f.choices.isNotEmpty
                      ? DropdownButtonFormField<String>(
                          initialValue: _choice[f.key],
                          isExpanded: true,
                          isDense: false,
                          itemHeight: null,
                          items: [
                            for (final e in f.choices.entries)
                              DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _choice[f.key] = v);
                          },
                        )
                      : f.date
                      ? OutlinedButton.icon(
                          icon: const Icon(
                            Icons.calendar_today_rounded,
                            size: 18,
                          ),
                          label: Text(
                            '${f.label} · ${dayLabel(_dates[f.key]!)}',
                          ),
                          onPressed: () => _pickDate(f.key),
                        )
                      : TextField(
                          controller: _text[f.key],
                          inputFormatters: f.number ? amountFormatters : null,
                          keyboardType: f.number
                              ? const TextInputType.numberWithOptions(
                                  decimal: true,
                                )
                              : TextInputType.text,
                          decoration: InputDecoration(
                            helperText: f.maxPaise == null
                                ? null
                                : trf('trade_maximum', {
                                    'amount': money(f.maxPaise! / 100),
                                  }),
                            helperMaxLines: 3,
                            prefixText: f.number ? '₹ ' : null,
                          ),
                        ),
                ],
              ),
            ),
        FormErrorLine(_error),
        const SizedBox(height: 8),
        FilledButton(onPressed: _save, child: Text(tr('fee_save'))),
      ],
    );
  }
}

/// Runs a rule change on one plan and saves it. Rule errors are shown as a message and nothing is saved.
Future<FeePlan?> runFeeChange(
  BuildContext context,
  String planId,
  FeePlan Function(FeePlan plan) change,
) async {
  try {
    return await inModule(
      context,
      () => FeeStore.update(planId, change),
      write: true,
    );
  } on ArgumentError catch (e) {
    _say(context, feeRuleMessage('${e.message}'));
  } on StateError catch (e) {
    _say(
      context,
      e.message == 'This fee plan was not found.'
          ? tr('fee_plan_not_found')
          : tr('trade_check'),
    );
  }
  return null;
}

String feeRuleMessage(String message) {
  if (currentLang == AppLang.en) return message;
  if (message.contains('already')) {
    return tr(
      message.contains('roll number') ? 'trade_duplicate' : 'trade_exists',
    );
  }
  if (message.contains('more than zero') || message.contains('negative')) {
    return trf('fee_positive', {'field': tr('fee_amount')});
  }
  if (message.contains('more than the amount') ||
      message.contains('has left')) {
    return tr('trade_limit');
  }
  if (message.contains('Refund the payment first')) return tr('trade_refund');
  if (message.contains('student')) {
    return tr(
      message.startsWith('Choose')
          ? 'fee_choose_student'
          : 'fee_student_not_found',
    );
  }
  if (message.contains('24 months')) return tr('fee_months_error');
  if (message.contains('at least one fee')) return tr('fee_add_fee');
  if (message.contains('reason')) {
    return trf('fee_required', {'field': tr('fee_reason')});
  }
  if (message.contains('receives')) {
    return trf('fee_required', {'field': tr('fee_paid_to')});
  }
  return tr('trade_check');
}

void _say(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text(message)));
}

/// Each flow asks for the details, then applies the change. Each returns the updated plan, or null when cancelled or refused.
class FeeFlows {
  FeeFlows._();

  static Future<FeePlan?> addStudent(
    BuildContext context,
    String planId, {
    FeeStudent? initial,
    List<FeeSchedule> schedules = const [],
    String group = '',
    String section = '',
  }) async {
    final m = await showFeeForm(
      context,
      title: initial == null ? tr('fee_add_student') : tr('trade_edit'),
      fields: [
        FeeField('name', tr('fee_student_name'), initial: initial?.name ?? ''),
        FeeField(
          'group',
          tr('trade_className'),
          optional: true,
          initial: initial?.group ?? group,
        ),
        FeeField(
          'section',
          tr('trade_section'),
          optional: true,
          initial: initial?.section ?? section,
        ),
        FeeField(
          'roll',
          tr('trade_roll'),
          optional: true,
          initial: initial?.roll ?? '',
        ),
        FeeField(
          'contact',
          tr('fee_contact'),
          optional: true,
          initial: initial?.contact ?? '',
        ),
        if (initial == null && schedules.isNotEmpty) ...[
          FeeField(
            'schedule',
            tr('fee_schedule_label'),
            choices: {
              '': tr('staff_later'),
              for (final s in schedules) s.id: s.name,
            },
          ),
          FeeField('from', tr('prop_pay_date'), date: true),
          FeeField('months', tr('fee_months_hint')),
          FeeField('day', tr('fee_due_day_hint')),
        ],
      ],
    );
    if (m == null || !context.mounted) return null;
    final selected = m['schedule'] ?? '';
    final months = int.tryParse(m['months'] ?? '') ?? 0;
    final day = int.tryParse(m['day'] ?? '') ?? 0;
    if (selected.isNotEmpty &&
        (months < 1 || months > 24 || day < 1 || day > 28)) {
      _say(context, tr('trade_check'));
      return null;
    }
    final student = FeeStudent(
      id: initial?.id ?? FeeStore.newId('stu'),
      name: m['name']!,
      group: m['group']!,
      section: m['section']!,
      roll: m['roll']!,
      contact: m['contact']!,
    );
    return runFeeChange(context, planId, (p) {
      if (initial != null) return p.editStudent(student);
      final next = p.addStudent(student);
      if (selected.isEmpty) return next;
      return next.assignSchedule(
        studentIds: [student.id],
        scheduleId: selected,
        from: DateTime.parse(m['from']!),
        months: months,
        dueDay: day,
        at: DateTime.now(),
      );
    });
  }

  static Future<FeePlan?> addFee(
    BuildContext context,
    String planId,
    FeeStudent student,
  ) async {
    final m = await showFeeForm(
      context,
      title: trf('fee_add_fee_for', {'name': student.name}),
      fields: [
        FeeField('title', tr('fee_fee_hint')),
        FeeField('amount', tr('fee_amount'), number: true),
        FeeField(
          'due',
          tr('fee_due_date'),
          date: true,
          initial: ymd(DateTime.now().add(const Duration(days: 30))),
        ),
      ],
    );
    if (m == null || !context.mounted) return null;
    final paise = rupeesToPaise(m['amount']!);
    if (paise == null) return null;
    return runFeeChange(
      context,
      planId,
      (p) => p.addItem(
        FeeItem(
          id: FeeStore.newId('fee'),
          studentId: student.id,
          title: m['title']!,
          amountPaise: paise,
          dueDate: DateTime.parse(m['due']!),
        ),
      ),
    );
  }

  static Future<FeePlan?> recordPayment(
    BuildContext context,
    String planId,
    FeeStudent student,
  ) async {
    final m = await showFeeForm(
      context,
      title: trf('fee_pay_for', {'name': student.name}),
      fields: [
        FeeField('payer', tr('fee_paid_by'), initial: tr('fee_parent')),
        FeeField('amount', tr('fee_amount'), number: true),
        FeeField(
          'date',
          tr('fee_date'),
          date: true,
          initial: ymd(DateTime.now()),
        ),
      ],
    );
    if (m == null || !context.mounted) return null;
    final paise = rupeesToPaise(m['amount']!);
    if (paise == null) return null;
    final now = DateTime.now();
    return runFeeChange(
      context,
      planId,
      (p) => p.recordPayment(
        id: FeeStore.newId('pay'),
        studentId: student.id,
        payerName: m['payer']!,
        paise: paise,
        date: DateTime.parse(m['date']!),
        at: now,
      ),
    );
  }

  static Future<FeePlan?> adjust(
    BuildContext context,
    String planId,
    FeeItem item, {
    required FeeAdjustmentKind kind,
    required int maxPaise,
  }) async {
    final label = kind == FeeAdjustmentKind.waiver
        ? tr('fee_waive_part_of')
        : tr('fee_discount');
    final m = await showFeeForm(
      context,
      title: '$label: ${feeItemLabel(item)}',
      fields: [
        FeeField(
          'amount',
          tr('fee_amount_reduce'),
          number: true,
          maxPaise: maxPaise,
        ),
        FeeField('reason', tr('fee_reason_scholarship'), optional: true),
      ],
    );
    if (m == null || !context.mounted) return null;
    final paise = rupeesToPaise(m['amount']!);
    if (paise == null) return null;
    final now = DateTime.now();
    return runFeeChange(
      context,
      planId,
      (p) => p.addAdjustment(
        FeeAdjustment(
          id: FeeStore.newId('adj'),
          feeItemId: item.id,
          kind: kind,
          paise: paise,
          reason: m['reason']!,
          at: now,
        ),
      ),
    );
  }

  static Future<FeePlan?> refund(
    BuildContext context,
    String planId,
    FeePayment payment, {
    required int maxPaise,
  }) async {
    final m = await showFeeForm(
      context,
      title: trf('fee_refund_payment_of', {'payer': payment.payerName}),
      fields: [
        FeeField(
          'amount',
          tr('fee_amount_refund'),
          number: true,
          maxPaise: maxPaise,
        ),
        FeeField('reason', tr('fee_reason'), optional: true),
      ],
    );
    if (m == null || !context.mounted) return null;
    final paise = rupeesToPaise(m['amount']!);
    if (paise == null) return null;
    final now = DateTime.now();
    return runFeeChange(
      context,
      planId,
      (p) => p.addRefund(
        id: FeeStore.newId('ref'),
        paymentId: payment.id,
        paise: paise,
        reason: m['reason']!,
        at: now,
      ),
    );
  }
}

/// Keep manual names and stored period identifiers unchanged.
String feeItemLabel(FeeItem item) {
  final period = item.period;
  if (period == null || item.scheduleId == null) return item.title;
  String replaceSuffix(String suffix, String label) {
    if (!item.title.endsWith(' $suffix')) return item.title;
    return '${item.title.substring(0, item.title.length - suffix.length - 1)} \u00b7 $label';
  }

  if (period == 'once') return replaceSuffix(period, tr('fee_once'));
  final term = RegExp(r'^AY(\d{4})-T([1-3])$').firstMatch(period);
  if (term != null) {
    final year = int.parse(term[1]!);
    final range = '$year-${(year + 1) % 100}';
    return replaceSuffix(
      'Term ${term[2]}, $range',
      "${trf('trade_term', {'n': term[2]})}, $range",
    );
  }
  final date = DateTime.tryParse('$period-01');
  return date == null
      ? item.title
      : replaceSuffix(period, monthLabel(date.year, date.month));
}

/// Localized labels for each fee status.
String feeStatusLabel(FeeStatus s) => switch (s) {
  FeeStatus.waived => tr('fee_waived'),
  FeeStatus.paid => tr('fee_paid'),
  FeeStatus.partial => tr('fee_partly_paid'),
  FeeStatus.overdue => tr('fee_overdue'),
  FeeStatus.unpaid => tr('fee_unpaid'),
};
