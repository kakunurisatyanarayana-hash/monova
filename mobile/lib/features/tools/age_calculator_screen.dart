import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/date_calc.dart';
import '../../core/format.dart';
import '../../core/horoscope.dart';
import '../../core/theme.dart';

/// Exact age from a date of birth, on any date you choose. Results appear once a birth date is picked.
class AgeCalculatorScreen extends StatefulWidget {
  const AgeCalculatorScreen({super.key});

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
      title: 'Age calculator',
      children: [
        if (result != null) ...[
          CalcHeroTile(label: 'Exact age', value: '${result.years} years'),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text('${result.months} months, ${result.days} days', style: TextStyle(color: c.ink, fontSize: 17, fontWeight: FontWeight.w700)),
          ),
        ],
        CalcCard(
          title: 'Dates',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CalcDateField(label: 'Date of birth', value: _birth, firstYear: 1900, onChanged: (d) => setState(() => _birth = d)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CalcDateField(label: 'Calculate age on', value: _on, firstYear: 1900, onChanged: (d) => setState(() => _on = d ?? DateCalc.dayOnly(DateTime.now()))),
                  ),
                  const SizedBox(width: 8),
                  TextButton(onPressed: () => setState(() => _on = DateCalc.dayOnly(DateTime.now())), child: const Text('Today')),
                ],
              ),
            ],
          ),
        ),
        CalcCard(
          title: 'Birth time (optional)',
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showTimePicker(context: context, initialTime: _birthTime ?? const TimeOfDay(hour: 12, minute: 0));
                    if (picked != null) setState(() => _birthTime = picked);
                  },
                  icon: const Icon(Icons.schedule_rounded, size: 18),
                  label: Text(_birthTime == null ? 'Set time' : _birthTime!.format(context)),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 110,
                child: TextFormField(
                  key: const ValueKey('utc-offset'),
                  initialValue: _utcOffset.toString(),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'UTC offset', helperText: 'India 5.5', isDense: true),
                  onChanged: (v) {
                    final parsed = double.tryParse(v.trim());
                    if (parsed != null && parsed >= -12 && parsed <= 14) setState(() => _utcOffset = parsed);
                  },
                ),
              ),
            ],
          ),
        ),
        if (_birth == null)
          CalcCard(child: Text('Pick a date of birth to see the exact age.', style: TextStyle(color: c.muted)))
        else if (error != null)
          CalcCard(child: Text(error, style: TextStyle(color: c.expense, fontWeight: FontWeight.w600)))
        else if (result != null) ...[
          CalcStatGrid(items: [
            ('Total days', '${result.totalDays}'),
            ('Total weeks', '${result.totalWeeks}'),
            ('Total months', '${result.totalMonths}'),
            ('Born on a', result.bornOn),
            ('Next birthday', dayLabel(result.nextBirthday)),
            ('Days until it', '${result.daysToNextBirthday}'),
          ]),
          const SizedBox(height: 12),
          _BirthDetails(
            report: horoscopeFor(
              DateTime(_birth!.year, _birth!.month, _birth!.day, _birthTime?.hour ?? 0, _birthTime?.minute ?? 0),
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
      title: 'Birth details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _detail(c, 'Western sun sign', '${w.name} (${w.dates})', 'Element ${w.element} · ruled by ${w.ruler}'),
          _detail(c, 'Vedic sun sign (Rashi)', report.sunRashi, 'Exact to the minute when the birth time is given.'),
          if (report.hasBirthTime) _detail(c, 'Vedic moon sign', report.moonRashi ?? '-', 'Most used for Vedic predictions.'),
          if (report.hasBirthTime) _detail(c, 'Nakshatra', '${report.nakshatra} · pada ${report.nakshatraPada}', 'The lunar star. Can be off near its boundaries.'),
          if (!report.hasBirthTime) _detail(c, 'Moon sign and nakshatra', 'Need the time of birth', 'Add the time above to see them.'),
          _detail(c, 'Chinese zodiac', '${report.chineseElement} ${report.chineseAnimal}', 'Based on the calendar year.'),
          _detail(c, 'Life path number', '${report.lifePath}', report.lifePathMeaning),
          const SizedBox(height: 4),
          Text(w.traits, style: TextStyle(color: c.ink, height: 1.4)),
          const SizedBox(height: 10),
          Text(
            'Worked out from the date of birth on this device. It is for fun and self-reflection, not advice.',
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _detail(MonovaColors c, String label, String value, String note) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(value, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: c.ink)),
            Text(note, style: TextStyle(color: c.muted, fontSize: 12)),
          ],
        ),
      );
}
