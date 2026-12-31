/// Preserve manual edits, including those made while recognition was running.
class ScanSuggestion<T> {
  T? _last;
  T apply({
    required T current,
    required T before,
    required T? suggested,
    required bool empty,
  }) {
    if (suggested == null || current != before || (!empty && current != _last)) {
      return current;
    }
    _last = suggested;
    return suggested;
  }
}
