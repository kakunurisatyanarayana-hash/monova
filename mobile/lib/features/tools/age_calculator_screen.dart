import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/i18n.dart';
import '../../core/date_calc.dart';
import '../../core/format.dart';
import '../../core/horoscope.dart';
import '../../core/theme.dart';

/// Exact age from a date of birth, on any date you choose. Results appear once a birth date is picked.
class AgeCalculatorScreen extends StatefulWidget {
  const AgeCalculatorScreen({super.key, this.initialParams});
  final Map<String, dynamic>? initialParams;

  @override
  State<AgeCalculatorScreen> createState() => _AgeCalculatorScreenState();
}

class _AgeCalculatorScreenState extends State<AgeCalculatorScreen> {
  DateTime? _birth;
  DateTime _on = DateCalc.dayOnly(DateTime.now());

  /// Optional. The birth time is needed for the moon sign and nakshatra.
  TimeOfDay? _birthTime;

  /// Hours ahead of UTC at the place of birth. India is +5.5.
  double _utcOffset = 5.5;

  @override
  void didUpdateWidget(covariant AgeCalculatorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialParams != oldWidget.initialParams &&
        widget.initialParams != null) {
      _applyInitialParams(widget.initialParams);
    }
  }

  @override
  void initState() {
    super.initState();
    _applyInitialParams(widget.initialParams);
  }

  void _applyInitialParams(Map<String, dynamic>? p) {
    if (p == null) return;
    if (p['birthDate'] is String) _birth = DateTime.tryParse(p['birthDate']);
    if (p['targetDate'] is String)
      _on = DateTime.tryParse(p['targetDate']) ?? _on;
    if (p['birthTime'] is String) {
      final parts = (p['birthTime'] as String).split(':');
      _birthTime = TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    String? error;
    AgeResult? result;
    if (_birth != null) {
      try {
        result = AgeCalc.between(birth: _birth!, on: _on);
      } on ArgumentError catch (e) {
        error = '${e.message}';
      }
    }

    return CalcPage(
      title: tr('fin_age_title'),
      children: [
        if (result != null) ...[
          CalcHeroTile(
            label: tr('fin_age_exact'),
            value: trf('fin_age_years', {'years': result.years}),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              trf('fin_age_months_days', {
                'months': result.months,
                'days': result.days,
              }),
              style: TextStyle(
                color: c.ink,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
        CalcCard(
          title: tr('fin_age_dates'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CalcDateField(
                label: tr('fin_age_dob'),
                value: _birth,
                firstYear: 1900,
                onChanged: (d) => setState(() => _birth = d),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CalcDateField(
                      label: tr('fin_age_on'),
                      value: _on,
                      firstYear: 1900,
                      onChanged: (d) => setState(
                        () => _on = d ?? DateCalc.dayOnly(DateTime.now()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () =>
                        setState(() => _on = DateCalc.dayOnly(DateTime.now())),
                    child: Text(tr('fin_age_today')),
                  ),
                ],
              ),
            ],
          ),
        ),
        CalcCard(
          title: tr('fin_age_birth_time'),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime:
                          _birthTime ?? const TimeOfDay(hour: 12, minute: 0),
                    );
                    if (picked != null) setState(() => _birthTime = picked);
                  },
                  icon: const Icon(Icons.schedule_rounded, size: 18),
                  label: Text(
                    _birthTime == null
                        ? tr('fin_age_set_time')
                        : _birthTime!.format(context),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 110,
                child: TextFormField(
                  key: const ValueKey('utc-offset'),
                  initialValue: _utcOffset.toString(),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: tr('fin_age_utc'),
                    helperText: tr('fin_age_utc_help'),
                    isDense: true,
                  ),
                  onChanged: (v) {
                    final parsed = double.tryParse(v.trim());
                    if (parsed != null && parsed >= -12 && parsed <= 14)
                      setState(() => _utcOffset = parsed);
                  },
                ),
              ),
            ],
          ),
        ),
        if (_birth == null)
          CalcCard(
            child: Text(tr('fin_age_pick'), style: TextStyle(color: c.muted)),
          )
        else if (error != null)
          CalcCard(
            child: Text(
              error,
              style: TextStyle(color: c.expense, fontWeight: FontWeight.w600),
            ),
          )
        else if (result != null) ...[
          CalcStatGrid(
            items: [
              (tr('fin_age_total_days'), '${result.totalDays}'),
              (tr('fin_age_total_weeks'), '${result.totalWeeks}'),
              (tr('fin_age_total_months'), '${result.totalMonths}'),
              (tr('fin_age_born_on'), result.bornOn),
              (tr('fin_age_next_bday'), dayLabel(result.nextBirthday)),
              (tr('fin_age_days_until'), '${result.daysToNextBirthday}'),
            ],
          ),
          const SizedBox(height: 12),
          _BirthDetails(
            report: horoscopeFor(
              DateTime(
                _birth!.year,
                _birth!.month,
                _birth!.day,
                _birthTime?.hour ?? 0,
                _birthTime?.minute ?? 0,
              ),
              hasBirthTime: _birthTime != null,
              utcOffsetHours: _utcOffset,
            ),
          ),
        ],
      ],
    );
  }
}

/// Birth details worked out from the date alone: Western and Vedic sun sign, Chinese zodiac, life path number.
class _BirthDetails extends StatelessWidget {
  const _BirthDetails({required this.report});

  final HoroscopeReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final w = report.western;
    return CalcCard(
      title: tr('fin_age_details'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _detail(
            c,
            tr('fin_age_western'),
            '${w.name} (${w.dates})',
            trf('fin_age_element_ruler', {
              'element': w.element,
              'ruler': w.ruler,
            }),
          ),
          _detail(
            c,
            tr('fin_age_vedic_sun'),
            report.sunRashi,
            tr('fin_age_vedic_sun_note'),
          ),
          if (report.hasBirthTime)
            _detail(
              c,
              tr('fin_age_vedic_moon'),
              report.moonRashi ?? '-',
              tr('fin_age_vedic_moon_note'),
            ),
          if (report.hasBirthTime)
            _detail(
              c,
              tr('fin_age_nakshatra'),
              trf('fin_age_nakshatra_pada', {
                'name': report.nakshatra,
                'pada': report.nakshatraPada,
              }),
              tr('fin_age_nakshatra_note'),
            ),
          if (!report.hasBirthTime)
            _detail(
              c,
              tr('fin_age_moon_nak'),
              tr('fin_age_need_time'),
              tr('fin_age_add_time'),
            ),
          _detail(
            c,
            tr('fin_age_chinese'),
            '${report.chineseElement} ${report.chineseAnimal}',
            tr('fin_age_chinese_note'),
          ),
          _detail(
            c,
            tr('fin_age_life_path'),
            '${report.lifePath}',
            report.lifePathMeaning,
          ),
          const SizedBox(height: 4),
          Text(w.traits, style: TextStyle(color: c.ink, height: 1.4)),
          const SizedBox(height: 10),
          Text(
            tr('fin_age_disclaimer'),
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _detail(MonovaColors c, String label, String value, String note) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: c.muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: c.ink,
              ),
            ),
            Text(note, style: TextStyle(color: c.muted, fontSize: 12)),
          ],
        ),
      );
}
