import '../i18n.dart';
import 'app_screens.dart';

/// Only open the existing editable form. Never create an account on recognition.
typedef PartyDraft = ({String name, bool supplier});

const _add = {
  'add',
  'create',
  'new',
  'जोड़ो',
  'जोड़ें',
  'जोडा',
  'జోడించు',
  'చేర్చు',
  'சேர்',
  'ಸೇರಿಸಿ',
  'ചേർക്കുക',
  'যোগ করুন',
  'ઉમેરો',
  'ਜੋੜੋ',
  'ଯୋଡନ୍ତୁ',
  'شامل کریں',
  'যোগ কৰক',
  'karo',
  'jodo',
  'cheyyi',
};
const _customer = {
  'customer',
  'client',
  'ग्राहक',
  'కస్టమర్',
  'వినియోగదారు',
  'வாடிக்கையாளர்',
  'ಗ್ರಾಹಕ',
  'ഉപഭോക്താവ്',
  'গ্রাহক',
  'গ্ৰাহক',
  'ગ્રાહક',
  'ਗਾਹਕ',
  'ଗ୍ରାହକ',
  'گاہک',
};
const _supplier = {
  'vendor',
  'supplier',
  'विक्रेता',
  'आपूर्तिकर्ता',
  'సరఫరాదారు',
  'వెండర్',
  'விற்பனையாளர்',
  'ಮಾರಾಟಗಾರ',
  'വിതരണക്കാരൻ',
  'বিক্রেতা',
  'વિક્રેતા',
  'ਵਿਕਰੇਤਾ',
  'ବିକ୍ରେତା',
  'فروشندہ',
  'বিক্ৰেতা',
};
const _open = {
  'open',
  'show',
  'go to',
  'खोलो',
  'खोलें',
  'उघडा',
  'తెరువు',
  'చూపించు',
  'திற',
  'ತೆರೆಯಿರಿ',
  'തുറക്കുക',
  'খুলুন',
  'ખોલો',
  'ਖੋਲ੍ਹੋ',
  'ଖୋଲନ୍ତୁ',
  'کھولیں',
  'খোলক',
  'kholo',
  'teruvu',
};
String _clean(String text) => text
    .trim()
    .replaceAll(RegExp(r'[.!?।]+$'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String? _strip(String text, Set<String> verbs) {
  final lower = text.toLowerCase();
  for (final verb in verbs) {
    if (lower.startsWith('$verb ')) return text.substring(verb.length + 1);
    if (lower.endsWith(' $verb'))
      return text.substring(0, text.length - verb.length - 1);
  }
  return null;
}

PartyDraft? partyDraft(String text) {
  if (text.length > 150) return null;
  final body = _strip(_clean(text), _add);
  if (body == null) return null;
  final rest = body.replaceFirst(
    RegExp(r'^(?:a |an |new )', caseSensitive: false),
    '',
  );
  for (final supplier in [false, true]) {
    final roles = supplier ? _supplier : _customer;
    if (roles.contains(rest.toLowerCase()))
      return (name: '', supplier: supplier);
    final name = _strip(
      rest,
      roles,
    )?.replaceFirst(RegExp(r'^(?:named |called )', caseSensitive: false), '');
    if (name == null ||
        name.length > 80 ||
        !RegExp(r"^\p{L}[\p{L}\p{M} .’'\-]*$", unicode: true).hasMatch(name))
      continue;
    if (name
        .toLowerCase()
        .split(' ')
        .any(
          {
            'bill',
            'payment',
            'balance',
            'paid',
            'spent',
            'credit',
            'interest',
            'amount',
            'delete',
            'add',
            'customer',
            'vendor',
            'supplier',
            'बिल',
            'బిల్లు',
          }.contains,
        ))
      return null;
    return (name: name, supplier: supplier);
  }
  return null;
}

/// The form asks the user for the date and time before saving.
({String route, String value})? personalDraft(String text) {
  if (text.length > 140) return null;
  final body = _strip(_clean(text), _add);
  if (body == null) return null;
  for (final (route, roles) in [
    (
      '/reminders',
      {
        'reminder',
        'रिमाइंडर',
        'రిమైండర్',
        'நினைவூட்டல்',
        'ജ്ഞാപകം',
        'ಜ್ಞಾಪನೆ',
        'রিমাইন্ডার',
        'સ્મરણપત્ર',
        'ਸਮਾਂ-ਸੂਚਕ',
        'ସ୍ମାରକ',
        'یاد دہانی',
        'সোঁৱৰাই দিয়া',
      },
    ),
    (
      '/birthdays',
      {
        'birthday',
        'जन्मदिन',
        'वाढदिवस',
        'పుట్టినరోజు',
        'பிறந்தநாள்',
        'ಹುಟ್ಟುಹಬ್ಬ',
        'ജന്മദിനം',
        'জন্মদিন',
        'જન્મદિવસ',
        'ਜਨਮਦਿਨ',
        'ଜନ୍ମଦିନ',
        'سالگرہ',
      },
    ),
  ]) {
    if (roles.contains(body.toLowerCase())) return (route: route, value: '');
    final value = _strip(body, roles);
    if (value != null) return (route: route, value: value);
  }
  return null;
}

const _titles = {
  'ledger_act_title': '/ledger-activity',
  'bd_title': '/birthdays',
  'doc_title': '/documents',
  'grp_qr_wedding_title': '/qr/invites',
  'farm_tab_labour': '/farm/labour',
  'ledger_svc_search': '/voice-search',
  'ledger_svc_sec_property': '/property',
  'ledger_svc_sec_qr': '/qr',
  'ledger_svc_calc_emi': '/tools/emi',
  'ledger_svc_calc_interest': '/tools/interest',
  'ledger_svc_calc_gst': '/tools/gst',
  'ledger_svc_calc_tax': '/tools/tax',
  'ledger_svc_calc_sci': '/tools/calculator',
  'ledger_svc_calc_age': '/tools/age',
  'ledger_svc_calc_time': '/tools/time',
  'ledger_svc_calc_currency': '/tools/currency',
  'ledger_svc_calc_units': '/tools/units',
  'shell_hindu_calendar': '/tools/calendar',
  'shell_world_clocks': '/tools/clocks',
  'ledger_svc_calc_rent': '/tools/rent',
  'ledger_svc_gold': '/market',
  'ledger_svc_split_bill': '/tools/split',
  'ledger_svc_groups': '/groups',
  'ledger_svc_reminders': '/reminders',
  'ledger_svc_notifs': '/notifications',
  'ledger_svc_plans': '/plans',
  'ledger_svc_sip': '/sip',
  'ux_people': '/ledger',
  'ledger_svc_income_spend': '/entries',
  'ledger_svc_lending': '/lending',
  'ledger_svc_loans': '/loans',
  'nav_credit_cards': '/cards',
  'nav_saved_cards': '/saved-cards',
  'nav_vault': '/vault',
  'nav_accounts': '/accounts',
  'nav_insights': '/insights',
  'nav_backup': '/backup',
  'ledger_svc_owner': '/owner-account',
  'ledger_svc_pin': '/settings',
  'ledger_purchases_title': '/purchases',
  'farm_title': '/farm',
  'health_title': '/tools/health',
  'shell_dashboard': '/home',
  'money_income_spending': '/entries',
  'shell_history': '/monthly-review',
  'shell_reports': '/report',
  'shell_accounts_balances': '/accounts',
  'shell_credit_manager': '/credit-manager',
  'shell_split': '/tools/split',
  'reminders_title': '/reminders',
  'nav_all_services': '/services',
  'shell_vault': '/vault-hub',
  'nav_settings': '/settings',
  'nav_money': '/money',
  'nav_profile': '/profile',
  'nav_activity': '/activity',
  'nav_budgets': '/planning',
  'nav_calculators': '/tools',
  'nav_recurring': '/recurring',
  'grp_qr_make_title': '/qr/make',
  'grp_qr_scan_title': '/qr/scan',
  'grp_qr_location_title': '/qr/location',
  'farm_manage_title': '/farm/manage',
  'prop_rent_title': '/rent-due',
};

String _key(String title) => title
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), ' ')
    .trim();

final _labels = _buildLabels();
Map<String, String> _buildLabels() {
  final result = <String, String>{};
  final routes = {for (final screen in appScreens) screen.$2};
  for (final item in _titles.entries) {
    if (!routes.contains(item.value)) continue;
    for (final lang in AppLang.values) {
      final label = translatedLabel(item.key, lang);
      if (label == item.key) continue;
      final key = _key(label);
      result.update(
        key,
        (old) => old == item.value ? old : '',
        ifAbsent: () => item.value,
      );
    }
  }
  for (final (label, route, _) in appScreens) {
    result[_key(label)] = route;
  }
  return result;
}

/// Exact matching keeps numbers, names and unsupported actions out of navigation.
String? spokenScreen(String text) {
  if (text.length > 150) return null;
  final title = _strip(_clean(text), _open);
  if (title == null) return null;
  final route = _labels[_key(title)];
  return route == '' ? null : route;
}

/// Only public menu vocabulary and generic math questions may leave the device.
/// Unknown words (including names) fail closed. Never send a saved record.
final _publicWords = {
  for (final label in _labels.keys) ...label.split(' '),
  for (final entry in appScreens) ...entry.$3,
  for (final verb in _open) ...verb.split(' '),
  ...'please take me to the show where can i find how much is what would be on of for my at to a an calculate compute percent percentage tax with without plus minus from per annual annually monthly year years month months simple compound principal rate term duration exclusive inclusive amount rupees lakh lakhs crore thousand by among people into equally total add remove divide convert जीएसटी गणना प्रतिशत पर जोड़ो ब्याज निकालो साल महीने జీఎస్టీ లెక్కించు వడ్డీ మీద శాతం నెలలు లెక్క జిఎస్టి கணக்கிடு சதவீதம் கணக்கிடுங்கள் ஜிஎஸ்டி ગણો ટકા ગણતરી ગણો হিসাব করুন শতাংশ গণনা কৰক এ গুন গণনা করুন करा टक्के मोजा काढा ಲೆಕ್ಕಿಸಿ ಶೇಕಡಾ ಜಿಎಸ್ಟಿ കണക്കാക്കുക ശതമാനം ശതമാനത്തിൽ ગણતરી કરો ਪ੍ਰਤੀਸ਼ਤ ਗਣਨਾ ਕਰੋ ଗଣନା କର ପ୍ରତିଶତ فیصد حساب کریں'
      .split(' '),
};
bool safeVoicePrompt(String text) {
  if (text.isEmpty ||
      text.length > 250 ||
      RegExp(
        r'[^\p{L}\p{M}\p{Nd}\s%₹.,?!+*/()-]',
        unicode: true,
      ).hasMatch(text))
    return false;
  final clean = _key(text);
  if (RegExp(
    r'\b(pin|password|otp|cvv|passphrase|account|card|phone|vault|customer|vendor|supplier)\b',
    caseSensitive: false,
  ).hasMatch(clean))
    return false;
  if (RegExp(r'\p{Nd}', unicode: true).hasMatch(text)) {
    if (!isVoiceCalculation(text) ||
        text.replaceAll(RegExp(r'[^\p{Nd}]', unicode: true), '').length > 14 ||
        RegExp(r'\p{Nd}{9}', unicode: true).hasMatch(text))
      return false;
  }
  return clean
      .split(' ')
      .every(
        (w) =>
            _publicWords.contains(w) ||
            RegExp(r'^\p{Nd}+$', unicode: true).hasMatch(w),
      );
}

bool isVoiceCalculation(String text) =>
    RegExp(r'\p{Nd}', unicode: true).hasMatch(text) &&
    RegExp(
      r'emi|gst|split|calculate|calculator|interest|వడ్డీ|జీఎస్టీ|జిఎస్టి|లెక్క|ब्याज|गणना|जीएसटी|கணக்கிடு|ஜிஎஸ்டி|ಲೆಕ್ಕಿಸಿ|ಜಿಎಸ್ಟಿ|കണക്കാക്കുക|હિસાબ|ગણો|ગણતરી|হিসাব|গণনা|मोजा|ਗਣਨਾ|ଗଣନା|حساب',
      caseSensitive: false,
    ).hasMatch(text);

/// Match an explicit rate and amount in either order. An unrecognized connector
/// is never sent to a model. Only accept the short "oni" artifact between values.
Map<String, dynamic>? localGst(String text) {
  final s = text
      .toLowerCase()
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceFirst(RegExp(r'[.!?]$'), '');
  if (s.length > 150 || !RegExp(r'\bgst\b').hasMatch(s)) return null;
  final match = RegExp(
    r'^(?:(?:please )?(?:calculate |compute )?)?(?:gst )?'
    r'(?:(\d{1,3})\s*(?:%|percent)(?: gst)? (?:on|oni|of|for) ₹?\s*(\d+(?:\.\d{1,2})?)'
    r'|₹?\s*(\d+(?:\.\d{1,2})?) (?:at|with) (\d{1,3})\s*(?:%|percent)(?: gst)?)'
    r'(?: (inclusive|exclusive))?$',
  ).firstMatch(s);
  if (match == null) return null;
  final rate = int.parse(match[1] ?? match[4]!);
  final amount = num.tryParse(match[2] ?? match[3]!);
  if (amount == null || !amount.isFinite || amount <= 0 || amount > 1000000000)
    return null;
  return {'amount': amount, 'gstRate': rate, 'mode': match[5] ?? 'exclusive'};
}
