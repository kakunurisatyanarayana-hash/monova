import '../i18n.dart';

final _searchVerbs =
    <String>{
        'search for',
        'find',
        'look up',
        'వెతుకు',
        'खोजो',
        'ढूंढो',
        'தேடு',
        for (final lang in AppLang.values)
          translatedLabel('prop_map_search', lang).trim().toLowerCase(),
      }.where((s) => s.isNotEmpty).toList()
      ..sort((a, b) => b.length.compareTo(a.length));

/// Explicit searches stay on this device, even if the query contains an amount.
String? localSearchQuery(String input) {
  final raw = input
      .trim()
      .replaceAll(RegExp(r'[?!।.]+$'), '')
      .replaceAll(RegExp(r'\s+'), ' ');
  final lower = raw.toLowerCase();
  for (final verb in _searchVerbs) {
    if (lower.startsWith('$verb ')) return raw.substring(verb.length + 1);
    if (lower.endsWith(' $verb')) {
      return raw.substring(0, raw.length - verb.length - 1);
    }
  }
  return null;
}
