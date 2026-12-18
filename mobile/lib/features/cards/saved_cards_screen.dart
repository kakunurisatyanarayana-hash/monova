import '../../core/scan_suggestion.dart';
import 'package:monova_app/core/input_rules.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/card_rules.dart';
import '../../core/card_store.dart';
import '../../core/bill_scanner.dart';
import '../../core/card_scanner.dart';
import '../../core/i18n.dart';
import '../../core/photo_picker.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'card_visual.dart';

/// Cards saved on this device: the details and an optional photo of the card.
/// Android keeps the number in secure storage. The CVV is never asked for.
class SavedCardsScreen extends StatefulWidget {
  const SavedCardsScreen({super.key});

  @override
  State<SavedCardsScreen> createState() => _SavedCardsScreenState();
}

class _SavedCardsScreenState extends State<SavedCardsScreen> {
  List<CardRecord> _cards = [];
  bool _loaded = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    CardStore.load().then((cards) {
      if (!mounted) return;
      setState(() {
        _cards = cards;
        _loaded = true;
      });
    }).catchError((Object e) {
      debugPrint('Card load failed: $e');
      if (!mounted) return;
      setState(() {
        _loadError = e;
        _loaded = true;
      });
    });
  }

  bool _writing = false;

  Future<bool> _persist(List<CardRecord> cards) async {
    if (!mounted || _writing) return false;
    _writing = true;
    try {
      cards.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      await CardStore.save(cards);
      if (mounted) setState(() => _cards = cards);
      return true;
    } catch (_) {
      return false;
    } finally {
      _writing = false;
    }
  }

  Future<void> _add() => _editCard(null);
  Future<void> _edit(CardRecord card) => _editCard(card);

  Future<void> _editCard(CardRecord? initial) async {
    if (_writing) return;
    final saved = await FormSheet.show<bool>(
      context,
      title: tr(initial == null ? 'ledger_acc_add_card' : 'ledger_card_edit_title'),
      child: _CardEditor(
        initial: initial,
        persist: (record) => _persist([
          record,
          for (final c in _cards) if (c.id != record.id) c,
        ]),
      ),
    );
    if (!mounted || saved != true) return;
    final message = initial == null ? 'ledger_card_saved' : 'ledger_card_updated';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(message))));
  }

  Future<void> _delete(CardRecord card) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('ledger_card_del_title')),
        content: Text(trf('ledger_card_del_msg', {'title': card.title, 'masked': card.masked})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.monova.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common_delete')),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    final saved = await _persist(_cards.where((c) => c.id != card.id).toList());
    if (!mounted) return;
    final message = saved ? 'ledger_card_deleted' : 'ledger_card_saved_fail';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(message))));
  }

  void _openDetail(CardRecord card) {
    FormSheet.show<void>(
      context,
      title: card.title,
      child: _CardDetail(
        card: card,
        onEdit: () => _edit(card),
        onDelete: () => _delete(card),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(tr('ledger_card_title')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.filled(
              tooltip: tr('ledger_acc_add_card'),
              onPressed: _loaded && _loadError == null ? _add : null,
              icon: const Icon(Icons.add_rounded),
            ),
          ),
        ],
      ),
      body: !_loaded
          ? const LoadingBox()
          : _loadError != null
              ? EmptyState(
                  icon: Icons.credit_card_off_rounded,
                  title: tr('ledger_card_open_err'),
                  message: tr('ledger_card_open_err_msg'),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                  children: [
                    _StorageNotice(encrypted: CardStore.encrypted),
                    const SizedBox(height: 16),
                    if (_cards.isEmpty)
                      EmptyState(
                        icon: Icons.credit_card_rounded,
                        title: tr('ledger_card_none'),
                        message: tr('ledger_card_none_msg'),
                        actionLabel: tr('ledger_card_add_first'),
                        onAction: _add,
                      )
                    else
                      for (final card in _cards) ...[
                        _CardTile(card: card, onTap: () => _openDetail(card)),
                        const SizedBox(height: 10),
                      ],
                  ],
                ),
    );
  }
}

class _StorageNotice extends StatelessWidget {
  const _StorageNotice({required this.encrypted});

  final bool encrypted;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final color = encrypted ? c.income : c.warning;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(encrypted ? Icons.verified_user_rounded : Icons.warning_amber_rounded, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              encrypted
                  ? tr('ledger_card_secure')
                  : tr('ledger_card_plain'),
              style: TextStyle(color: c.ink, fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows the card photo if there is one, otherwise a gradient placeholder.
class _CardThumb extends StatelessWidget {
  const _CardThumb({required this.card, required this.width, required this.height});

  final CardRecord card;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final child = card.hasPhoto
        ? Image.memory(base64Decode(card.photoBase64), fit: BoxFit.cover, gaplessPlayback: true)
        : Container(
            decoration: BoxDecoration(gradient: c.aurora),
            alignment: Alignment.center,
            child: Icon(Icons.credit_card_rounded, color: c.onAccent, size: height * 0.5),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(width: width, height: height, child: child),
    );
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile({required this.card, required this.onTap});

  final CardRecord card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    // The card is drawn like a real one (network colours, chip, masked number); the line below names it.
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardVisual(card: card),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${card.title} · ${card.network}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.muted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardDetail extends StatefulWidget {
  const _CardDetail({required this.card, required this.onEdit, required this.onDelete});

  final CardRecord card;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  State<_CardDetail> createState() => _CardDetailState();
}

class _CardDetailState extends State<_CardDetail> {
  bool _revealed = false;

  CardRecord get card => widget.card;

  /// The full number shows for 30 seconds, then goes back to masked.
  void _toggleReveal() {
    setState(() => _revealed = !_revealed);
    if (_revealed) {
      Future<void>.delayed(const Duration(seconds: 30), () {
        if (mounted) setState(() => _revealed = false);
      });
    }
  }

  /// The full number goes to the clipboard only after the owner agrees, and is cleared 30 seconds later.
  Future<void> _confirmCopyNumber(String number) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('ledger_card_copy_title')),
        content: Text(tr('ledger_card_copy_msg')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('ledger_vault_copy'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _copy(tr('ledger_card_number'), number);
    Future<void>.delayed(const Duration(seconds: 30), () => Clipboard.setData(const ClipboardData(text: '')));
  }

  void _copy(String label, String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(trf('ledger_vault_copied', {'what': label}))));
  }

  void _closeThen(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardVisual(card: card),
        const SizedBox(height: 14),
        if (card.hasPhoto)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: Image.memory(base64Decode(card.photoBase64), fit: BoxFit.contain, gaplessPlayback: true),
            ),
          ),
        if (card.hasPhoto) const SizedBox(height: 12),
        _Line(label: tr('ledger_card_bank'), value: card.bank.isEmpty ? '-' : card.bank),
        _Line(label: tr('ledger_card_network'), value: card.network),
        _NumberLine(
          numberText: card.hasFullNumber && _revealed ? card.groupedNumber : card.masked,
          hasNumber: card.hasFullNumber,
          revealed: _revealed,
          onToggle: _toggleReveal,
          onCopy: () => _confirmCopyNumber(card.number),
        ),
        _Line(label: tr('ledger_card_valid'), value: card.expiryLabel),
        _Line(label: tr('ledger_card_holder'), value: card.holder.isEmpty ? '-' : card.holder),
        const SizedBox(height: 4),
        Text(
          !CardStore.keepsFullNumber
              ? tr('ledger_card_web_note')
              : card.hasFullNumber
                  ? tr('ledger_card_cvv_note')
                  : tr('ledger_card_no_full'),
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _closeThen(context, widget.onDelete),
                icon: Icon(Icons.delete_outline_rounded, color: c.expense),
                label: Text(tr('common_delete'), style: TextStyle(color: c.expense)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _closeThen(context, widget.onEdit),
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: Text(tr('ledger_edit')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The card number row: masked, or the full number while it is shown, with show and copy buttons.
class _NumberLine extends StatelessWidget {
  const _NumberLine({
    required this.numberText,
    required this.hasNumber,
    required this.revealed,
    required this.onToggle,
    required this.onCopy,
  });

  final String numberText;
  final bool hasNumber;
  final bool revealed;
  final VoidCallback onToggle;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(width: 120, child: Text(tr('ledger_card_number'), style: TextStyle(color: c.muted, fontSize: 13))),
          Expanded(child: Text(numberText, style: TextStyle(color: c.ink, fontWeight: FontWeight.w600))),
          if (hasNumber) ...[
            IconButton(
              tooltip: revealed ? tr('ledger_card_hide_number') : tr('ledger_card_show_number'),
              icon: Icon(revealed ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 18, color: c.accentStart),
              onPressed: onToggle,
            ),
            IconButton(
              tooltip: tr('ledger_card_copy_number'),
              icon: Icon(Icons.copy_rounded, size: 18, color: c.accentStart),
              onPressed: onCopy,
            ),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(width: 120, child: Text(label, style: TextStyle(color: c.muted, fontSize: 13))),
          Expanded(child: Text(value, style: TextStyle(color: c.ink, fontWeight: FontWeight.w600))),
          IconButton(
            tooltip: trf('ledger_card_copy_label', {'label': label}),
            icon: Icon(Icons.copy_rounded, size: 18, color: c.accentStart),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.of(context).clearSnackBars();
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(trf('ledger_vault_copied', {'what': label}))));
            },
          ),
        ],
      ),
    );
  }
}

/// Add or edit a card. When editing, the saved details are filled in; leaving the number empty keeps the saved number.
class _CardEditor extends StatefulWidget {
  const _CardEditor({this.initial, required this.persist});

  final Future<bool> Function(CardRecord) persist;

  final CardRecord? initial;

  @override
  State<_CardEditor> createState() => _CardEditorState();
}

class _CardEditorState extends State<_CardEditor> {
  late final _nickname = TextEditingController(text: widget.initial?.nickname ?? '');
  late final _bank = TextEditingController(text: widget.initial?.bank ?? '');
  late final _holder = TextEditingController(text: widget.initial?.holder ?? '');
  late final _number = TextEditingController(text: widget.initial?.number ?? '');
  late int _month = widget.initial?.expiryMonth ?? DateTime.now().month;
  late int _year = widget.initial?.expiryYear ?? DateTime.now().year;

  PickedPhoto? _newPhoto;
  bool _removePhoto = false;
  bool _busy = false;
  final _numberScan = ScanSuggestion<String>(), _holderScan = ScanSuggestion<String>(), _bankScan = ScanSuggestion<String>();
  final _expiryScan = ScanSuggestion<(int,int)>();
  late final (int,int) _initialExpiry;

  @override
  void initState() {
    super.initState();
    _initialExpiry = (_month,_year);
  }
  String? _scanNote;
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  late final List<int> _years = () {
    final now = DateTime.now().year;
    final start = widget.initial != null && widget.initial!.expiryYear < now ? widget.initial!.expiryYear : now;
    return [for (var y = start; y <= now + 15; y++) y];
  }();

  @override
  void dispose() {
    _nickname.dispose();
    _bank.dispose();
    _holder.dispose();
    _number.clear();
    _number.dispose();
    super.dispose();
  }

  /// Takes or picks a card photo, reads the number, expiry, name and bank from it, and fills them in for checking.
  Future<void> _takePhoto({required bool camera}) async {
    if (_busy) return;
    final beforeNumber = _number.text,
        beforeHolder = _holder.text,
        beforeBank = _bank.text;
    final beforeExpiry = (_month, _year);
    final defaultExpiry = _initialExpiry;
    setState(() => _busy = true);
    try {
      final result = await scanCardPhoto(camera: camera);
      final photo = result.photo;
      final p = result.parsed;
      final problem = photoError(photo.mimeType, photo.bytes.length);
      if (!mounted) return;
      setState(() {
        _error = problem;
        if (problem == null) {
          _newPhoto = photo;
          _removePhoto = false;
        }
        _number.text = _numberScan.apply(
          current: _number.text,
          before: beforeNumber,
          suggested: p.digits,
          empty: _number.text.trim().isEmpty,
        );
        _holder.text = _holderScan.apply(
          current: _holder.text,
          before: beforeHolder,
          suggested: p.holder,
          empty: _holder.text.trim().isEmpty,
        );
        _bank.text = _bankScan.apply(
          current: _bank.text,
          before: beforeBank,
          suggested: p.bank,
          empty: _bank.text.trim().isEmpty,
        );
        final expiry = _expiryScan.apply(
          current: (_month, _year),
          before: beforeExpiry,
          suggested: p.expiryMonth != null && p.expiryYear != null
              ? (p.expiryMonth!, p.expiryYear!)
              : null,
          empty: widget.initial == null && (_month, _year) == defaultExpiry,
        );
        _month = expiry.$1;
        _year = expiry.$2;
        if (!_years.contains(_year)) {
          _years.add(_year);
          _years.sort();
        }
        final found = [
          if (p.digits != null) tr('ledger_card_f_number'),
          if (p.expiryMonth != null) tr('ledger_card_f_expiry'),
          if (p.holder != null) tr('ledger_card_f_name'),
          if (p.bank != null) tr('ledger_card_f_bank'),
        ];
        _scanNote = found.isEmpty
            ? tr('ledger_card_scan_none')
            : trf('ledger_card_scan_found', {'items': found.join(', ')});
      });
    } on PhotoSelectionCancelled {
      return;
    } on BillScanException {
      if (mounted) setState(() => _error = tr('ledger_card_scan_none'));
    } catch (_) {
      if (mounted) setState(() => _error = tr('ledger_card_scan_none'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final initial = widget.initial;
    final digits = digitsOnly(_number.text);
    final bank = _bank.text.trim();
    final holder = _holder.text.trim();

    if (bank.isEmpty) {
      setState(() => _error = tr('ledger_card_err_bank'));
      return;
    }
    if (holder.isEmpty) {
      setState(() => _error = tr('ledger_card_err_holder'));
      return;
    }
    final numberProblem = digits.isNotEmpty ? cardNumberError(digits) : null;
    if (numberProblem != null) {
      setState(() => _error = numberProblem);
      return;
    }
    if (digits.isEmpty && initial == null) {
      setState(() => _error = tr('ledger_card_err_number'));
      return;
    }
    final expiry = expiryError(_month, _year, DateTime.now());
    if (expiry != null) {
      setState(() => _error = expiry);
      return;
    }

    // A typed number replaces the saved one; an empty field keeps it.
    final fullNumber = digits.isNotEmpty ? digits : (initial?.number ?? '');
    final last4 = digits.isNotEmpty ? lastFour(digits) : initial!.last4;
    final network = digits.isNotEmpty ? detectNetwork(digits) : initial!.network;
    final hasPhoto = !_removePhoto && (_newPhoto != null || (initial?.hasPhoto ?? false));
    final photo = _newPhoto;

    final record = CardRecord(
      id: initial?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      nickname: _nickname.text.trim(),
      bank: bank,
      network: network,
      number: CardStore.keepsFullNumber ? fullNumber : '',
      last4: last4,
      holder: holder,
      expiryMonth: _month,
      expiryYear: _year,
      updatedAt: DateTime.now(),
      photoBase64: !hasPhoto ? '' : (photo != null ? base64Encode(photo.bytes) : initial!.photoBase64),
      photoType: !hasPhoto ? '' : (photo != null ? photo.mimeType : initial!.photoType),
    );
    setState(() => _busy = true);
    final saved = await widget.persist(record);
    if (!mounted) return;
    if (!saved) {
      setState(() {
        _busy = false;
        _error = tr('ledger_card_saved_fail');
      });
      return;
    }
    _number.clear();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final initial = widget.initial;
    final showExisting = initial != null && initial.hasPhoto && !_removePhoto && _newPhoto == null;
    final photoBytes = _newPhoto?.bytes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), textInputAction: TextInputAction.next,
          controller: _bank,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: tr('ledger_card_bank'), prefixIcon: const Icon(Icons.account_balance_rounded)),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), textInputAction: TextInputAction.next,
          controller: _nickname,
          decoration: InputDecoration(labelText: tr('ledger_card_nickname'), hintText: tr('ledger_card_nick_hint'), prefixIcon: const Icon(Icons.label_outline_rounded)),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), textInputAction: TextInputAction.next,
          controller: _number,
          keyboardType: TextInputType.number,
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(19)],
          decoration: InputDecoration(
            labelText: tr('ledger_card_number'),
            hintText: initial == null ? tr('ledger_card_digits16') : (initial.hasFullNumber ? trf('ledger_card_keep_hint', {'masked': initial.masked}) : tr('ledger_card_type_full')),
            prefixIcon: const Icon(Icons.credit_card_rounded),
            helperText: CardStore.keepsFullNumber ? tr('ledger_card_helper_kept') : tr('ledger_card_helper_web'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), textInputAction: TextInputAction.next,
          controller: _holder,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(labelText: tr('ledger_card_holder_label'), prefixIcon: const Icon(Icons.badge_outlined)),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(

                key: ValueKey('month-$_month'),
                initialValue: _month,
                decoration: InputDecoration(labelText: tr('ledger_card_exp_month')),
                menuMaxHeight: 260,
                items: [for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text(m.toString().padLeft(2, '0')))],
                onChanged: (v) => setState(() => _month = v ?? _month),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<int>(

                key: ValueKey('year-$_year'),
                initialValue: _years.contains(_year) ? _year : _years.first,
                decoration: InputDecoration(labelText: tr('ledger_card_exp_year')),
                menuMaxHeight: 260,
                items: [for (final y in _years) DropdownMenuItem(value: y, child: Text('$y'))],
                onChanged: (v) => setState(() => _year = v ?? _year),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(tr('ledger_card_photo_title'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        MonovaFieldPair(
          first: OutlinedButton.icon(
            onPressed: _busy ? null : () => _takePhoto(camera: true),
            icon: const Icon(Icons.photo_camera_rounded, size: 18),
            label: Text(tr('ledger_card_take')),
          ),
          second: OutlinedButton.icon(
            onPressed: _busy ? null : () => _takePhoto(camera: false),
            icon: const Icon(Icons.upload_file_rounded, size: 18),
            label: Text(tr('ledger_card_upload')),
          ),
        ),
        if (photoBytes != null || showExisting) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: photoBytes != null
                  ? Image.memory(Uint8List.fromList(photoBytes), fit: BoxFit.contain)
                  : Image.memory(base64Decode(initial!.photoBase64), fit: BoxFit.contain),
            ),
          ),
          TextButton.icon(
            onPressed: () => setState(() {
              _newPhoto = null;
              _removePhoto = true;
            }),
            icon: Icon(Icons.delete_outline_rounded, color: c.expense, size: 18),
            label: Text(tr('ledger_card_remove_photo'), style: TextStyle(color: c.expense)),
          ),
        ],
        if (_scanNote != null) ...[
          const SizedBox(height: 10),
          Text(_scanNote!, style: TextStyle(color: c.muted, fontSize: 12, height: 1.4)),
        ],
        FormErrorLine(_error, gap: 12),
        const SizedBox(height: 18),
        FilledButton(onPressed: _busy ? null : _save, child: Text(initial == null ? tr('ledger_acc_save_card') : tr('ledger_vault_save_changes'))),
        const SizedBox(height: 8),
        Text(tr('ledger_card_local_only'), textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 12)),
      ],
    );
  }
}
