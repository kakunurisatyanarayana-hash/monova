import 'package:material_ui/material_ui.dart';

import '../../core/business/menu.dart';
import '../../core/business/dining.dart';
import '../../core/bill_scan_common.dart';
import '../../core/photo_ocr.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class FoodMenuScreen extends StatefulWidget {
  const FoodMenuScreen({super.key, this.pick = false, this.initialQuery = ''});
  final String initialQuery;
  final bool pick;
  @override
  State<FoodMenuScreen> createState() => _FoodMenuState();
}

class _FoodMenuState extends State<FoodMenuScreen> {
  List<OrderLine> items = [];
  late String query = widget.initialQuery;
  bool busy = true, failed = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final saved = await FoodMenuStore.load();
      if (mounted) {
        setState(() {
          items = saved;
          failed = false;
          busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          failed = true;
          busy = false;
        });
      }
    }
  }

  Future<void> save(List<OrderLine> next) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await FoodMenuStore.save(next);
      if (mounted) {
        setState(() {
          items = next;
          query = '';
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('trade_check'))));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit({bool? camera, OrderLine? existing}) async {
    if (busy) return;
    String raw = existing == null
        ? ''
        : '${existing.name} ${(existing.price / 100).toStringAsFixed(2)}';
    if (camera != null) {
      setState(() => busy = true);
      try {
        raw = (await recognizePhoto(camera: camera)).text;
      } on PhotoSelectionCancelled {
        return;
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(tr('ledger_led_scan_none'))));
        }
        return;
      } finally {
        if (mounted) setState(() => busy = false);
      }
    }
    if (!mounted) return;
    final result = await FormSheet.show<MenuDraft>(
      context,
      title: existing != null
          ? tr('home_edit')
          : camera == null
          ? tr('trade_add')
          : tr('trade_scanMenu'),
      child: MenuReview(raw: raw, existing: items, editing: existing),
    );
    if (result == null || !mounted) return;
    final next = {
      for (final l in items)
        if (l != existing) dishKey(l.name): l,
      ...result.items,
    };
    await save(next.values.toList());
  }

  Future<void> remove(OrderLine l) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(tr('bd_delete')),
        content: Text(l.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('common_cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('bd_delete')),
          ),
        ],
      ),
    );
    if (mounted && yes == true) await save([...items]..remove(l));
  }

  @override
  Widget build(BuildContext context) {
    final visible = items
        .where((l) => dishKey(l.name).contains(dishKey(query)))
        .toList();
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('trade_menu'))),
      body: busy
          ? const LoadingBox()
          : failed
          ? ErrorState(error: tr('trade_load'), onRetry: load)
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: visible.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton.icon(
                        onPressed: () => edit(camera: true),
                        icon: const Icon(Icons.document_scanner_outlined),
                        label: Text(tr('trade_scanMenu')),
                      ),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          TextButton.icon(
                            onPressed: () => edit(camera: false),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: Text(tr('trade_photo')),
                          ),
                          TextButton.icon(
                            onPressed: () => edit(),
                            icon: const Icon(Icons.add),
                            label: Text(tr('trade_add')),
                          ),
                        ],
                      ),
                      if (items.isEmpty)
                        MonovaCard(child: Text(tr('trade_menuHelp')))
                      else ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          initialValue: widget.initialQuery,
                          decoration: InputDecoration(
                            label: MonovaFieldLabel(tr('prop_map_search')),
                            prefixIcon: const Icon(Icons.search),
                          ),
                          onChanged: (s) => setState(() => query = s),
                        ),
                        if (visible.isEmpty) Text(tr('trade_none')),
                      ],
                    ],
                  );
                }
                final l = visible[i - 1];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.name),
                  subtitle: Text(money(l.price / 100)),
                  leading: widget.pick
                      ? const Icon(Icons.add_circle_outline)
                      : null,
                  onTap: () => widget.pick
                      ? Navigator.pop(context, l)
                      : edit(existing: l),
                  trailing: PopupMenuButton<String>(
                    tooltip: tr('fee_actions'),
                    onSelected: (s) =>
                        s == 'edit' ? edit(existing: l) : remove(l),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(tr('home_edit')),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(tr('bd_delete')),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class MenuReview extends StatefulWidget {
  const MenuReview({
    super.key,
    required this.raw,
    required this.existing,
    this.editing,
  });
  final String raw;
  final List<OrderLine> existing;
  final OrderLine? editing;
  @override
  State<MenuReview> createState() => _MenuReviewState();
}

class _MenuReviewState extends State<MenuReview> {
  late MenuDraft draft = MenuDraft(widget.raw);
  @override
  Widget build(BuildContext context) {
    final prices = {
      for (final l in widget.existing)
        if (l != widget.editing) dishKey(l.name): l.price,
    };
    final conflicts = draft.items.keys.where(prices.containsKey).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('trade_menuHelp')),
        const SizedBox(height: 12),
        TextFormField(
          initialValue: widget.raw,
          keyboardType: TextInputType.multiline,
          minLines: 3,
          maxLines: 9,
          onChanged: (s) => setState(() => draft = MenuDraft(s)),
          decoration: const InputDecoration(
            hintText: 'Idli 40\nMasala Dosa 75.50',
          ),
        ),
        const SizedBox(height: 10),
        if (draft.errors.isNotEmpty)
          Text(
            '${tr('trade_menuCheck')}: ${draft.errors.join(', ')}',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (conflicts.isNotEmpty)
          Text(
            widget.editing == null
                ? tr('trade_menuConflict')
                : tr('trade_exists'),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        for (final e in draft.items.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text(
              '${e.value.name} · ${prices.containsKey(e.key) ? "${money(prices[e.key]! / 100)} → " : ""}${money(e.value.price / 100)}',
            ),
          ),
        FilledButton(
          onPressed:
              draft.valid && (widget.editing == null || conflicts.isEmpty)
              ? () => Navigator.pop(context, draft)
              : null,
          child: Text('${tr('bd_save')} (${draft.items.length})'),
        ),
      ],
    );
  }
}
