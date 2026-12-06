// Currency conversion for the currency converter. Pure Dart, plus small stores on this phone.
// Rates are rupees for one unit of each currency. Rupee is 1.
//
// Online: open.er-api.com publishes rates for every currency, with no key, once a day. It gives units of each currency
// per one US dollar, so rupees per unit of X = (rupees per dollar) / (units of X per dollar).
// Typed: any rate the user types is kept and overrides the online one for that currency.

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'local_store.dart';

const _onlineKey = 'monova.currency_online';
const _typedKey = 'monova.currency_typed';
const _onlineDateKey = 'monova.currency_online_date';
const _onlineAtKey = 'monova.currency_online_at';

const fxFeedUrl = 'https://open.er-api.com/v6/latest/USD';

/// Credit the provider on screen, as its free terms ask.
String get fxAttribution => tr('cfin_cur_attribution');

/// Translation keys for common currency codes. Codes without a name here are shown by their code alone.
const currencyNameKeys = <String, String>{
  'INR': 'cfin_cur_inr', 'USD': 'cfin_cur_usd', 'EUR': 'cfin_cur_eur', 'GBP': 'cfin_cur_gbp', 'AED': 'cfin_cur_aed',
  'SAR': 'cfin_cur_sar', 'QAR': 'cfin_cur_qar', 'KWD': 'cfin_cur_kwd', 'OMR': 'cfin_cur_omr', 'BHD': 'cfin_cur_bhd',
  'SGD': 'cfin_cur_sgd', 'MYR': 'cfin_cur_myr', 'THB': 'cfin_cur_thb', 'IDR': 'cfin_cur_idr',
  'PHP': 'cfin_cur_php', 'VND': 'cfin_cur_vnd', 'JPY': 'cfin_cur_jpy', 'CNY': 'cfin_cur_cny',
  'HKD': 'cfin_cur_hkd', 'KRW': 'cfin_cur_krw', 'TWD': 'cfin_cur_twd', 'AUD': 'cfin_cur_aud',
  'NZD': 'cfin_cur_nzd', 'CAD': 'cfin_cur_cad', 'CHF': 'cfin_cur_chf', 'SEK': 'cfin_cur_sek',
  'NOK': 'cfin_cur_nok', 'DKK': 'cfin_cur_dkk', 'PLN': 'cfin_cur_pln', 'CZK': 'cfin_cur_czk',
  'HUF': 'cfin_cur_huf', 'RON': 'cfin_cur_ron', 'TRY': 'cfin_cur_try', 'RUB': 'cfin_cur_rub',
  'UAH': 'cfin_cur_uah', 'ILS': 'cfin_cur_ils', 'JOD': 'cfin_cur_jod', 'EGP': 'cfin_cur_egp',
  'ZAR': 'cfin_cur_zar', 'NGN': 'cfin_cur_ngn', 'KES': 'cfin_cur_kes', 'GHS': 'cfin_cur_ghs',
  'MAD': 'cfin_cur_mad', 'MXN': 'cfin_cur_mxn', 'BRL': 'cfin_cur_brl', 'ARS': 'cfin_cur_ars',
  'CLP': 'cfin_cur_clp', 'COP': 'cfin_cur_cop', 'PEN': 'cfin_cur_pen', 'NPR': 'cfin_cur_npr',
  'LKR': 'cfin_cur_lkr', 'BDT': 'cfin_cur_bdt', 'PKR': 'cfin_cur_pkr', 'AFN': 'cfin_cur_afn',
  'MMK': 'cfin_cur_mmk', 'KHR': 'cfin_cur_khr', 'LAK': 'cfin_cur_lak', 'BND': 'cfin_cur_bnd', 'MVR': 'cfin_cur_mvr',
  'BTN': 'cfin_cur_btn', 'MOP': 'cfin_cur_mop', 'FJD': 'cfin_cur_fjd', 'XAF': 'cfin_cur_xaf',
  'XOF': 'cfin_cur_xof', 'ISK': 'cfin_cur_isk', 'BGN': 'cfin_cur_bgn', 'HRK': 'cfin_cur_hrk',
};

/// The name shown for [code], or the code itself when no name is known.
String currencyName(String code) {
  final key = currencyNameKeys[code];
  return key == null ? code : tr(key);
}

/// Every currency code the converter offers: the named ones, plus any code the online feed has.
List<String> allCurrencyCodes(Iterable<String> online) {
  final codes = {...currencyNameKeys.keys, ...online, 'INR', 'USD'}.toList()..sort();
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
