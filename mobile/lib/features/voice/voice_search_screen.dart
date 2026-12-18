import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/credit_ledger.dart';
import '../../core/theme.dart';
import '../../core/entry_store.dart';
import '../../core/vault_store.dart';
import '../../core/voice/app_screens.dart';

typedef VoiceSearchResult = ({String title, String section, String route});

/// Searches on-device titles only. Stored records and passwords never go to Gemini.
class VoiceSearchScreen extends StatefulWidget {
  const VoiceSearchScreen({
    super.key,
    required this.query,
    this.scope = 'all',
    this.filter,
  });
  final String query, scope;
  final String? filter;
  @override
  State<VoiceSearchScreen> createState() => _VoiceSearchScreenState();
}

class _VoiceSearchScreenState extends State<VoiceSearchScreen> {
  late final _text = TextEditingController(text: widget.query);
  late Future<List<VoiceSearchResult>> _results = _load();

  Future<List<VoiceSearchResult>> _load() async {
    final q = _text.text.trim().toLowerCase();
    final result = <VoiceSearchResult>[];
    final scope = widget.scope;
    if (scope == 'all' || scope == 'ledger') {
      for (final person in await CreditLedgerStore.load()) {
        if (person.name.toLowerCase().contains(q))
          result.add((
            title: person.name,
            section: 'Customers and suppliers',
            route: '/ledger/${Uri.encodeComponent(person.id)}',
          ));
      }
    }
    if (scope == 'all' || scope == 'entries') {
      for (final entry in await EntryStore.loadEntries()) {
        if ('${entry.title} ${entry.category}'.toLowerCase().contains(q))
          result.add((
            title: entry.title,
            section: entry.income ? 'Income' : 'Spending',
            route: '/entries',
          ));
      }
    }
    if (scope == 'all' || scope == 'vault') {
      for (final entry in await VaultStore.load()) {
        if ((widget.filter == null || entry.kind.name == widget.filter) &&
            entry.title.toLowerCase().contains(q)) {
          result.add((
            title: entry.title,
            section: 'Passwords and notes',
            route: '/vault',
          ));
        }
      }
    }
    if (scope == 'all' || scope == 'tools') {
      for (final screen in appScreens) {
        if ('${screen.$1} ${screen.$3.join(' ')}'.toLowerCase().contains(q)) {
          result.add((title: screen.$1, section: 'Services', route: screen.$2));
        }
      }
    }
    return result;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const MonovaPageTitle('Search on this device')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _text,
            decoration: InputDecoration(
              labelText: 'Search',
              suffixIcon: IconButton(
                icon: const Icon(Icons.search),
                onPressed: () => setState(() => _results = _load()),
              ),
            ),
            onSubmitted: (_) => setState(() => _results = _load()),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<VoiceSearchResult>>(
            future: _results,
            builder: (context, snapshot) {
              if (snapshot.hasError)
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Unable to read saved records. Please try again.',
                      ),
                      TextButton(
                        onPressed: () => setState(() => _results = _load()),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                );
              if (!snapshot.hasData)
                return const Center(child: CircularProgressIndicator());
              final results = snapshot.data!;
              if (results.isEmpty)
                return const Center(
                  child: Text('No matching records or services.'),
                );
              return ListView.builder(
                itemCount: results.length,
                itemBuilder: (context, index) {
                  final item = results[index];
                  return ListTile(
                    title: Text(item.title),
                    subtitle: Text(item.section),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(item.route),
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
