// Currency conversion for the currency converter. Pure Dart, plus small stores on this phone.
// Rates are rupees for one unit of each currency. Rupee is 1.
//
// Online: open.er-api.com publishes rates for every currency, with no key, once a day. It gives units of each currency
// per one US dollar, so rupees per unit of X = (rupees per dollar) / (units of X per dollar).
// Typed: any rate the user types is kept and overrides the online one for that currency.

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'local_store.dart';

const _onlineKey = 'monova.currency_online';
const _typedKey = 'monova.currency_typed';
const _onlineDateKey = 'monova.currency_online_date';
const _onlineAtKey = 'monova.currency_online_at';

const fxFeedUrl = 'https://open.er-api.com/v6/latest/USD';

/// Credit the provider on screen, as its free terms ask.
const fxAttribution = 'Rates by ExchangeRate-API';

/// Names for common currency codes. Codes without a name here are shown by their code alone.
const currencyNames = <String, String>{
  'INR': 'Indian rupee', 'USD': 'US dollar', 'EUR': 'Euro', 'GBP': 'Pound sterling', 'AED': 'UAE dirham',
  'SAR': 'Saudi riyal', 'QAR': 'Qatari riyal', 'KWD': 'Kuwaiti dinar', 'OMR': 'Omani rial', 'BHD': 'Bahraini dinar',
  'SGD': 'Singapore dollar', 'MYR': 'Malaysian ringgit', 'THB': 'Thai baht', 'IDR': 'Indonesian rupiah',
  'PHP': 'Philippine peso', 'VND': 'Vietnamese dong', 'JPY': 'Japanese yen', 'CNY': 'Chinese yuan',
  'HKD': 'Hong Kong dollar', 'KRW': 'South Korean won', 'TWD': 'New Taiwan dollar', 'AUD': 'Australian dollar',
  'NZD': 'New Zealand dollar', 'CAD': 'Canadian dollar', 'CHF': 'Swiss franc', 'SEK': 'Swedish krona',
  'NOK': 'Norwegian krone', 'DKK': 'Danish krone', 'PLN': 'Polish zloty', 'CZK': 'Czech koruna',
  'HUF': 'Hungarian forint', 'RON': 'Romanian leu', 'TRY': 'Turkish lira', 'RUB': 'Russian ruble',
  'UAH': 'Ukrainian hryvnia', 'ILS': 'Israeli new shekel', 'JOD': 'Jordanian dinar', 'EGP': 'Egyptian pound',
  'ZAR': 'South African rand', 'NGN': 'Nigerian naira', 'KES': 'Kenyan shilling', 'GHS': 'Ghanaian cedi',
  'MAD': 'Moroccan dirham', 'MXN': 'Mexican peso', 'BRL': 'Brazilian real', 'ARS': 'Argentine peso',
  'CLP': 'Chilean peso', 'COP': 'Colombian peso', 'PEN': 'Peruvian sol', 'NPR': 'Nepalese rupee',
  'LKR': 'Sri Lankan rupee', 'BDT': 'Bangladeshi taka', 'PKR': 'Pakistani rupee', 'AFN': 'Afghan afghani',
  'MMK': 'Myanmar kyat', 'KHR': 'Cambodian riel', 'LAK': 'Lao kip', 'BND': 'Brunei dollar', 'MVR': 'Maldivian rufiyaa',
  'BTN': 'Bhutanese ngultrum', 'MOP': 'Macanese pataca', 'FJD': 'Fijian dollar', 'XAF': 'Central African CFA franc',
  'XOF': 'West African CFA franc', 'ISK': 'Icelandic krona', 'BGN': 'Bulgarian lev', 'HRK': 'Croatian kuna',
};

/// The name shown for [code], or the code itself when no name is known.
String currencyName(String code) => currencyNames[code] ?? code;

/// Every currency code the converter offers: the named ones, plus any code the online feed has.
List<String> allCurrencyCodes(Iterable<String> online) {
  final codes = {...currencyNames.keys, ...online, 'INR', 'USD'}.toList()..sort();
  return codes;
}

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

/// Rupee rates from the provider's table, which is in units of each currency per one US dollar. Also gives the date of
/// the rates (yyyy-MM-dd, UTC). Entries that are missing or not positive are left out. Pure, so it is tested with a
/// captured response.
({Map<String, double> rupees, String? date}) rupeesFromRateTable(Map<String, dynamic> json) {
  final table = json['rates'];
  if (table is! Map) return (rupees: <String, double>{}, date: null);
  final inrPerUsd = table['INR'];
  if (inrPerUsd is! num || inrPerUsd <= 0) return (rupees: <String, double>{}, date: null);
  final rupees = <String, double>{'USD': inrPerUsd.toDouble()};
  for (final e in table.entries) {
    final code = e.key;
    final perUsd = e.value;
    if (code is! String || perUsd is! num || perUsd <= 0) continue;
    rupees[code] = inrPerUsd / perUsd;
  }
  String? date;
  final unix = json['time_last_update_unix'];
  if (unix is num && unix > 0) {
    final d = DateTime.fromMillisecondsSinceEpoch(unix.toInt() * 1000, isUtc: true);
    date = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
  return (rupees: rupees, date: date);
}

/// Fetches the online rates. Null when the phone is offline or the provider does not answer, so the saved rates stay.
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
    if (data == null || data['result'] != 'success') return null;
    final result = rupeesFromRateTable(data);
    return result.rupees.isEmpty ? null : result;
  } catch (_) {
    return null;
  }
}

/// Merges online and typed rates: a typed rate wins over the online one for the same currency.
Map<String, double> effectiveRupees(Map<String, double> online, Map<String, double> typed) => {...online, ...typed};

/// Rates kept on this phone: the last online rates with their date, and the rates the user typed.
class CurrencyRateStore {
  CurrencyRateStore._();

  static Future<Map<String, double>> _readRates(String key) async {
    final store = await LocalStore.open();
    final out = <String, double>{};
    for (final row in store.readList(key)) {
      final code = row['code'];
      final rate = row['rupees'];
      if (code is String && rate is num && rate > 0) out[code] = rate.toDouble();
    }
    return out;
  }

  static Future<void> _writeRates(String key, Map<String, double> rates) async {
    final store = await LocalStore.open();
    await store.writeList(key, [
      for (final e in rates.entries)
        if (e.value > 0) {'code': e.key, 'rupees': e.value},
    ]);
  }

  static Future<Map<String, double>> loadOnline() => _readRates(_onlineKey);

  static Future<void> saveOnline(Map<String, double> rates) => _writeRates(_onlineKey, rates);

  static Future<Map<String, double>> loadTyped() => _readRates(_typedKey);

  static Future<void> saveTyped(Map<String, double> rates) => _writeRates(_typedKey, rates);

  /// The date of the last online rates ("2026-12-04") and when they were fetched on this phone.
  static Future<({String? date, DateTime? fetchedAt})> lastOnline() async {
    final prefs = await SharedPreferences.getInstance();
    final at = prefs.getString(_onlineAtKey);
    return (date: prefs.getString(_onlineDateKey), fetchedAt: at == null ? null : DateTime.tryParse(at));
  }

  static Future<void> markOnline({required String? date, required DateTime fetchedAt}) async {
    final prefs = await SharedPreferences.getInstance();
    if (date != null) await prefs.setString(_onlineDateKey, date);
    await prefs.setString(_onlineAtKey, fetchedAt.toIso8601String());
  }
}
