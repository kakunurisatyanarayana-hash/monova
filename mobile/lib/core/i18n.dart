import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'i18n_indic.dart';
import 'i18n_usability.dart';
import 'i18n_auth.dart';
import 'i18n_business.dart';
import 'i18n_calendar.dart';
import 'i18n_festival_notes.dart';
import 'i18n_festivals.dart';
import 'i18n_panchang_a.dart';
import 'i18n_panchang_b.dart';
import 'i18n_panchang_help.dart';
import 'i18n_panchang_screen.dart';
import 'i18n_qr_shell.dart';
import 'i18n_home_misc.dart';
import 'i18n_voice.dart';
import 'i18n_property_ui.dart';
import 'i18n_ledger_extra.dart';
import 'i18n_biometric.dart';
import 'i18n_calendar_digits.dart';
import 'i18n_workspace.dart';
import 'i18n_digest.dart';
import 'i18n_entry_backup.dart';
import 'i18n_auto_backup.dart';
import 'i18n_simple_flows.dart';
import 'i18n_core_home.dart';
import 'i18n_misc.dart';
import 'i18n_farm.dart';
import 'i18n_finance.dart';
import 'i18n_groups.dart';
import 'i18n_health.dart';
import 'i18n_ledger.dart';
import 'i18n_property.dart';
import 'i18n_screens.dart';
import 'local_store.dart';
import 'i18n_fees.dart';
import 'i18n_trade.dart';

const langKey = 'monova.lang';

/// Languages the app can be shown in. Names are written in each language so people can find their own.
enum AppLang {
  en('English', 'en'),
  hi('हिन्दी', 'hi'),
  te('తెలుగు', 'te'),
  bn('বাংলা', 'bn'),
  mr('मराठी', 'mr'),
  ta('தமிழ்', 'ta'),
  kn('ಕನ್ನಡ', 'kn'),
  ml('മലയാളം', 'ml'),
  gu('ગુજરાતી', 'gu'),
  pa('ਪੰਜਾਬੀ', 'pa'),
  or('ଓଡ଼ିଆ', 'or'),
  ur('اردو', 'ur'),
  as('অসমীয়া', 'as');

  const AppLang(this.label, this.code);

  final String label;
  final String code;

  static AppLang fromCode(String? code) => AppLang.values.firstWhere((l) => l.code == code, orElse: () => AppLang.en);
}

/// The language in use. Set by [LanguageController]; read by [tr].
AppLang currentLang = AppLang.en;

const _strings = <String, Map<AppLang, String>>{
  'nav_home': {AppLang.en: 'Home', AppLang.hi: 'होम', AppLang.te: 'హోమ్'},
  'nav_activity': {AppLang.en: 'Activity', AppLang.hi: 'गतिविधि', AppLang.te: 'కార్యకలాపం'},
  'nav_insights': {AppLang.en: 'Insights', AppLang.hi: 'इनसाइट्स', AppLang.te: 'ఇన్‌సైట్స్'},
  'nav_groups': {AppLang.en: 'Groups', AppLang.hi: 'समूह', AppLang.te: 'గ్రూపులు'},
  'nav_add': {AppLang.en: 'Add', AppLang.hi: 'जोड़ें', AppLang.te: 'జోడించు'},
  'nav_accounts': {AppLang.en: 'Accounts', AppLang.hi: 'खाते', AppLang.te: 'ఖాతాలు'},
  'nav_credit_cards': {AppLang.en: 'Credit cards', AppLang.hi: 'क्रेडिट कार्ड', AppLang.te: 'క్రెడిట్ కార్డులు'},
  'nav_lending': {AppLang.en: 'Lending', AppLang.hi: 'उधार देना', AppLang.te: 'అప్పు ఇవ్వడం'},
  'nav_loans': {AppLang.en: 'Loans and EMI', AppLang.hi: 'लोन और ईएमआई', AppLang.te: 'లోన్లు మరియు EMI'},
  'nav_budgets': {AppLang.en: 'Budgets and savings', AppLang.hi: 'बजट और बचत', AppLang.te: 'బడ్జెట్ మరియు పొదుపు'},
  'nav_recurring': {AppLang.en: 'Recurring', AppLang.hi: 'आवर्ती', AppLang.te: 'పునరావృత'},
  'nav_all_services': {AppLang.en: 'All services', AppLang.hi: 'सभी सेवाएँ', AppLang.te: 'అన్ని సేవలు'},
  'nav_calculators': {AppLang.en: 'Calculators', AppLang.hi: 'कैलकुलेटर', AppLang.te: 'కాలిక్యులేటర్లు'},
  'nav_vault': {AppLang.en: 'Passwords and notes', AppLang.hi: 'पासवर्ड और नोट्स', AppLang.te: 'పాస్‌వర్డ్‌లు మరియు నోట్స్'},
  'nav_credit_book': {AppLang.en: 'Customers', AppLang.hi: 'उधार खाता', AppLang.te: 'క్రెడిట్ బుక్'},
  'nav_saved_cards': {AppLang.en: 'Saved cards', AppLang.hi: 'सेव्ड कार्ड', AppLang.te: 'సేవ్ చేసిన కార్డులు'},
  'nav_backup': {AppLang.en: 'Backup and restore', AppLang.hi: 'बैकअप और रिस्टोर', AppLang.te: 'బ్యాకప్ మరియు రీస్టోర్'},
  'nav_settings': {AppLang.en: 'Settings', AppLang.hi: 'सेटिंग्स', AppLang.te: 'సెట్టింగ్‌లు'},
  'section_overview': {AppLang.en: 'Overview', AppLang.hi: 'सारांश', AppLang.te: 'అవలోకనం'},
  'section_money': {AppLang.en: 'Money', AppLang.hi: 'पैसा', AppLang.te: 'డబ్బు'},
  'section_tools': {AppLang.en: 'Tools', AppLang.hi: 'उपकरण', AppLang.te: 'సాధనాలు'},
  'add_entry': {AppLang.en: 'Add entry', AppLang.hi: 'एंट्री जोड़ें', AppLang.te: 'ఎంట్రీ జోడించు'},
  'sign_in': {AppLang.en: 'Sign in', AppLang.hi: 'साइन इन', AppLang.te: 'సైన్ ఇన్'},
  'settings_language': {AppLang.en: 'Language', AppLang.hi: 'भाषा', AppLang.te: 'భాష'},
  'settings_language_note': {
    AppLang.en: 'The whole app changes to this language at once.',
    AppLang.hi: 'पूरा ऐप एक साथ इसी भाषा में बदल जाता है।',
    AppLang.te: 'మొత్తం యాప్ ఒకేసారి ఈ భాషలోకి మారుతుంది.',
  },
  'nav_money': {AppLang.en: 'Money', AppLang.hi: 'पैसा', AppLang.te: 'డబ్బు'},
  'nav_explore': {AppLang.en: 'Explore', AppLang.hi: 'खोजें', AppLang.te: 'అన్వేషించు'},
  'nav_profile': {AppLang.en: 'Profile', AppLang.hi: 'प्रोफ़ाइल', AppLang.te: 'ప్రొఫైల్'},
  'money_this_month': {AppLang.en: 'This month', AppLang.hi: 'इस महीने', AppLang.te: 'ఈ నెల'},
  'money_in': {AppLang.en: 'Money in', AppLang.hi: 'आया हुआ पैसा', AppLang.te: 'వచ్చిన డబ్బు'},
  'money_out': {AppLang.en: 'Money out', AppLang.hi: 'खर्च हुआ पैसा', AppLang.te: 'ఖర్చైన డబ్బు'},
  'money_left': {AppLang.en: 'Left over', AppLang.hi: 'बचा हुआ', AppLang.te: 'మిగిలింది'},
  'money_record_check': {AppLang.en: 'Record and check', AppLang.hi: 'दर्ज करें और जाँचें', AppLang.te: 'నమోదు చేసి చూడండి'},
  'money_income_spending': {AppLang.en: 'Income and spending', AppLang.hi: 'आय और खर्च', AppLang.te: 'ఆదాయం, ఖర్చు'},
  'money_purchases': {AppLang.en: 'Purchases and warranties', AppLang.hi: 'खरीदारी और वारंटी', AppLang.te: 'కొనుగోళ్లు, వారంటీలు'},
  'money_credit_book': {AppLang.en: 'Customers', AppLang.hi: 'ग्राहक', AppLang.te: 'క్రెడిట్ పుస్తకం'},
  'money_split': {AppLang.en: 'Split bills and groups', AppLang.hi: 'बिल और समूह बाँटें', AppLang.te: 'బిల్లులు, గ్రూపులు పంచుకోండి'},
  'money_property': {AppLang.en: 'Property rent and expenses', AppLang.hi: 'संपत्ति का किराया और खर्च', AppLang.te: 'అద్దె, ఆస్తి ఖర్చులు'},
  'money_cards': {AppLang.en: 'Saved cards', AppLang.hi: 'सेव किए गए कार्ड', AppLang.te: 'సేవ్ చేసిన కార్డులు'},
  'money_calculators': {AppLang.en: 'Calculators', AppLang.hi: 'कैलकुलेटर', AppLang.te: 'కాలిక్యులేటర్లు'},
  'money_loans': {AppLang.en: 'Loans and borrowing', AppLang.hi: 'उधार और कर्ज़', AppLang.te: 'అప్పులు, తీసుకున్న డబ్బు'},
  'money_plans': {AppLang.en: 'Budgets, goals and recurring', AppLang.hi: 'बजट, लक्ष्य और आवर्ती', AppLang.te: 'బడ్జెట్, లక్ష్యాలు, నెలవారీ ఖర్చులు'},
  'money_documents': {AppLang.en: 'Documents and receipts', AppLang.hi: 'दस्तावेज़ और रसीदें', AppLang.te: 'పత్రాలు, రసీదులు'},
  'money_report': {AppLang.en: 'Monthly report', AppLang.hi: 'मासिक रिपोर्ट', AppLang.te: 'నెలవారీ నివేదిక'},
  'add_options_title': {AppLang.en: 'What would you like to save?', AppLang.hi: 'आप क्या सेव करना चाहेंगे?', AppLang.te: 'మీరు ఏమి సేవ్ చేయాలనుకుంటున్నారు?'},
  'attention_title': {AppLang.en: 'Needs attention', AppLang.hi: 'ध्यान देने योग्य', AppLang.te: 'శ్రద్ధ అవసరం'},
  'attention_none': {AppLang.en: 'Nothing needs your attention today.', AppLang.hi: 'आज आपका ध्यान देने वाली कोई बात नहीं है।', AppLang.te: 'ఈ రోజు శ్రద్ధ అవసరమైనది ఏదీ లేదు.'},
  'reminders_title': {AppLang.en: 'Reminders', AppLang.hi: 'रिमाइंडर', AppLang.te: 'రిమైండర్లు'},
  'add_reminder': {AppLang.en: 'Add reminder', AppLang.hi: 'रिमाइंडर जोड़ें', AppLang.te: 'రిమైండర్ జోడించు'},
};

/// Looks up a label in the current language: main strings, then the extra Indian languages,
/// then English, then the key itself.
String tr(String key) => translatedLabel(key, currentLang);

String translatedLabel(String key, AppLang language) {
  final row = _strings[key];
  final inRow = row?[language];
  if (inRow != null) return inRow;
  final extra = indicStrings[key]?[language];
  if (extra != null) return extra;
  for (final table in screenTables) {
    final inTable = table[key]?[language];
    if (inTable != null) return inTable;
  }
  for (final table in screenTables) {
    final english = table[key]?[AppLang.en];
    if (english != null) return english;
  }
  return row?[AppLang.en] ?? key;
}

/// Every screen table. Each group of screens has its own file, so groups can be translated in parallel.
/// The main table, exposed so the completeness test can check it.
const mainStrings = _strings;

const screenTables = <Map<String, Map<AppLang, String>>>[
  businessStrings,
  feesStrings,
  tradeStrings,
  usabilityStrings,
  biometricStrings,
  calendarDigitsStrings,
  screenStrings,
  coreHomeStrings,
  ledgerStrings,
  financeStrings,
  propertyStrings,
  farmStrings,
  groupsStrings,
  healthStrings,
  authStrings,
  miscStrings,
  calendarStrings,
  festivalNameStrings,
  festivalNoteStrings,
  panchangTermsAStrings,
  panchangTermsBStrings,
  panchangHelpStrings,
  panchangScreenStrings,
  qrShellStrings,
  homeMiscStrings,
  voiceStrings,
  propertyUiStrings,
  ledgerExtraStrings,
  workspaceStrings,
  digestStrings,
  entryBackupStrings,
  autoBackupStrings,
  simpleFlowStrings,
];

/// Digits in each language's own script. Tamil and English keep the usual 0–9.
const _nativeDigits = <AppLang, String>{
  AppLang.hi: '०१२३४५६७८९',
  AppLang.mr: '०१२३४५६७८९',
  AppLang.te: '౦౧౨౩౪౫౬౭౮౯',
  AppLang.bn: '০১২৩৪৫৬৭৮৯',
  AppLang.as: '০১২৩৪৫৬৭৮৯',
  AppLang.kn: '೦೧೨೩೪೫೬೭೮೯',
  AppLang.ml: '൦൧൨൩൪൫൬൭൮൯',
  AppLang.gu: '૦૧૨૩૪૫૬૭૮૯',
  AppLang.pa: '੦੧੨੩੪੫੬੭੮੯',
  AppLang.or: '୦୧୨୩୪୫୬୭୮୯',
  AppLang.ur: '۰۱۲۳۴۵۶۷۸۹',
};

/// Shows the ASCII digits in [text] in the current language's digits (for example 2083 in Hindi is २०८३).
/// Only digits change; letters, punctuation and separators stay as they are.
String localDigits(String text) {
  final digits = _nativeDigits[currentLang];
  if (digits == null) return text;
  final out = StringBuffer();
  for (final ch in text.runes) {
    if (ch >= 0x30 && ch <= 0x39) {
      out.write(digits[ch - 0x30]);
    } else {
      out.writeCharCode(ch);
    }
  }
  return out.toString();
}

/// Like [tr], then fills in `{name}` placeholders from [args], for sentences that carry a value.
String trf(String key, Map<String, Object?> args) {
  var text = tr(key);
  args.forEach((name, value) => text = text.replaceAll('{$name}', '$value'));
  return text;
}

class LanguageController extends Notifier<AppLang> {
  @override
  AppLang build() {
    _load();
    return AppLang.en;
  }

  Future<void> _load() async {
    final store = await LocalStore.open();
    final raw = store.readList(langKey);
    final code = raw.isEmpty ? null : '${raw.first['code']}';
    _apply(AppLang.fromCode(code));
  }

  Future<void> set(AppLang lang) async {
    _apply(lang);
    final store = await LocalStore.open();
    await store.writeList(langKey, [
      {'code': lang.code},
    ]);
  }

  void _apply(AppLang lang) {
    currentLang = lang;
    state = lang;
  }
}

final languageProvider = NotifierProvider<LanguageController, AppLang>(LanguageController.new);

/// Locale for Material widgets (dates, dialogs), so built-in text follows the language too.
Locale localeFor(AppLang lang) => Locale(lang.code);
