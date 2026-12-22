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
          () => error = 'Customer book unavailable. You can still take a counter payment.',
        );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    price.dispose();
    guests.dispose();
    super.dispose();
  }

  void add(String label, int? paise) {
    label = label.trim();
    if (label.isEmpty || paise == null || paise <= 0) {
      setState(() => error = 'Enter an item and a price greater than zero.');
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
      setState(() => error = 'Add the typed item or clear both fields first.');
      return;
    }
    final count = int.tryParse(guests.text) ?? 0;
    if (count < 1 || count > 999) {
      setState(() => error = 'Enter 1 to 999 guests.');
      return;
    }
    final customer = customers.where((c) => c.id == customerId).firstOrNull;
    if ((customerId.isNotEmpty || pay && method == Tender.credit) &&
        customer == null) {
      setState(() => error = 'Choose a customer from the customer book.');
      return;
    }
    final now = DateTime.now();
    final t = Ticket(
      id: widget.initial?.id ?? 'sale-${now.microsecondsSinceEpoch}',
      table: widget.table,
      guests: count,
      customerId: customerId,
      customer: customer?.name ?? '',
      lines: lines,
    );
    Navigator.pop(context, pay ? t.checkout(method, now) : t);
  }

  Future<void> cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this open order?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep order'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel order'),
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
          decoration: const InputDecoration(labelText: 'Guests'),
        ),
        const SizedBox(height: 12),
        if (customers.isNotEmpty || customerId.isNotEmpty)
          DropdownButtonFormField<String>(
            isExpanded: true,
            itemHeight: null,
            initialValue: customerId,
            decoration: const InputDecoration(labelText: 'Customer'),
            items: [
              const DropdownMenuItem(value: '', child: Text('Walk-in')),
              if (customerId.isNotEmpty &&
                  !customers.any((c) => c.id == customerId))
                DropdownMenuItem(
                  value: customerId,
                  child: Text(widget.initial?.customer ?? 'Loading…'),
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
          const Text('Recent items'),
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
          decoration: const InputDecoration(labelText: 'Item name'),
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
                decoration: const InputDecoration(
                  labelText: 'Unit price',
                  prefixText: '₹ ',
                ),
              ),
            ),
            IconButton.filled(
              tooltip: 'Add item',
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
          Text('${l.name} · ${_money(l.price)} each'),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                tooltip: 'Reduce quantity',
                onPressed: () => setState(() => change(i, -1)),
                icon: Icon(l.qty == 1 ? Icons.delete_outline : Icons.remove),
              ),
              Text('${l.qty}'),
              IconButton(
                tooltip: 'Increase quantity',
                onPressed: () => setState(() => change(i, 1)),
                icon: const Icon(Icons.add),
              ),
              Text(_money(l.amount)),
            ],
          ),
        ],
        const Divider(),
        Text(
          'Total  ${_money(lines.fold<int>(0, (n, l) => n + l.amount))}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: lines.isEmpty ? null : () => finish(false),
          child: const Text('Save open order'),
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
                  onSelected: (_) => setState(() => method = m),
                ),
          ],
        ),
        if (customerId.isEmpty && !loading)
          const Text('Choose an existing customer to offer credit.'),
        if (method == Tender.credit)
          const Text(
            'This adds a bill to the customer book. Their existing interest settings apply.',
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: lines.isEmpty ? null : () => finish(true),
          child: Text(
            method == Tender.credit
                ? 'Issue credit bill'
                : 'Confirm ${_method(method)} payment',
          ),
        ),
        if (widget.initial != null)
          TextButton(onPressed: cancel, child: const Text('Cancel order')),
      ],
    );
  }
}
