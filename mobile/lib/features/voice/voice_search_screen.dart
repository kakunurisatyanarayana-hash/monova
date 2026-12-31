import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/credit_ledger.dart';
import '../../core/fees/fee_store.dart';
import '../../core/property_store.dart';
import '../../core/reminders.dart';
import '../../core/loans.dart';
import '../../core/business/menu.dart';
import '../../core/format.dart';
import '../entries/entries_screens.dart';
import '../../core/theme.dart';
import '../../core/i18n.dart';
import '../services/services_screen.dart' show allServiceSections;
import '../../core/entry_store.dart';
import '../../core/vault_store.dart';
import '../../core/voice/app_screens.dart';

typedef VoiceSearchResult = ({String title, String section, String route});

/// Extra words in spoken requests are allowed, but only a record's own
/// distinctive words can identify it. Results require an explicit choice.
bool matchesLocalRecord(String query, String value) {
  final q = query.toLowerCase().trim();
  final v = value.toLowerCase().trim();
  if (q.isEmpty || v.isEmpty) return false;
  if (q == v) return true;
  if (int.tryParse(q) != null) return false;
  if (v.contains(q)) return true;
  final words = RegExp(r'[\p{L}\p{M}\p{N}]+', unicode: true);
  final tokens = words.allMatches(q).map((m) => m[0]!).toSet();
  return words.allMatches(v).any((m) {
    final token = m[0]!;
    return (token.length >= 3 || int.tryParse(token) != null) &&
        tokens.contains(token);
  });
}

/// Searches on-device titles only. Stored records and passwords never go to Gemini.
class VoiceSearchScreen extends StatefulWidget {
  const VoiceSearchScreen({
    super.key,
    required this.query,
    this.scope = 'all',
    this.filter,
    this.loadAccounts = CreditLedgerStore.load,
  });
  final String query, scope;
  final String? filter;
  final Future<List<CreditAccount>> Function() loadAccounts;
  @override
  State<VoiceSearchScreen> createState() => _VoiceSearchScreenState();
}

class _VoiceSearchScreenState extends State<VoiceSearchScreen> {
  late final _text = TextEditingController(text: widget.query);
  late Future<List<VoiceSearchResult>> _results = _load();

  Timer? _timer;

  void _refresh() {
    _timer?.cancel();
    final fresh = _load();
    setState(() {
      _results = fresh;
    });
  }

  void _changed(String value) {
    _timer?.cancel();
    setState(() {
      _results = Future.value([]);
    });
    _timer = Timer(const Duration(milliseconds: 300), _refresh);
  }

  final _templates = <VoiceSearchResult, MoneyEntry>{};

  Future<List<VoiceSearchResult>> _load() async {
    final q = _text.text.trim().toLowerCase();
    if (q.isEmpty && widget.scope == 'all') return [];
    final result = <VoiceSearchResult>{};
    final scope = widget.scope;
    final templates = <VoiceSearchResult, MoneyEntry>{};
    if (scope == 'all' && q.isNotEmpty) {
      for (final plan in await FeeStore.loadPlans()) {
        for (final student in plan.students) {
          if (matchesLocalRecord(q, student.name) ||
              (student.roll.isNotEmpty &&
                  matchesLocalRecord(q, student.roll)) ||
              (int.tryParse(q) == null &&
                  student.displayName.toLowerCase().contains(q))) {
            result.add((
              title: student.displayName,
              section: '${tr('fee_title_plans')} · ${plan.name}',
              route:
                  '/fees/${Uri.encodeComponent(plan.id)}/student/${Uri.encodeComponent(student.id)}',
            ));
          }
        }
      }
      final book = await PropertyStore.load();
      for (final property in book.properties) {
        final path = '/property/${Uri.encodeComponent(property.id)}';
        if (matchesLocalRecord(q, property.name)) {
          result.add((
            title: property.name,
            section: tr('prop_title_rooms'),
            route: path,
          ));
        }
        for (final room in book.roomsOf(property.id)) {
          if (matchesLocalRecord(q, room.number)) {
            result.add((
              title: trf('prop_room_n', {'n': room.number}),
              section: property.name,
              route: '$path?room=${Uri.encodeQueryComponent(room.id)}',
            ));
          }
        }
      }
      for (final person in book.persons) {
        if (!person.isOwner && matchesLocalRecord(q, person.name)) {
          result.add((
            title: person.name,
            section:
                book.propertyById(person.propertyId)?.name ??
                tr('prop_tab_people'),
            route: '/person/${Uri.encodeComponent(person.id)}',
          ));
        }
      }
      for (final loan in await LoanStore.load()) {
        if (matchesLocalRecord(q, loan.name)) {
          result.add((
            title: loan.name,
            section: tr('money_loans'),
            route: '/loans/${Uri.encodeComponent(loan.id)}',
          ));
        }
      }
      for (final reminder in await ReminderStore.load()) {
        if (!reminder.done && matchesLocalRecord(q, reminder.title)) {
          result.add((
            title: reminder.title,
            section:
                '${tr('ledger_svc_reminders')} · ${dayLabel(reminder.dueAt)}',
            route: '/reminders',
          ));
        }
      }
      for (final item in await FoodMenuStore.load()) {
        if (matchesLocalRecord(q, item.name)) {
          result.add((
            title: item.name,
            section: '${tr('trade_menu')} · ${money(item.price / 100)}',
            route: '/menu',
          ));
        }
      }
    }
    if (scope == 'all' || scope == 'ledger') {
      for (final person in await widget.loadAccounts()) {
        if (matchesLocalRecord(q, person.name)) {
          result.add((
            title: person.name,
            section: tr('ux_people'),
            route: '/ledger/${Uri.encodeComponent(person.id)}',
          ));
        }
      }
    }
    if (scope == 'all' || scope == 'entries') {
      for (final entry in await EntryStore.loadEntries()) {
        final category = entryCategoryLabel(entry.category);
        final title = entry.title == entry.category ? category : entry.title;
        if (!matchesLocalRecord(q, '$title $category ${entry.category}')) {
          continue;
        }
        final item = (
          title: title,
          section:
              "${entry.income ? tr('money_in') : tr('money_out')} · ${money(entry.cents / 100)} · $category · ${dayLabel(entry.date)}",
          route: '/entries',
        );
        result.add(item);
        if (!entry.id.startsWith('prop-') &&
            !entry.isLoanReceipt &&
            (entry.income ? incomeCategories : spendingCategories).contains(
              entry.category,
            )) {
          templates[item] = entry;
        }
      }
    }
    // A general search should not unlock secure storage or expose vault titles.
    if (scope == 'vault') {
      for (final entry in await VaultStore.load()) {
        if ((widget.filter == null || entry.kind.name == widget.filter) &&
            entry.title.toLowerCase().contains(q)) {
          result.add((
            title: entry.title,
            section: tr('nav_vault'),
            route: '/vault',
          ));
        }
      }
    }
    if (scope == 'all' || scope == 'tools') {
      final labels = {
        for (final section in allServiceSections)
          for (final item in section.items)
            if (item.route != null) item.route!: item.title,
      };
      for (final screen in appScreens) {
        final label = labels[screen.$2] ?? screen.$1;
        if ('$label ${screen.$1} ${screen.$3.join(' ')}'.toLowerCase().contains(
          q,
        )) {
          result.add((
            title: label,
            section: tr('nav_all_services'),
            route: screen.$2,
          ));
        }
      }
    }
    if (mounted && q == _text.text.trim().toLowerCase()) {
      _templates
        ..clear()
        ..addAll(templates);
    }
    return result.toList();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: MonovaPageTitle(tr('prop_map_search'))),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _text,
            decoration: InputDecoration(
              labelText: tr('prop_map_search'),
              suffixIcon: IconButton(
                icon: const Icon(Icons.search),
                onPressed: _refresh,
              ),
            ),
            onChanged: _changed,
            onSubmitted: (_) => _refresh(),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<VoiceSearchResult>>(
            future: _results,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(tr('trade_load')),
                      TextButton(
                        onPressed: _refresh,
                        child: Text(tr('trade_retry')),
                      ),
                    ],
                  ),
                );
              }
              if (snapshot.connectionState != ConnectionState.done ||
                  !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final results = snapshot.data!;
              if (results.isEmpty) return Center(child: Text(tr('trade_none')));
              return ListView.builder(
                itemCount: results.length,
                itemBuilder: (context, index) {
                  final item = results[index];
                  final template = _templates[item];
                  return ListTile(
                    title: Text(item.title),
                    subtitle: Text(item.section),
                    trailing: template == null
                        ? const Icon(Icons.chevron_right)
                        : IconButton(
                            icon: const Icon(Icons.copy_rounded),
                            tooltip: tr('trade_reuse'),
                            onPressed: () async {
                              await showLocalMoneyEntry(
                                context,
                                income: template.income,
                                template: template,
                              );
                              if (mounted) _refresh();
                            },
                          ),
                    onTap: () async {
                      await context.push(
                        item.route,
                        extra: item.route == '/menu' ? item.title : null,
                      );
                      if (mounted) _refresh();
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    ),
  );
}
