import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'agri_model.dart';

/// Money in paise, shown as "Rs." so the default PDF font can draw it.
String _rs(int paise) => 'Rs. ${(paise / 100).toStringAsFixed(2)}';

pw.Widget _title(String text) => pw.Text(text, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#2EB872')));

pw.Widget _line(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(children: [
        pw.Expanded(flex: 3, child: pw.Text(label, style: pw.TextStyle(color: PdfColor.fromHex('#6B7280')))),
        pw.Expanded(flex: 5, child: pw.Text(value, style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
      ]),
    );

pw.Widget _section(String text) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 12, bottom: 4),
      child: pw.Text(text, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
    );

pw.Widget _historyBlock(List<AgriEdit> edits) {
  if (edits.isEmpty) return pw.Text('No changes recorded.');
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      for (final e in edits)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 4),
          child: pw.Text('${e.at.toIso8601String().substring(0, 10)}: ${e.reason}\n   before: ${e.before}\n   after: ${e.after}', style: const pw.TextStyle(fontSize: 9)),
        ),
    ],
  );
}

/// The report for one crop lot: gross, deduction method and amount, net weight, rate and value, and its change history.
Future<Uint8List> buildLotReportPdf(CropLot lot, {required DateTime date}) async {
  final doc = pw.Document();
  final value = lot.valuePaise;
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    build: (_) => [
      _title('Crop lot report: ${lot.crop}'),
      pw.Text('Report date: ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}'),
      _section('Weight'),
      _line('Gross weight', '${lot.grossKg.toStringAsFixed(2)} kg'),
      _line('Deduction method', deductionLabelEnglish(lot.deduction.method)),
      _line('Deduction', '${lot.deductionTotalKg.toStringAsFixed(2)} kg'),
      _line('Net weight', '${lot.netKg.toStringAsFixed(2)} kg'),
      _section('Value'),
      _line('Rate per kg', lot.ratePerKgPaise == null ? 'Pending (not entered)' : _rs(lot.ratePerKgPaise!)),
      _line('Value of net weight', value == null ? 'Pending (rate not entered)' : _rs(value)),
      _section('Change history'),
      _historyBlock(lot.edits),
    ],
  ));
  return doc.save();
}

/// The settlement for one job: days, each worker's confirmed wages, pending days, commission, total, and change history.
/// [names] maps worker ids to names. Pending wages are shown as a count and are not added to the total.
Future<Uint8List> buildJobSettlementPdf(Job job, Map<String, String> names, {required DateTime date}) async {
  final doc = pw.Document();
  final s = jobSettlement(job);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    build: (_) => [
      _title('Job settlement: ${job.title}'),
      pw.Text('Report date: ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}'),
      _section('Days'),
      _line('Actual working days', '${job.actualDays}'),
      _line('Expected days', job.expectedDays == null ? 'Not set' : '${job.expectedDays}'),
      _line('Status', job.closed ? 'Closed' : 'Open'),
      _section('Workers'),
      pw.Table(
        border: pw.TableBorder.all(color: PdfColor.fromHex('#D1D5DB')),
        children: [
          pw.TableRow(children: [
            for (final h in ['Worker', 'Days present', 'Confirmed wages'])
              pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(h, style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
          ]),
          for (final id in job.workerIds)
            pw.TableRow(children: [
              pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(names[id] ?? id)),
              pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('${job.daysFor(id)}')),
              pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(_rs(job.confirmedFor(id)))),
            ]),
        ],
      ),
      _section('Totals'),
      _line('Confirmed wages', _rs(s.confirmedPaise)),
      _line('Commission', _rs(s.commissionPaise)),
      _line('Total payable now', _rs(s.totalPaise)),
      _line('Days with wage pending (not counted)', '${s.pendingWages}'),
      _section('Change history'),
      _historyBlock(job.edits),
    ],
  ));
  return doc.save();
}
