import 'package:monova_app/core/input_rules.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/calendar_nav.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/providers.dart';

Future<void> showQuickAdd(BuildContext context) => FormSheet.show<void>(
      context,
      title: tr('nav_add'),
      child: const QuickAddForm(),
    );

enum _Kind { expense, income, transfer, lend, borrow }

/// One-screen quick entry. Defaults to today and the last-used-style first account, so a typical expense is amount + category + Save.
class QuickAddForm extends ConsumerStatefulWidget {
  const QuickAddForm({super.key});

  @override
  ConsumerState<QuickAddForm> createState() => _QuickAddFormState();
}

class _QuickAddFormState extends ConsumerState<QuickAddForm> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _note = TextEditingController();
  final _counterparty = TextEditingController();
  final _rate = TextEditingController(text: '0');

  _Kind _kind = _Kind.expense;
  DateTime _on = DateTime.now();
  bool _onCard = false;
  String? _categoryId;
  String? _accountId;
  String? _cardId;
  String? _toAccountId;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_amount, _title, _note, _counterparty, _rate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(
      context: context,
      initialDate: _on,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _on = picked);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amount = parseAmount(_amount.text)!;
    final repo = ref.read(repositoryProvider);
    setState(() => _saving = true);

    final ok = await runAction(context, () async {
      switch (_kind) {
        case _Kind.expense:
        case _Kind.income:
          await repo.addTransaction(
            type: _kind == _Kind.expense ? 'Expense' : 'Income',
            amount: amount,
            on: _on,
            title: _title.text.trim().isEmpty ? (_kind == _Kind.expense ? 'Expense' : 'Income') : _title.text.trim(),
            note: _note.text.trim().isEmpty ? null : _note.text.trim(),
            categoryId: _categoryId,
            accountId: _kind == _Kind.income || !_onCard ? _accountId : null,
            cardId: _kind == _Kind.expense && _onCard ? _cardId : null,
          );
          ref.invalidate(dashboardProvider);
          ref.invalidate(accountsProvider);
          ref.invalidate(cardsProvider);
          break;
        case _Kind.transfer:
          await repo.transfer(from: _accountId!, to: _toAccountId!, amount: amount, on: _on, note: _note.text.trim());
          ref.invalidate(dashboardProvider);
          ref.invalidate(accountsProvider);
          break;
        case _Kind.lend:
          await repo.addReceivable(counterparty: _counterparty.text.trim(), principal: amount, lentOn: _on, accountId: _accountId!, note: _note.text.trim());
          ref.invalidate(receivablesProvider);
          ref.invalidate(dashboardProvider);
          ref.invalidate(accountsProvider);
          break;
        case _Kind.borrow:
          await repo.addDebt(
            counterparty: _counterparty.text.trim(),
            principal: amount,
            annualRate: double.tryParse(_rate.text) ?? 0,
            borrowedOn: _on,
            accountId: _accountId!,
            note: _note.text.trim(),
          );
          ref.invalidate(debtsProvider);
          ref.invalidate(dashboardProvider);
          ref.invalidate(accountsProvider);
          break;
      }
    }, success: tr('home_saved'));

    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    final cards = ref.watch(cardsProvider);
    final categories = ref.watch(_kind == _Kind.income ? incomeCategoriesProvider : expenseCategoriesProvider);
    final isMoneyIn = _kind == _Kind.income;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<_Kind>(
            segments: [
              ButtonSegment(value: _Kind.expense, label: Text(tr('add_expense'))),
              ButtonSegment(value: _Kind.income, label: Text(tr('add_income'))),
              ButtonSegment(value: _Kind.transfer, label: Text(tr('add_transfer'))),
              ButtonSegment(value: _Kind.lend, label: Text(tr('add_lend'))),
              ButtonSegment(value: _Kind.borrow, label: Text(tr('add_borrow'))),
            ],
            selected: {_kind},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() {
              _kind = s.first;
              _categoryId = null;
            }),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters,
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
            decoration: InputDecoration(prefixText: '₹ ', labelText: tr('home_amount')),
            validator: validateAmount,
          ),
          const SizedBox(height: 12),
          if (_kind == _Kind.expense || _kind == _Kind.income)
            TextFormField(
              controller: _title,
              decoration: InputDecoration(labelText: tr('home_what_for')),
            ),
          if (_kind == _Kind.lend || _kind == _Kind.borrow)
            TextFormField(
              controller: _counterparty,
              decoration: InputDecoration(labelText: _kind == _Kind.lend ? tr('home_lent_to') : tr('home_borrowed_from')),
              validator: (v) => (v == null || v.trim().isEmpty) ? tr('home_enter_name') : null,
            ),
          if ((_kind == _Kind.expense || _kind == _Kind.income)) ...[
            const SizedBox(height: 12),
            categories.when(
              data: (list) => DropdownButtonFormField<String>(
                isExpanded: true,
                isDense: false,
                itemHeight: null,
                initialValue: _categoryId,
                decoration: InputDecoration(labelText: tr('home_category')),
                menuMaxHeight: 260,
                items: [for (final CategoryItem c in list) DropdownMenuItem(value: c.id, child: Text(c.name))],
                onChanged: (v) => setState(() => _categoryId = v),
              ),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(tr('add_err_categories')),
            ),
          ],
          const SizedBox(height: 12),
          if (_kind == _Kind.expense) ...[
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(tr('add_bank_cash'))),
                ButtonSegment(value: true, label: Text(tr('add_credit_card'))),
              ],
              selected: {_onCard},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _onCard = s.first),
            ),
            const SizedBox(height: 12),
          ],
          if (_kind == _Kind.expense && _onCard)
            cards.when(
              data: (list) => DropdownButtonFormField<String>(
                isExpanded: true,
                isDense: false,
                itemHeight: null,
                initialValue: _cardId,
                decoration: InputDecoration(labelText: tr('add_credit_card')),
                menuMaxHeight: 260,
                items: [for (final CardItem card in list) DropdownMenuItem(value: card.id, child: Text('${card.name} ••${card.last4}'))],
                onChanged: (v) => setState(() => _cardId = v),
                validator: (v) => v == null ? tr('home_choose_card') : null,
              ),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(tr('add_err_cards')),
            )
          else
            accounts.when(
              data: (list) => DropdownButtonFormField<String>(
                isExpanded: true,
                isDense: false,
                itemHeight: null,
                initialValue: _accountId,
                decoration: InputDecoration(labelText: _kind == _Kind.transfer ? tr('home_from_account') : (isMoneyIn ? tr('home_receive_into') : tr('home_account'))),
                menuMaxHeight: 260,
                items: [for (final AccountItem a in list.where((a) => a.isActive)) DropdownMenuItem(value: a.id, child: Text(a.name))],
                onChanged: (v) => setState(() => _accountId = v),
                validator: (v) => v == null ? tr('home_choose_account') : null,
              ),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(tr('add_err_accounts')),
            ),
          if (_kind == _Kind.transfer) ...[
            const SizedBox(height: 12),
            accounts.maybeWhen(
              data: (list) => DropdownButtonFormField<String>(
                isExpanded: true,
                isDense: false,
                itemHeight: null,
                initialValue: _toAccountId,
                decoration: InputDecoration(labelText: tr('home_to_account')),
                menuMaxHeight: 260,
                items: [for (final AccountItem a in list.where((a) => a.isActive && a.id != _accountId)) DropdownMenuItem(value: a.id, child: Text(a.name))],
                onChanged: (v) => setState(() => _toAccountId = v),
                validator: (v) => v == null ? tr('home_choose_dest') : null,
              ),
              orElse: () => const SizedBox.shrink(),
            ),
          ],
          if (_kind == _Kind.borrow) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _rate,
              keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters,
              decoration: InputDecoration(labelText: tr('home_annual_interest')),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: Text(relativeDay(_on)),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _note,
            decoration: InputDecoration(labelText: tr('home_note_optional')),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(tr('common_save')),
          ),
          if (_kind == _Kind.expense) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).maybePop();
                GoRouter.of(context).go('/groups');
              },
              icon: const Icon(Icons.call_split_rounded),
              label: Text(tr('add_split_group')),
            ),
          ],
        ],
      ),
    );
  }
}
