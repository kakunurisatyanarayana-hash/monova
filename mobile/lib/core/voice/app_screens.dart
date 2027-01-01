/// Every user-facing page the assistant can open. One list: the words are what people say (English, Hindi, Telugu),
/// and the route must exist in lib/app/router.dart. A test checks that every static route there is listed here.
/// Screens with an id in the route (for example /person/:id) are not listed: the assistant opens the list
/// page and the user picks the item. Sign-in, setup and public QR pages are not listed either.
const appScreens = <(String, String, Set<String>)>[
  ('Staff and payroll','/staff',{'staff','payroll','employees','సిబ్బంది','జీతాలు','कर्मचारी','वेतन'}),
  ('Stock and team register','/register',{'stock','inventory','register','స్టాక్','स्टॉक'}),
  ('Search saved records', '/voice-search', {'searchrecords'}),
  ('Home', '/home', {'home', 'హోమ్', 'होम'}),
  ('Money', '/money', {'money', 'paisa', 'paise', 'డబ్బు', 'पैसा', 'पैसे'}),
  ('Income and spending', '/entries', {'entries', 'income', 'spending', 'ఆదాయం', 'ఖర్చులు', 'खर्च'}),
  ('Credit book', '/ledger', {'customers', 'customer', 'credit', 'ledger', 'udhaar', 'udhar', 'ग्राहक', 'క్రెడిట్', 'क्रेडिट'}),
  ('Possible duplicates', '/duplicates', {'duplicate', 'duplicates', 'डुप्लिकेट', 'డూప్లికేట్లు'}),
  ('Credit activity', '/ledger-activity', {'activity', 'history'}),
  ('Credit manager', '/credit-manager', {'creditmanager', 'manager'}),
  ('Insights', '/insights', {'insights', 'insight', 'analysis', 'इनसाइट्स'}),
  ('Accounts', '/accounts', {'accounts', 'account', 'bank', 'खाते', 'ఖాతాలు'}),
  ('Credit cards', '/cards', {'cards', 'card', 'కార్డులు', 'कार्ड'}),
  ('Saved cards', '/saved-cards', {'savedcards', 'saved'}),
  ('Lending and borrowing', '/lending', {'lending', 'borrowing', 'lend', 'borrow', 'उधार', 'అప్పు'}),
  ('Budgets and savings', '/planning', {'planning', 'budget', 'budgets', 'plan', 'బడ్జెట్'}),
  ('Recurring bills', '/recurring', {'recurring', 'monthly', 'आवर्ती', 'పునరావృత'}),
  ('SIP and savings', '/sip', {'sip', 'savings', 'saving', 'बचत', 'పొదుపు'}),
  ('Purchases and warranty', '/purchases', {'purchases', 'warranty', 'purchase'}),
  ('Reminders', '/reminders', {'reminder', 'reminders', 'remind', 'రిమైండర్', 'रिमाइंडर'}),
  ('Birthdays', '/birthdays', {'birthday', 'birthdays', 'birth', 'బర్త్‌డే', 'जन्मदिन', 'वाढदिवस'}),
  ('Notifications', '/notifications', {'notifications', 'notification', 'alerts'}),
  ('Report', '/report', {'report', 'reports'}),
  ('Monthly review', '/monthly-review', {'monthlyreview', 'review', 'reviews'}),
  ('Documents', '/documents', {'documents', 'document', 'files'}),
  ('Monova QR', '/qr', {'qr', 'qrcode'}),
  ('Make a QR', '/qr/make', {'makeqr'}),
  ('Scan a QR', '/qr/scan', {'scan', 'scanner'}),
  ('QR invites', '/qr/invites', {'invites', 'invitations', 'invite'}),
  ('Location QR', '/qr/location', {'location'}),
  ('Loans and EMI', '/loans', {'loan', 'loans', 'emi', 'లోన్', 'లోన్లు', 'लोन', 'कर्ज', 'ईएमआई'}),
  ('Properties and rooms', '/property', {'rooms', 'room', 'property', 'properties', 'hostel', 'pg', 'గది', 'గదులు', 'कमरे', 'कमरा', 'कमरों'}),
  ('Rent due', '/rent-due', {'rentdue', 'rentdues', 'due'}),
  ('Owner account and sharing', '/owner-account', {'owner', 'sharing'}),
  ('Backup and restore', '/backup', {'backup', 'restore', 'बैकअप', 'బ్యాకప్'}),
  ('Passwords and notes', '/vault', {'passwords', 'password', 'notes', 'note', 'पासवर्ड', 'నోట్స్', 'नोट्स'}),
  ('Vault hub', '/vault-hub', {'vault', 'vaulthub'}),
  ('All services', '/services', {'services', 'service', 'సేవలు', 'सेवाएं'}),
  ('Tools and calculators', '/tools', {'tools', 'calculator', 'calculators', 'కాలిక్యులేటర్', 'कैलकुलेटर'}),
  ('Loan and EMI calculator', '/tools/emi', {'emicalculator'}),
  ('Interest calculator', '/tools/interest', {'interest'}),
  ('GST calculator', '/tools/gst', {'gst'}),
  ('Income tax', '/tools/tax', {'tax', 'incometax', 'itr'}),
  ('Scientific calculator', '/tools/calculator', {'scientific'}),
  ('Split a bill', '/tools/split', {'split', 'bill'}),
  ('Health tools', '/tools/health', {'health', 'bmi'}),
  ('Age calculator', '/tools/age', {'age'}),
  ('Time calculator', '/tools/time', {'timecalculator', 'timezone', 'timezones'}),
  ('Currency converter', '/tools/currency', {'currency', 'converter', 'exchange', 'forex', 'dollar', 'dollars'}),
  ('Unit converter', '/tools/units', {'unit', 'units', 'converter', 'acre', 'gunta', 'cent', 'cents', 'measure', 'measurement'}),
  ('World clocks', '/tools/clocks', {'clock', 'clocks', 'worldclock', 'worldclocks'}),
  ('Hindu calendar', '/tools/calendar', {'calendar', 'panchang', 'panchangam', 'tithi', 'festival', 'festivals', 'muhurta', 'muhurtam', 'hindu'}),
  ('Rent calculator', '/tools/rent', {'rentcalculator'}),
  ('Market rates', '/market', {'rates', 'rate', 'market', 'gold', 'silver', 'బంగారం', 'सोना', 'चांदी'}),
  ('Farm', '/farm', {'farm', 'farms', 'వ్యవసాయం', 'खेती'}),
  ('Farm records', '/farm/manage', {'records', 'manage'}),
  ('Labour', '/farm/labour', {'labour', 'labor', 'attendance', 'workers', 'కూలీ', 'కూలీలు', 'मजदूर', 'हाजिरी'}),
  ('Settings', '/settings', {'settings', 'setting', 'pin', 'సెట్టింగ్స్', 'सेटिंग्स'}),
  ('Profile', '/profile', {'profile', 'name', 'ప్రొఫైల్', 'प्रोफाइल'}),
  ('Activity', '/activity', {'activityfeed', 'feed', 'కార్యకలాపం', 'गतिविधि'}),
  ('Groups', '/groups', {'groups', 'group', 'గ్రూపులు', 'समूह'}),
  ('Menu', '/menu', {'menu', 'మెనూ', 'మెను', 'मेन्यू', 'मेनू', 'মেনু', 'பட்டியல்', 'ಮೆನು', 'മെനു', 'મેનુ', 'ਮੀਨੂ', 'ମେନୁ', 'مینو'}),
  ('Billing', '/billing', {'hotel', 'హోటల్', 'होटल', 'billing', 'checkout', 'receipts', 'బిల్లింగ్', 'बिलिंग'}),
  ('Tables', '/tables', {'tables', 'table', 'restaurant', 'టేబుల్', 'టేబుల్స్', 'टेबल'}),
  ('Fee plans', '/fees', {'fees', 'fee', 'school', 'college', 'tuition'}),
  ('Budgets, goals and recurring', '/plans', {'plans', 'goals', 'goal'}),
];

/// The screen whose name best matches the words said, as (label, route), or null.
/// A word counts for a screen when it is one of the screen's words or appears in its label.
/// The screen that matches the most words wins; on a tie the earlier entry in [appScreens] wins.
(String, String)? findAppScreen(List<String> words) {
  (String, String)? best;
  var bestScore = 0;
  for (final (label, route, names) in appScreens) {
    final labelWords = _labelWords(label);
    final score = {for (final w in words) if (names.contains(w) || labelWords.contains(w)) w}.length;
    if (score > bestScore) {
      bestScore = score;
      best = (label, route);
    }
  }
  return best;
}

/// The English words of a screen label, lower-case, without short filler words ("Credit book" gives credit and book).
Set<String> _labelWords(String label) => {
      for (final w in label.toLowerCase().split(RegExp(r'[^a-z]+')))
        if (w.length > 2 && w != 'and') w,
    };
