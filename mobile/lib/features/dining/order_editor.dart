part of 'dining_screen.dart';

class _OrderEditor extends StatefulWidget {
  const _OrderEditor({
    required this.table,
    required this.partySize,
    required this.shop,
    this.team,
    required this.location,
    required this.refs,
    required this.pickup,
    required this.initial,
    required this.live,
    this.seats,
    required this.menu,
  });
  final String table, location;
  final Map<String, dynamic> shop;
  final Set<String> refs;
  final DocumentReference<Map<String, dynamic>>? team;
  final bool live;
  final int? seats;
  final int pickup, partySize;
  final Ticket? initial;
  final List<OrderLine> menu;
  @override
  State<_OrderEditor> createState() => _OrderEditorState();
}

class _OrderEditorState extends State<_OrderEditor> {
  late final guests = TextEditingController(
    text: (widget.initial?.guests ?? widget.partySize).toString(),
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
  late bool inclusive = widget.initial?.charges.inclusive ?? false;
  late GstSplit split = widget.initial?.charges.split ?? GstSplit.state;
  final tip = TextEditingController();
  int? rate(TextEditingController c) {
    final s = c.text.trim();
    if (s.isEmpty) return 0;
    if (!RegExp(r'^(?:[0-9]+(?:\.[0-9]{0,2})?|\.[0-9]{1,2})$').hasMatch(s)) {
      return null;
    }
    final v = double.tryParse(s);
    return v == null || v > 100 ? null : (v * 100).round();
  }

  BillCharges get charges => BillCharges(
    inclusive: inclusive,
    split: split,
    ac: rate(ac) ?? 0,
    gst: rate(gst) ?? 0,
    tip: rate(tip) ?? 0,
  );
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
            ? inclusive
                  ? null
                  : "${tr('trade_base')} + ${tr('trade_ac')}"
            : tr('trade_base'),
      ),
    ),
  );

  String? error;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    loadMenu();
    if (!widget.live) {
      _load();
    } else {
      loading = false;
    }
  }

  List<OrderLine>? savedMenu;
  String dishQuery = '';
  Future<void> loadMenu() async {
    try {
      final saved = await FoodMenuStore.load();
      if (mounted) setState(() => savedMenu = saved);
    } catch (_) {
      if (mounted) setState(() => error = tr('trade_load'));
    }
  }

  Future<void> _load() async {
    try {
      final list = await CreditLedgerStore.load();
      if (mounted) {
        setState(
          () => customers = list
              .where((a) => !a.iOwe && a.partyType != 'supplier')
              .toList(),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = '${tr('nav_credit_book')} · ${tr('trade_load')}',
        );
      }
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
      lines[i] = OrderLine(
        l.name,
        l.price,
        l.qty + delta,
        code: l.code,
        gst: l.gst,
        discount: l.discount,
      );
    }
  }

  Widget manualEntry() => Column(
    children: [
      TextField(
        controller: name,
        decoration: InputDecoration(label: MonovaFieldLabel(tr('trade_item'))),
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
                label: MonovaFieldLabel(tr('trade_unit')),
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
    ],
  );

  late Map<String, String> buyer = {...?widget.initial?.invoice};
  Future<void> buyerDetails() async {
    final m = await showFeeForm(
      context,
      title: tr('biz_buyer'),
      fields: [
        for (final key in ['buyer', 'addressBuyer', 'buyerGSTIN', 'place'])
          FeeField(
            key,
            switch (key) {
              'buyer' => tr('biz_buyer'),
              'addressBuyer' => tr('biz_address'),
              'place' => tr('biz_place'),
              _ => 'GSTIN',
            },
            optional: true,
            initial: buyer[key] ?? '',
          ),
      ],
    );
    if (!mounted || m == null) {
      return;
    }
    final gst = m['buyerGSTIN']!.toUpperCase();
    if (gst.isNotEmpty &&
        !RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][A-Z0-9]Z[A-Z0-9]$')
            .hasMatch(gst)) {
      setState(() => error = tr('trade_check'));
      return;
    }
    setState(() {
      buyer = {...m, 'buyerGSTIN': gst};
      error = null;
    });
  }

  Future<void> lineSettings(int i) async {
    final l = lines[i];
    final m = await showFeeForm(
      context,
      title: l.name,
      fields: [
        FeeField('code', 'HSN / SAC', optional: true, initial: l.code),
        FeeField(
          'gst',
          'GST %',
          optional: true,
          initial: l.gst == null
              ? ''
              : l.gst == 0
              ? '0'
              : _rate(l.gst!),
        ),
        FeeField(
          'discount',
          "${tr('fee_discount')} ₹ / 1",
          optional: true,
          number: true,
          initial: l.discount == 0 ? '' : (l.discount / 100).toStringAsFixed(2),
        ),
      ],
    );
    if (m == null || !mounted) {
      return;
    }
    final controller = TextEditingController(text: m['gst']);
    final override = m['gst']!.isEmpty ? null : rate(controller) ?? -1;
    controller.dispose();
    final next = OrderLine(
      l.name,
      l.price,
      l.qty,
      code: m['code']!,
      gst: override,
      discount: rupeesToPaise(m['discount']!) ?? 0,
    );
    setState(() {
      error = next.valid ? null : tr('trade_check');
      if (next.valid) {
        lines[i] = next;
      }
    });
  }

  late final saleId =
      widget.initial?.id ?? 'sale-${DateTime.now().microsecondsSinceEpoch}';
  bool checking = false;
  Future<void> finish(bool pay) async {
    if (name.text.trim().isNotEmpty || price.text.trim().isNotEmpty) {
      setState(() => error = tr('trade_add'));
      return;
    }
    final count = int.tryParse(guests.text) ?? 0;
    if (count > (widget.seats ?? 999)) {
      setState(() => error = "${tr('staff_seats')} ${widget.seats ?? 999}");
      return;
    }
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
    if (charges.forItems(lines).received > 9007199254740991) {
      setState(() => error = tr('trade_failed'));
      return;
    }
    final now = DateTime.now();
    final t = Ticket(
      id: saleId,
      table: widget.table,
      invoice: {
        ...buyer,
        'series': widget.shop['series'] ?? 'M',
        'address': widget.shop['address'] ?? '',
      },
      business: widget.shop['name'] ?? '',
      gstin: widget.shop['gstin'] ?? '',
      location: widget.location,
      guests: count,
      pickup: widget.pickup,
      customerId: customerId,
      customer: customer?.name ?? '',
      charges: charges,
      lines: lines,
    );
    if (pay && method == Tender.upi) {
      if (checking) {
        return;
      }
      final org = widget.team;
      if (org != null) {
        setState(() => checking = true);
        try {
          final request = org.collection('qrRequests').doc(t.id);
          const server = GetOptions(source: Source.server);
          final existing = await request.get(server);
          final provider = await org
              .collection('settings')
              .doc('provider')
              .get(server);
          if (!mounted) {
            return;
          }
          if (provider.exists || existing.exists) {
            if (widget.initial == null ||
                widget.initial!.total != t.amounts.received ||
                jsonEncode(widget.initial!.json()['lines']) !=
                    jsonEncode(t.json()['lines'])) {
              setState(() => error = tr('biz_save_first'));
              return;
            }
            if (!existing.exists) {
              await request.set({
                'actor': TeamSession.instance.module!.uid,
                'state': 'new',
                'amount': t.amounts.received,
                'at': FieldValue.serverTimestamp(),
              });
            }
            if (!mounted) {
              return;
            }
            final data = await _providerDialog(context, request, t);
            if (!mounted || data == null) {
              return;
            }
            final paid = t.checkout(
              Tender.upi,
              DateTime.now(),
              reference: data['rrn'],
              account: 'Razorpay',
            );
            Navigator.pop(
              context,
              Ticket.read({...paid.json(), 'providerId': data['payment']}),
            );
            return;
          }
        } catch (_) {
          if (mounted) {
            setState(() => error = tr('bridge_retry'));
          }
          return;
        } finally {
          if (mounted) {
            setState(() => checking = false);
          }
        }
      }
      if (!mounted) {
        return;
      }
      final ref = await _paymentDialog(context, t, widget.shop, widget.refs);
      if (!mounted || ref == null) return;
      Navigator.pop(
        context,
        t.checkout(
          Tender.upi,
          DateTime.now(),
          reference: ref,
          account: widget.shop['upi'] ?? '',
        ),
      );
      return;
    }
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
    if (ok == true && mounted) {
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
  }

  @override
  Widget build(BuildContext context) {
    final quick = savedMenu == null
        ? const <OrderLine>[]
        : savedMenu!.isEmpty
        ? widget.menu
        : savedMenu!
              .where((l) => l.name.toLowerCase().contains(dishQuery))
              .take(8);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.pickup == 0)
          TextField(
            controller: guests,
            keyboardType: TextInputType.number,
            inputFormatters: wholeNumberFormatters,
            decoration: InputDecoration(labelText: tr('trade_guests')),
          ),
        const SizedBox(height: 12),
        if (customers.isNotEmpty || customerId.isNotEmpty)
          CustomerPicker(
            customers: customers,
            selectedId: customerId,
            fallback: widget.initial?.customer,
            onSelected: (id) => setState(() {
              customerId = id;
              if (id.isEmpty && method == Tender.credit) method = Tender.cash;
            }),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            final selected = await Navigator.of(context).push<OrderLine>(
              MaterialPageRoute(
                builder: (_) => const FoodMenuScreen(pick: true),
              ),
            );
            if (!mounted) return;
            if (selected != null) add(selected.name, selected.price);
            await loadMenu();
          },
          icon: const Icon(Icons.restaurant_menu),
          label: Text(tr('trade_menu')),
        ),
        if ((savedMenu?.length ?? 0) > 8) ...[
          const SizedBox(height: 10),
          TextField(
            decoration: InputDecoration(
              labelText: tr('prop_map_search'),
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (value) =>
                setState(() => dishQuery = value.trim().toLowerCase()),
          ),
          if (quick.isEmpty) Text(tr('trade_none')),
        ],
        if (quick.isNotEmpty) ...[
          const SizedBox(height: 12),
          if (savedMenu!.isEmpty) Text(tr('trade_recent')),
          Wrap(
            spacing: 6,
            children: [
              for (final l in quick)
                ActionChip(
                  label: Text('${l.name} · ${_money(l.price)}'),
                  onPressed: () => add(l.name, l.price),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        if (savedMenu?.isNotEmpty == true)
          ExpansionTile(
            key: const ValueKey('manualDish'),
            tilePadding: EdgeInsets.zero,
            maintainState: true,
            initiallyExpanded: name.text.isNotEmpty || price.text.isNotEmpty,
            title: Text(tr('trade_manualDish')),
            children: [manualEntry()],
          )
        else
          manualEntry(),
        for (final (i, l) in lines.indexed) ...[
          const Divider(),
          Text('${l.name} · ${l.qty} × ${_money(l.price)}'),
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
              TextButton(
                onPressed: () => lineSettings(i),
                child: Text(
                  _lineDetails(l).isEmpty
                      ? "GST · ${tr('fee_discount')}"
                      : _lineDetails(l),
                ),
              ),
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
            TextButton.icon(
              onPressed: buyerDetails,
              icon: const Icon(Icons.receipt_long),
              label: Text(
                (buyer['buyer'] ?? '').isEmpty
                    ? tr('biz_buyer')
                    : buyer['buyer']!,
              ),
            ),
            percent(ac, tr('trade_ac')),
            percent(gst, 'GST'),
            if ((rate(gst) ?? 0) > 0 || lines.any((l) => (l.gst ?? 0) > 0)) ...[
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final option in GstSplit.values)
                    ChoiceChip(
                      label: Text(option.label),
                      selected: split == option,
                      onSelected: (_) => setState(() => split = option),
                    ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('fin_gst_price_incl')),
                value: inclusive,
                onChanged: (v) => setState(() => inclusive = v),
              ),
            ],
            if (method != Tender.credit) percent(tip, tr('trade_tip')),
          ],
        ),
        if (invalid)
          Text(
            '0 - 100% · 0.01',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (!invalid)
          for (final row in _breakdown(charges.forItems(lines), preview: true))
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
          onPressed: checking || lines.isEmpty || invalid
              ? null
              : () => finish(true),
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

/// Keep the entire customer identity visible, even with a large system font.
class CustomerPicker extends StatelessWidget {
  const CustomerPicker({
    super.key,
    required this.customers,
    required this.selectedId,
    required this.onSelected,
    this.fallback,
  });
  final List<CreditAccount> customers;
  final String selectedId;
  final String? fallback;
  final ValueChanged<String> onSelected;
  String label(CreditAccount c) =>
      [c.name, if (c.phone.isNotEmpty) c.phone].join(' · ');
  @override
  Widget build(BuildContext context) {
    final selected = customers.where((c) => c.id == selectedId).firstOrNull;
    final title = tr('farm_sec_customer');
    final walk = tr('trade_walk');
    return InkWell(
      onTap: () async {
        var query = '';
        final id = await showDialog<String>(
          context: context,
          builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) {
              final matches = customers
                  .where((c) => label(c).toLowerCase().contains(query))
                  .toList();
              return AlertDialog(
                title: Text(title),
                content: SizedBox(
                  width: 420,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        decoration: InputDecoration(
                          label: MonovaFieldLabel(tr('prop_map_search')),
                          prefixIcon: const Icon(Icons.search),
                        ),
                        onChanged: (v) =>
                            update(() => query = v.trim().toLowerCase()),
                      ),
                      Flexible(
                        child: SizedBox(
                          height: 320,
                          child: ListView.builder(
                            itemCount: matches.length + 1,
                            itemBuilder: (context, index) {
                              if (index == 0 && query.isNotEmpty) {
                                return matches.isEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Text(tr('trade_none')),
                                      )
                                    : const SizedBox.shrink();
                              }
                              final account = index == 0
                                  ? null
                                  : matches[index - 1];
                              final value = account?.id ?? '';
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                selected: value == selectedId,
                                title: Text(
                                  account == null ? walk : label(account),
                                ),
                                onTap: () => Navigator.pop(ctx, value),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(tr('common_cancel')),
                  ),
                ],
              );
            },
          ),
        );
        if (context.mounted && id != null) onSelected(id);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          label: MonovaFieldLabel(title),
          suffixIcon: const Icon(Icons.expand_more),
        ),
        child: Text(
          selectedId.isEmpty
              ? walk
              : selected == null
              ? fallback ?? '…'
              : label(selected),
        ),
      ),
    );
  }
}
