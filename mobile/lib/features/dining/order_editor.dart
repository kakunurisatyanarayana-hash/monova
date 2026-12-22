part of 'dining_screen.dart';

class _OrderEditor extends StatefulWidget {
  const _OrderEditor({
    required this.table,
    required this.initial,
    required this.menu,
  });
  final String table;
  final Ticket? initial;
  final List<OrderLine> menu;
  @override
  State<_OrderEditor> createState() => _OrderEditorState();
}

class _OrderEditorState extends State<_OrderEditor> {
  late final guests = TextEditingController(
    text: (widget.initial?.guests ?? 1).toString(),
  );
  final name = TextEditingController(), price = TextEditingController();
  late final lines = [...?widget.initial?.lines];
  late String customerId = widget.initial?.customerId ?? '';
  List<CreditAccount> customers = [];
  Tender method = Tender.cash;
  late final ac = TextEditingController(
    text: _rate(widget.initial?.charges.ac ?? 0),
  );
  late final gst = TextEditingController(
    text: _rate(widget.initial?.charges.gst ?? 0),
  );
  final tip = TextEditingController();
  int? rate(TextEditingController c) {
    final s = c.text.trim();
    if (s.isEmpty) return 0;
    if (!RegExp(r'^(?:[0-9]+(?:\.[0-9]{0,2})?|\.[0-9]{1,2})$').hasMatch(s))
      return null;
    final v = double.tryParse(s);
    return v == null || v > 100 ? null : (v * 100).round();
  }

  BillCharges get charges =>
      BillCharges(ac: rate(ac) ?? 0, gst: rate(gst) ?? 0, tip: rate(tip) ?? 0);
  bool get invalid => [ac, gst, tip].any((c) => rate(c) == null);
  Widget percent(TextEditingController controller, String label) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        label: MonovaFieldLabel(label),
        suffixText: '%',
        hintText: '0',
        errorText: rate(controller) == null ? '0 - 100% · 0.01' : null,
        helperMaxLines: 3,
        helperText: controller == gst
            ? 'CGST + SGST · ${tr('trade_base')} + ${tr('trade_ac')}'
            : tr('trade_base'),
      ),
    ),
  );

  String? error;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await CreditLedgerStore.load();
      if (mounted)
        setState(
          () => customers = list
              .where((a) => !a.iOwe && a.partyType != 'supplier')
              .toList(),
        );
    } catch (_) {
      if (mounted)
        setState(
          () => error = '${tr('nav_credit_book')} · ${tr('trade_load')}',
        );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    ac.dispose();
    gst.dispose();
    tip.dispose();
    name.dispose();
    price.dispose();
    guests.dispose();
    super.dispose();
  }

  void add(String label, int? paise) {
    label = label.trim();
    if (label.isEmpty || paise == null || paise <= 0) {
      setState(() => error = '${tr('trade_item')} · ${tr('trade_unit')} > 0');
      return;
    }
    final i = lines.indexWhere(
      (l) => l.name.toLowerCase() == label.toLowerCase() && l.price == paise,
    );
    setState(() {
      error = null;
      if (i < 0) {
        lines.add(OrderLine(label, paise, 1));
      } else {
        change(i, 1);
      }
    });
  }

  void change(int i, int delta) {
    final l = lines[i];
    if (l.qty + delta < 1) {
      lines.removeAt(i);
    } else {
      lines[i] = OrderLine(l.name, l.price, l.qty + delta);
    }
  }

  void finish(bool pay) {
    if (name.text.isNotEmpty || price.text.isNotEmpty) {
      setState(() => error = tr('trade_add'));
      return;
    }
    final count = int.tryParse(guests.text) ?? 0;
    if (count < 1 || count > 999) {
      setState(() => error = '${tr('trade_guests')} · 1–999');
      return;
    }
    final customer = customers.where((c) => c.id == customerId).firstOrNull;
    if ((customerId.isNotEmpty || pay && method == Tender.credit) &&
        customer == null) {
      setState(() => error = tr('trade_pick'));
      return;
    }
    if (invalid || (!pay && charges.tip > 0)) return;
    if (charges.on(lines.fold<int>(0, (v, l) => v + l.amount)).received >
        9007199254740991) {
      setState(() => error = tr('trade_failed'));
      return;
    }
    final now = DateTime.now();
    final t = Ticket(
      id: widget.initial?.id ?? 'sale-${now.microsecondsSinceEpoch}',
      table: widget.table,
      guests: count,
      customerId: customerId,
      customer: customer?.name ?? '',
      charges: charges,
      lines: lines,
    );
    Navigator.pop(context, pay ? t.checkout(method, now) : t);
  }

  Future<void> cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${tr('trade_cancel')}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('trade_keep')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('trade_cancel')),
          ),
        ],
      ),
    );
    if (ok == true && mounted)
      Navigator.pop(
        context,
        Ticket(
          id: widget.initial!.id,
          table: widget.table,
          guests: 1,
          lines: const [],
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: guests,
          keyboardType: TextInputType.number,
          inputFormatters: wholeNumberFormatters,
          decoration: InputDecoration(labelText: tr('trade_guests')),
        ),
        const SizedBox(height: 12),
        if (customers.isNotEmpty || customerId.isNotEmpty)
          DropdownButtonFormField<String>(
            isExpanded: true,
            itemHeight: null,
            initialValue: customerId,
            decoration: InputDecoration(labelText: tr('farm_sec_customer')),
            items: [
              DropdownMenuItem(value: '', child: Text(tr('trade_walk'))),
              if (customerId.isNotEmpty &&
                  !customers.any((c) => c.id == customerId))
                DropdownMenuItem(
                  value: customerId,
                  child: Text(widget.initial?.customer ?? '…'),
                ),
              for (final c in customers)
                DropdownMenuItem(
                  value: c.id,
                  child: Text(
                    [c.name, if (c.phone.isNotEmpty) c.phone].join(' · '),
                  ),
                ),
            ],
            onChanged: (v) => setState(() {
              customerId = v ?? '';
              if (customerId.isEmpty && method == Tender.credit)
                method = Tender.cash;
            }),
          ),
        if (widget.menu.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(tr('trade_recent')),
          Wrap(
            spacing: 6,
            children: [
              for (final l in widget.menu)
                ActionChip(
                  label: Text('${l.name} · ${_money(l.price)}'),
                  onPressed: () => add(l.name, l.price),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: name,
          decoration: InputDecoration(labelText: tr('trade_item')),
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: amountFormatters,
                decoration: InputDecoration(
                  labelText: tr('trade_unit'),
                  prefixText: '₹ ',
                ),
              ),
            ),
            IconButton.filled(
              tooltip: tr('trade_add'),
              onPressed: () {
                add(name.text, rupeesToPaise(price.text));
                if (error == null) {
                  name.clear();
                  price.clear();
                }
              },
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        for (final (i, l) in lines.indexed) ...[
          const Divider(),
          Text(
            '${l.name} · ${trf('fin_tools_each', {'amount': _money(l.price)})}',
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                tooltip: '− ${tr('trade_qty')}',
                onPressed: () => setState(() => change(i, -1)),
                icon: Icon(l.qty == 1 ? Icons.delete_outline : Icons.remove),
              ),
              Text('${l.qty}'),
              IconButton(
                tooltip: '+ ${tr('trade_qty')}',
                onPressed: () => setState(() => change(i, 1)),
                icon: const Icon(Icons.add),
              ),
              Text(_money(l.amount)),
            ],
          ),
        ],
        const Divider(),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          maintainState: true,
          initiallyExpanded: charges.enabled,
          title: Text(tr('trade_extras')),
          children: [
            percent(ac, tr('trade_ac')),
            percent(gst, 'GST (CGST + SGST)'),
            if (method != Tender.credit) percent(tip, tr('trade_tip')),
          ],
        ),
        if (invalid)
          Text(
            '0 - 100% · 0.01',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (!invalid)
          for (final row in _breakdown(
            charges.on(lines.fold<int>(0, (n, l) => n + l.amount)),
          ))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                row,
                style: row.startsWith(tr('fin_lc_total'))
                    ? Theme.of(context).textTheme.titleLarge
                    : null,
              ),
            ),

        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: lines.isEmpty || invalid || charges.tip > 0
              ? null
              : () => finish(false),
          child: Text(tr('trade_save')),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          children: [
            for (final m in Tender.values)
              if (m != Tender.credit || customerId.isNotEmpty)
                ChoiceChip(
                  label: Text(_method(m)),
                  selected: method == m,
                  onSelected: (_) => setState(() {
                    method = m;
                    if (m == Tender.credit) tip.clear();
                  }),
                ),
          ],
        ),
        if (customerId.isEmpty && !loading && customers.isNotEmpty)
          Text(tr('trade_pick')),
        if (method == Tender.credit &&
            customers.any((c) => c.id == customerId && c.annualRatePercent > 0))
          Text(tr('trade_terms')),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: lines.isEmpty || invalid ? null : () => finish(true),
          child: Text(
            method == Tender.credit
                ? tr('trade_issue')
                : trf('trade_confirm', {'method': _method(method)}),
          ),
        ),
        if (widget.initial != null)
          TextButton(onPressed: cancel, child: Text(tr('trade_cancel'))),
      ],
    );
  }
}
