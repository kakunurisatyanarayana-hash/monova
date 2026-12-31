import '../../shared/product_scan.dart';
import '../../core/scan_suggestion.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/bill_scanner.dart';
import '../../core/credit_ledger.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/input_rules.dart';
import '../../core/theme.dart';
import '../../shared/calendar_nav.dart';

/// Quick shop credit: only the amount is required. Detailed bills use the same record format.
class CreditBillEntryForm extends StatefulWidget {
  const CreditBillEntryForm({
    super.key,
    required this.defaultBiller,
    this.chargesInterest = false,
  });
  final String defaultBiller;
  final bool chargesInterest;
  @override
  State<CreditBillEntryForm> createState() => _CreditBillEntryFormState();
}

class _CreditBillEntryFormState extends State<CreditBillEntryForm> {
  final _amount = TextEditingController();
  final _description = TextEditingController();
  final _gross = TextEditingController();
  final _notes = TextEditingController();
  late final _biller = TextEditingController(text: widget.defaultBiller);
  DateTime _date = dateOnly(DateTime.now());
  String? _error, _scanNote;
  bool _scanning = false;
  final _amountScan = ScanSuggestion<String>(),
      _descriptionScan = ScanSuggestion<String>();
  final _dateScan = ScanSuggestion<DateTime>();
  late final DateTime _initialDate;

  @override
  void initState() {
    super.initState();
    _initialDate = _date;
  }

  @override
  void dispose() {
    for (final c in [_amount, _description, _gross, _notes, _biller]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _date = dateOnly(picked));
  }

  Future<void> _scan({required bool camera}) async {
    if (_scanning) return;
    final amountBefore = _amount.text,
        descriptionBefore = _description.text,
        dateBefore = _date;
    final initialDate = _initialDate;
    setState(() => _scanning = true);
    try {
      final parsed = await scanBillPhoto(camera: camera);
      if (!mounted) return;
      setState(() {
        _date = _dateScan.apply(
          current: _date,
          before: dateBefore,
          suggested: parsed.date == null ? null : dateOnly(parsed.date!),
          empty: _date == initialDate,
        );
        // A merchant name must not replace the selected customer account.
        if (_biller.text.trim().isEmpty && parsed.billerName != null) {
          _biller.text = parsed.billerName!;
        }
        _description.text = _descriptionScan.apply(
          current: _description.text,
          before: descriptionBefore,
          suggested: parsed.itemsText.isEmpty ? null : parsed.itemsText,
          empty: _description.text.trim().isEmpty,
        );
        _amount.text = _amountScan.apply(
          current: _amount.text,
          before: amountBefore,
          suggested: parsed.amountRupees?.toStringAsFixed(2),
          empty: _amount.text.trim().isEmpty,
        );
        _scanNote = tr('simple_check_scan');
      });
    } on PhotoSelectionCancelled {
      return;
    } catch (_) {
      if (mounted) setState(() => _scanNote = tr('ledger_led_scan_none'));
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  void _save() {
    if (_scanning) return;
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    if (amount == null || !amount.isFinite || (amount * 100).round() <= 0) {
      setState(() => _error = tr('ledger_led_err_final'));
      return;
    }
    final gross = double.tryParse(_gross.text.replaceAll(',', '').trim());
    if (_gross.text.trim().isNotEmpty &&
        (gross == null || !gross.isFinite || gross < amount)) {
      setState(() => _error = tr('ledger_led_err_gross'));
      return;
    }
    final cents = (amount * 100).round();
    Navigator.pop(
      context,
      CreditBill(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        date: _date,
        billerName: _biller.text.trim(),
        description: _description.text.trim(),
        amountCents: gross == null ? cents : (gross * 100).round(),
        finalCents: cents,
        notes: _notes.text.trim(),
        enteredAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.defaultBiller,
          style: TextStyle(color: c.muted, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('credit-amount'),
          controller: _amount,
          autofocus: true,
          textInputAction: TextInputAction.done,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: amountFormatters,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            labelText: tr('simple_amount'),
            prefixText: '₹ ',
            hintText: '0',
          ),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _description,
          textCapitalization: TextCapitalization.sentences,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: tr('simple_item'),
            suffixIcon: ProductScanButton(controller: _description),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today_outlined, size: 17),
            label: Text(
              '${dateOnly(_date) == dateOnly(DateTime.now()) ? '${tr('simple_today')} · ' : ''}${dayLabel(_date)}',
            ),
          ),
        ),
        ExpansionTile(
          maintainState: true,
          tilePadding: EdgeInsets.zero,
          title: Text(tr('simple_more')),
          children: [
            MonovaFieldPair(
              first: OutlinedButton.icon(
                onPressed: _scanning ? null : () => _scan(camera: true),
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(tr('ledger_card_take')),
              ),
              second: OutlinedButton.icon(
                onPressed: _scanning ? null : () => _scan(camera: false),
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(tr('ledger_card_upload')),
              ),
            ),
            if (_scanNote != null)
              Text(_scanNote!, style: TextStyle(color: c.muted)),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                tr('ledger_led_amount_gross'),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _gross,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: amountFormatters,
              decoration: const InputDecoration(prefixText: '₹ '),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(labelText: tr('ledger_ent_notes')),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                tr('ledger_led_cust_name'),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            const SizedBox(height: 6),
            TextField(controller: _biller),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: TextStyle(color: c.expense)),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _scanning ? null : _save,
          child: Text(tr('simple_save_credit')),
        ),
        if (widget.chargesInterest)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              tr('ledger_led_purchase_interest'),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ),
      ],
    );
  }
}
