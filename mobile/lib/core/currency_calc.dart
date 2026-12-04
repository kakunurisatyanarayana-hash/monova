// Currency conversion for the currency converter. Pure Dart, plus a small store and an online feed on this phone.
// Rates are rupees for one unit of each currency. Rupee is 1.
// Online: snapdata.dev publishes ECB reference rates for six currencies with no key, as units of the second currency
// per one unit of the first (for example USD.AED.RATE = AED per USD). Other currencies are typed by the user.

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'local_store.dart';

const _ratesKey = 'monova.currency_rates';
const _onlineDateKey = 'monova.currency_online_date';
const _onlineAtKey = 'monova.currency_online_at';

const fxFeedUrl = 'https://snapdata.dev/api/v1/fx/world/latest.json';

/// The currencies the converter knows: code and name.
const currencies = [
  ('INR', 'Indian rupee'),
  ('USD', 'US dollar'),
  ('EUR', 'Euro'),
  ('GBP', 'Pound sterling'),
  ('AED', 'UAE dirham'),
  ('SAR', 'Saudi riyal'),
  ('QAR', 'Qatari riyal'),
  ('KWD', 'Kuwaiti dinar'),
  ('OMR', 'Omani rial'),
  ('SGD', 'Singapore dollar'),
  ('MYR', 'Malaysian ringgit'),
  ('THB', 'Thai baht'),
  ('JPY', 'Japanese yen'),
  ('CNY', 'Chinese yuan'),
  ('AUD', 'Australian dollar'),
  ('CAD', 'Canadian dollar'),
  ('CHF', 'Swiss franc'),
  ('HKD', 'Hong Kong dollar'),
  ('NZD', 'New Zealand dollar'),
  ('NPR', 'Nepalese rupee'),
  ('LKR', 'Sri Lankan rupee'),
  ('BDT', 'Bangladeshi taka'),
  ('PKR', 'Pakistani rupee'),
  ('IDR', 'Indonesian rupiah'),
];

/// Converts [amount] of [from] into [to]. [rupeesPerUnit] holds the rate of each currency in rupees (rupee itself is 1).
/// Null when either rate is missing or not above zero, so the screen can ask for it.
double? convertAmount(double amount, String from, String to, Map<String, double> rupeesPerUnit) {
  if (from == to) return amount;
  final a = from == 'INR' ? 1.0 : rupeesPerUnit[from];
  final b = to == 'INR' ? 1.0 : rupeesPerUnit[to];
  if (a == null || b == null || a <= 0 || b <= 0) return null;
  return amount * a / b;
}

/// The rupee value of one unit of [code], or null when no rate is known yet.
double? rupeesFor(String code, Map<String, double> rupeesPerUnit) => code == 'INR' ? 1.0 : rupeesPerUnit[code];

/// The rupee rates in a snapdata FX feed, and the date of the observations. Each rate is worked out through the US dollar:
/// USD.INR gives rupees per dollar, and the other pairs give units of a currency per dollar. Pairs that are missing or
/// not positive are left out. Pure, so it is tested with a captured response.
({Map<String, double> rupees, String? date}) rupeesFromFxFeed(Map<String, dynamic> json) {
  final byId = <String, ({double value, String date})>{};
  for (final o in (json['observations'] as List<dynamic>? ?? const [])) {
    if (o is! Map) continue;
    final id = o['instrument_id'];
    final value = o['value'];
    if (id is! String || value is! num || value <= 0) continue;
    byId[id] = (value: value.toDouble(), date: '${o['date'] ?? ''}');
  }
  final inrPerUsd = byId['USD.INR.RATE']?.value;
  final rupees = <String, double>{};
  if (inrPerUsd != null && inrPerUsd > 0) {
    rupees['USD'] = inrPerUsd;
    // "Units of the second currency per dollar": rupees for one unit of X is inrPerUsd / (X per dollar).
    for (final code in const ['AED', 'SGD', 'JPY']) {
      final perUsd = byId['USD.$code.RATE']?.value;
      if (perUsd != null) rupees[code] = inrPerUsd / perUsd;
    }
    // "Dollars per unit of the first currency": rupees for one unit of X is dollars-per-X times inrPerUsd.
    for (final code in const ['EUR', 'GBP']) {
      final usdPerUnit = byId['$code.USD.RATE']?.value;
      if (usdPerUnit != null) rupees[code] = usdPerUnit * inrPerUsd;
    }
  }
  String? date;
  for (final e in byId.values) {
    if (e.date.isNotEmpty) {
      date = e.date;
      break;
    }
  }
  return (rupees: rupees, date: date);
}

/// Fetches the FX feed. Null when the phone is offline or the feed does not answer, so the screen keeps the saved rates.
Future<({Map<String, double> rupees, String? date})?> fetchOnlineRupees({Dio? dio}) async {
  final client = dio ??
      Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        headers: {'Accept': 'application/json', 'User-Agent': 'MONOVA-app/1.0'},
      ));
  try {
    final res = await client.get<Map<String, dynamic>>(fxFeedUrl);
    final data = res.data;
    if (data == null) return null;
    final result = rupeesFromFxFeed(data);
    return result.rupees.isEmpty ? null : result;
  } catch (_) {
    return null;
  }
}

/// The rates kept on this phone: typed by the user and the online ones, plus when the online rates were fetched.
class CurrencyRateStore {
  CurrencyRateStore._();

  static Future<Map<String, double>> load() async {
    final store = await LocalStore.open();
    final out = <String, double>{};
    for (final row in store.readList(_ratesKey)) {
      final code = row['code'];
      final rate = row['rupees'];
      if (code is String && rate is num && rate > 0) out[code] = rate.toDouble();
    }
    return out;
  }

  static Future<void> save(Map<String, double> rates) async {
    final store = await LocalStore.open();
    await store.writeList(_ratesKey, [
      for (final e in rates.entries)
        if (e.value > 0) {'code': e.key, 'rupees': e.value},
    ]);
  }

  /// The date of the last online rates ("2026-12-02") and when they were fetched on this phone. Null before any fetch.
  static Future<({String? date, DateTime? fetchedAt})> lastOnline() async {
    final prefs = await SharedPreferences.getInstance();
    final at = prefs.getString(_onlineAtKey);
    return (date: prefs.getString(_onlineDateKey), fetchedAt: at == null ? null : DateTime.tryParse(at));
  }

  static Future<void> saveOnline({required String? date, required DateTime fetchedAt}) async {
    final prefs = await SharedPreferences.getInstance();
    if (date != null) await prefs.setString(_onlineDateKey, date);
    await prefs.setString(_onlineAtKey, fetchedAt.toIso8601String());
  }
}
