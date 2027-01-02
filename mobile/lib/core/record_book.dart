import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Never infer ownership from old entries. Original retains its exact storage keys.
enum RecordBook {
  original,
  personal,
  business;

  String key(String raw) => this == original ? raw : 'monova.book.$name.$raw';
  String get customersKey => key('customers');
  static const separate = [personal, business];
  static const preference = 'monova.selectedBook';
  static final selected = ValueNotifier(original);
  static final _zoneKey = Object();
  static RecordBook get current =>
      Zone.current[_zoneKey] as RecordBook? ?? selected.value;
  Future<T> run<T>(Future<T> Function() fn) =>
      runZoned(fn, zoneValues: {_zoneKey: this});

  static Future<void> initialize() async {
    final name = (await SharedPreferences.getInstance()).getString(preference);
    selected.value = values.firstWhere(
      (book) => book.name == name,
      orElse: () => original,
    );
  }

  Future<void> activate() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(preference, name)) throw StateError('book');
    selected.value = this;
  }
}
