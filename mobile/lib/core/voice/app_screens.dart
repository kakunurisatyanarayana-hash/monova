/// Every screen the assistant can open. One list: the words are what people say (English, Hindi, Telugu),
/// and the route must exist in lib/app/router.dart. A test checks that every route here is in the router.
/// Screens with an id in the route (for example /person/:id) are not listed: the assistant opens the list
/// page and the user picks the item.
const appScreens = <(String, String, Set<String>)>[
  ('Home', '/home', {'home', 'హోమ్', 'होम'}),
  ('Money', '/money', {'money', 'paisa', 'paise', 'డబ్బు', 'पैसा', 'पैसे'}),
  ('Income and spending', '/entries', {'entries', 'income', 'spending', 'ఆదాయం', 'ఖర్చులు', 'खर्च'}),
  ('Credit book', '/ledger', {'credit', 'ledger', 'udhaar', 'udhar'}),
  ('Credit activity', '/ledger-activity', {'activity', 'history'}),
  ('Credit manager', '/credit-manager', {'creditmanager'}),
  ('Insights', '/insights', {'insights', 'insight', 'analysis'}),
  ('Accounts', '/accounts', {'accounts', 'account', 'bank'}),
  ('Credit cards', '/cards', {'cards', 'card'}),
  ('Saved cards', '/saved-cards', {'savedcards'}),
  ('Lending and borrowing', '/lending', {'lending', 'borrowing', 'lend', 'borrow'}),
  ('Planning', '/planning', {'planning', 'plan', 'plans', 'budget', 'budgets', 'goals', 'goal'}),
  ('Recurring bills', '/recurring', {'recurring', 'monthly'}),
  ('SIP and savings', '/sip', {'sip', 'savings'}),
  ('Purchases and warranty', '/purchases', {'purchases', 'warranty', 'purchase'}),
  ('Reminders', '/reminders', {'reminder', 'reminders', 'remind', 'రిమైండర్', 'रिमाइंडर'}),
  ('Notifications', '/notifications', {'notifications', 'notification', 'alerts'}),
  ('Report', '/report', {'report', 'reports'}),
  ('Documents', '/documents', {'documents', 'document', 'files'}),
  ('Monova QR', '/qr', {'qr', 'qrcode'}),
  ('Make a QR', '/qr/make', {'makeqr'}),
  ('Scan a QR', '/qr/scan', {'scan', 'scanner'}),
  ('QR invites', '/qr/invites', {'invites', 'invitations', 'invite'}),
  ('Location QR', '/qr/location', {'location'}),
  ('Loans and EMI', '/loans', {'loan', 'loans', 'emi', 'లోన్', 'लोन', 'कर्ज'}),
  ('Properties and rooms', '/property', {'rooms', 'room', 'property', 'properties', 'hostel', 'pg', 'గది', 'గదులు', 'कमरे', 'कमरा', 'कमरों'}),
  ('Rent due', '/rent-due', {'rentdue', 'rentdues', 'due'}),
  ('Owner account and sharing', '/owner-account', {'owner', 'sharing'}),
  ('Backup and restore', '/backup', {'backup', 'restore'}),
  ('Passwords and notes', '/vault', {'vault', 'passwords', 'notes'}),
  ('Vault hub', '/vault-hub', {'vaulthub'}),
  ('All services', '/services', {'services', 'service'}),
  ('Tools and calculators', '/tools', {'tools', 'calculator', 'calculators', 'కాలిక్యులేటర్', 'कैलकुलेटर'}),
  ('Loan and EMI calculator', '/tools/emi', {'emicalculator'}),
  ('Interest calculator', '/tools/interest', {'interest'}),
  ('GST calculator', '/tools/gst', {'gst'}),
  ('Income tax', '/tools/tax', {'tax', 'incometax', 'itr'}),
  ('Scientific calculator', '/tools/calculator', {'scientific'}),
  ('Split a bill', '/tools/split', {'split', 'bill'}),
  ('Health tools', '/tools/health', {'health', 'bmi'}),
  ('Age calculator', '/tools/age', {'age'}),
  ('Rent calculator', '/tools/rent', {'rentcalculator'}),
  ('Market rates', '/market', {'rates', 'rate', 'market', 'gold', 'silver', 'బంగారం', 'सोना', 'चांदी'}),
  ('Farm', '/farm', {'farm', 'farms', 'వ్యవసాయం', 'खेती'}),
  ('Farm records', '/farm/manage', {'records', 'manage'}),
  ('Labour', '/farm/labour', {'labour', 'labor', 'attendance', 'workers', 'కూలీ', 'కూలీలు', 'मजदूर', 'हाजिरी'}),
  ('Settings', '/settings', {'settings', 'setting', 'pin', 'సెట్టింగ్స్', 'सेटिंग्स'}),
  ('Profile', '/profile', {'profile', 'name'}),
  ('Activity', '/activity', {'activityfeed'}),
  ('Groups', '/groups', {'groups', 'group'}),
];

/// The first screen whose name is said, as (label, route), or null.
(String, String)? findAppScreen(List<String> words) {
  for (final (label, route, names) in appScreens) {
    if (words.any(names.contains)) return (label, route);
  }
  return null;
}
