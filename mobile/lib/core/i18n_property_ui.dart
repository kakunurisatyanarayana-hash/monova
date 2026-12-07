import 'i18n.dart';

/// Labels for the property onboarding card and the person-role dropdown. Every key lists all 13 languages.
const propertyUiStrings = <String, Map<AppLang, String>>{
  'propui_onb_title': {
    AppLang.en: 'Get started · {done} of {total} done', AppLang.hi: 'शुरू करें · {total} में से {done} पूरे हुए', AppLang.te: 'ప్రారంభించండి · {total}లో {done} పూర్తయ్యాయి',
    AppLang.bn: 'শুরু করুন · {total}টির মধ্যে {done}টি সম্পন্ন', AppLang.mr: 'सुरू करा · {total} पैकी {done} पूर्ण', AppLang.ta: 'தொடங்குங்கள் · {total}இல் {done} முடிந்தது',
    AppLang.kn: 'ಪ್ರಾರಂಭಿಸಿ · {total} ರಲ್ಲಿ {done} ಮುಗಿದಿದೆ', AppLang.ml: 'തുടങ്ങാം · {total}-ൽ {done} പൂർത്തിയായി', AppLang.gu: 'શરૂ કરો · {total} માંથી {done} પૂર્ણ',
    AppLang.pa: 'ਸ਼ੁਰੂ ਕਰੋ · {total} ਵਿੱਚੋਂ {done} ਹੋ ਗਏ', AppLang.or: 'ଆରମ୍ଭ କରନ୍ତୁ · {total} ମଧ୍ୟରୁ {done} ସମ୍ପୂର୍ଣ୍ଣ', AppLang.ur: 'شروع کریں · {total} میں سے {done} مکمل',
    AppLang.as: 'আৰম্ভ কৰক · {total}ৰ ভিতৰত {done}টা সম্পন্ন',
  },
  'propui_step_property_hint': {
    AppLang.en: 'The hotel, hostel, PG or flat you manage.', AppLang.hi: 'आप जो होटल, हॉस्टल, PG या फ़्लैट संभालते हैं।', AppLang.te: 'మీరు నిర్వహించే హోటల్, హాస్టల్, PG లేదా ఫ్లాట్.',
    AppLang.bn: 'আপনি যে হোটেল, হস্টেল, PG বা ফ্ল্যাট পরিচালনা করেন।', AppLang.mr: 'तुम्ही व्यवस्थापित करता ते हॉटेल, हॉस्टेल, PG किंवा फ्लॅट.', AppLang.ta: 'நீங்கள் நிர்வகிக்கும் ஹோட்டல், ஹாஸ்டல், PG அல்லது ஃப்ளாட்.',
    AppLang.kn: 'ನೀವು ನಿರ್ವಹಿಸುವ ಹೋಟೆಲ್, ಹಾಸ್ಟೆಲ್, PG ಅಥವಾ ಫ್ಲ್ಯಾಟ್.', AppLang.ml: 'നിങ്ങൾ നടത്തുന്ന ഹോട്ടൽ, ഹോസ്റ്റൽ, PG അല്ലെങ്കിൽ ഫ്ലാറ്റ്.', AppLang.gu: 'તમે સંભાળો છો તે હોટેલ, હોસ્ટેલ, PG કે ફ્લેટ.',
    AppLang.pa: 'ਤੁਸੀਂ ਚਲਾਉਂਦੇ ਹੋ ਉਹ ਹੋਟਲ, ਹੋਸਟਲ, PG ਜਾਂ ਫਲੈਟ।', AppLang.or: 'ଆପଣ ପରିଚାଳନା କରୁଥିବା ହୋଟେଲ, ହଷ୍ଟେଲ, PG କିମ୍ବା ଫ୍ଲାଟ।', AppLang.ur: 'وہ ہوٹل، ہاسٹل، PG یا فلیٹ جو آپ سنبھالتے ہیں۔',
    AppLang.as: 'আপুনি চলোৱা হোটেল, হষ্টেল, PG বা ফ্লেট।',
  },
  'propui_step_rooms_label': {
    AppLang.en: 'Add floors and rooms', AppLang.hi: 'मंज़िलें और कमरे जोड़ें', AppLang.te: 'అంతస్తులు, గదులు జోడించండి',
    AppLang.bn: 'তলা ও ঘর যোগ করুন', AppLang.mr: 'मजले आणि खोल्या जोडा', AppLang.ta: 'தளங்களையும் அறைகளையும் சேர்க்கவும்',
    AppLang.kn: 'ಮಹಡಿಗಳು ಮತ್ತು ಕೊಠಡಿಗಳನ್ನು ಸೇರಿಸಿ', AppLang.ml: 'നിലകളും മുറികളും ചേർക്കുക', AppLang.gu: 'માળ અને રૂમ ઉમેરો',
    AppLang.pa: 'ਮੰਜ਼ਿਲਾਂ ਅਤੇ ਕਮਰੇ ਜੋੜੋ', AppLang.or: 'ମହଲା ଓ ରୁମ୍ ଯୋଡ଼ନ୍ତୁ', AppLang.ur: 'منزلیں اور کمرے شامل کریں',
    AppLang.as: 'মহল আৰু কোঠা যোগ কৰক',
  },
  'propui_step_rooms_hint': {
    AppLang.en: 'Rooms and how many people share each one.', AppLang.hi: 'कमरे, और हर कमरे में कितने लोग साथ रहते हैं।', AppLang.te: 'గదులు, ప్రతి గదిలో ఎంతమంది కలిసి ఉంటారో.',
    AppLang.bn: 'ঘর, এবং প্রতিটি ঘরে কতজন একসঙ্গে থাকেন।', AppLang.mr: 'खोल्या, आणि प्रत्येक खोलीत किती लोक एकत्र राहतात.', AppLang.ta: 'அறைகள், ஒவ்வொரு அறையிலும் எத்தனை பேர் பகிர்ந்து கொள்கிறார்கள்.',
    AppLang.kn: 'ಕೊಠಡಿಗಳು, ಮತ್ತು ಪ್ರತಿ ಕೊಠಡಿಯಲ್ಲಿ ಎಷ್ಟು ಜನ ಹಂಚಿಕೊಳ್ಳುತ್ತಾರೆ.', AppLang.ml: 'മുറികളും ഓരോ മുറിയിലും എത്ര പേർ പങ്കിടുന്നു എന്നതും.', AppLang.gu: 'રૂમ, અને દરેક રૂમમાં કેટલા લોકો સાથે રહે છે.',
    AppLang.pa: 'ਕਮਰੇ, ਅਤੇ ਹਰ ਕਮਰੇ ਵਿੱਚ ਕਿੰਨੇ ਲੋਕ ਸਾਂਝੇ ਕਰਦੇ ਹਨ।', AppLang.or: 'ରୁମ୍, ଓ ପ୍ରତ୍ୟେକ ରୁମରେ କେତେ ଜଣ ଏକାଠି ରହନ୍ତି।', AppLang.ur: 'کمرے، اور ہر کمرے میں کتنے لوگ ساتھ رہتے ہیں۔',
    AppLang.as: 'কোঠা, আৰু প্ৰতিটো কোঠাত কিমান জন একেলগে থাকে।',
  },
  'propui_step_tenants_label': {
    AppLang.en: 'Add tenants', AppLang.hi: 'किराएदार जोड़ें', AppLang.te: 'అద్దెదారులను జోడించండి',
    AppLang.bn: 'ভাড়াটিয়া যোগ করুন', AppLang.mr: 'भाडेकरू जोडा', AppLang.ta: 'குடியிருப்பாளர்களைச் சேர்க்கவும்',
    AppLang.kn: 'ಬಾಡಿಗೆದಾರರನ್ನು ಸೇರಿಸಿ', AppLang.ml: 'വാടകക്കാരെ ചേർക്കുക', AppLang.gu: 'ભાડૂતો ઉમેરો',
    AppLang.pa: 'ਕਿਰਾਏਦਾਰ ਜੋੜੋ', AppLang.or: 'ଭଡ଼ିଆ ଯୋଡ଼ନ୍ତୁ', AppLang.ur: 'کرایہ دار شامل کریں',
    AppLang.as: 'ভাড়াটিয়া যোগ কৰক',
  },
  'propui_step_tenants_hint': {
    AppLang.en: 'People who stay, so rent and messages can be sent.', AppLang.hi: 'जो लोग रहते हैं, ताकि किराया और संदेश भेजे जा सकें।', AppLang.te: 'ఇక్కడ ఉండే వ్యక్తులు, అద్దె, సందేశాలు పంపడానికి.',
    AppLang.bn: 'যাঁরা থাকেন, যাতে ভাড়া ও বার্তা পাঠানো যায়।', AppLang.mr: 'येथे राहणारे लोक, जेणेकरून भाडे आणि संदेश पाठवता येतील.', AppLang.ta: 'தங்கும் நபர்கள், வாடகை மற்றும் செய்திகளை அனுப்ப முடியும்.',
    AppLang.kn: 'ಇಲ್ಲಿ ತಂಗುವವರು, ಬಾಡಿಗೆ ಮತ್ತು ಸಂದೇಶಗಳನ್ನು ಕಳುಹಿಸಲು.', AppLang.ml: 'താമസിക്കുന്നവർ, വാടകയും സന്ദേശങ്ങളും അയയ്ക്കാൻ കഴിയാൻ.', AppLang.gu: 'જે લોકો રહે છે, જેથી ભાડું અને સંદેશા મોકલી શકાય.',
    AppLang.pa: 'ਜੋ ਲੋਕ ਰਹਿੰਦੇ ਹਨ, ਤਾਂ ਜੋ ਕਿਰਾਇਆ ਅਤੇ ਸੁਨੇਹੇ ਭੇਜੇ ਜਾ ਸਕਣ।', AppLang.or: 'ଯେଉଁମାନେ ରହନ୍ତି, ଯାହାଫଳରେ ଭଡ଼ା ଓ ବାର୍ତ୍ତା ପଠାଯାଇ ପାରିବ।', AppLang.ur: 'جو لوگ رہتے ہیں، تاکہ کرایہ اور پیغامات بھیجے جا سکیں۔',
    AppLang.as: 'যিসকলে থাকে, যাতে ভাড়া আৰু বাৰ্তা পঠিয়াব পৰা যায়।',
  },
  'propui_step_form_label': {
    AppLang.en: 'Publish the complaint form', AppLang.hi: 'शिकायत फ़ॉर्म प्रकाशित करें', AppLang.te: 'ఫిర్యాదు ఫారమ్‌ను ప్రచురించండి',
    AppLang.bn: 'অভিযোগ ফর্ম প্রকাশ করুন', AppLang.mr: 'तक्रार फॉर्म प्रकाशित करा', AppLang.ta: 'புகார் படிவத்தை வெளியிடவும்',
    AppLang.kn: 'ದೂರು ಫಾರ್ಮ್ ಪ್ರಕಟಿಸಿ', AppLang.ml: 'പരാതി ഫോം പ്രസിദ്ധീകരിക്കുക', AppLang.gu: 'ફરિયાદ ફોર્મ પ્રકાશિત કરો',
    AppLang.pa: 'ਸ਼ਿਕਾਇਤ ਫ਼ਾਰਮ ਪ੍ਰਕਾਸ਼ਿਤ ਕਰੋ', AppLang.or: 'ଅଭିଯୋଗ ଫର୍ମ ପ୍ରକାଶ କରନ୍ତୁ', AppLang.ur: 'شکایت فارم شائع کریں',
    AppLang.as: 'অভিযোগ ফৰ্ম প্ৰকাশ কৰক',
  },
  'propui_step_form_hint': {
    AppLang.en: 'Lets tenants send complaints from the room QR code straight to this app, as well as through WhatsApp. Optional.',
    AppLang.hi: 'किरायेदार कमरे के QR कोड से सीधे इस ऐप पर शिकायतें भेज सकते हैं, और WhatsApp से भी। वैकल्पिक।',
    AppLang.te: 'గది QR కోడ్ నుండి నేరుగా ఈ యాప్‌కు, WhatsApp ద్వారా కూడా అద్దెదారులు ఫిర్యాదులు పంపేలా చేస్తుంది. ఐచ్ఛికం.',
    AppLang.bn: 'ভাড়াটিয়ারা ঘরের QR কোড থেকে সরাসরি এই অ্যাপে, এবং WhatsApp-এর মাধ্যমেও অভিযোগ পাঠাতে পারেন। ঐচ্ছিক।',
    AppLang.mr: 'भाडेकरू खोलीच्या QR कोडवरून थेट या अॅपवर, तसेच WhatsApp द्वारे तक्रारी पाठवू शकतात. ऐच्छिक.',
    AppLang.ta: 'அறையின் QR குறியீட்டிலிருந்து நேரடியாக இந்தச் செயலிக்கும், WhatsApp வழியாகவும் குடியிருப்பாளர்கள் புகார்களை அனுப்பலாம். விருப்பத்தேர்வு.',
    AppLang.kn: 'ಕೊಠಡಿಯ QR ಕೋಡ್‌ನಿಂದ ನೇರವಾಗಿ ಈ ಆ್ಯಪ್‌ಗೆ, ಮತ್ತು WhatsApp ಮೂಲಕವೂ ಬಾಡಿಗೆದಾರರು ದೂರುಗಳನ್ನು ಕಳುಹಿಸಬಹುದು. ಐಚ್ಛಿಕ.',
    AppLang.ml: 'മുറിയുടെ QR കോഡിൽനിന്ന് നേരിട്ട് ഈ ആപ്പിലേക്കും, WhatsApp വഴിയും വാടകക്കാർക്ക് പരാതികൾ അയയ്ക്കാം. ഐച്ഛികം.',
    AppLang.gu: 'ભાડૂતો રૂમના QR કોડ પરથી સીધી આ એપ પર, તેમજ WhatsApp દ્વારા પણ ફરિયાદો મોકલી શકે છે. વૈકલ્પિક.',
    AppLang.pa: 'ਕਿਰਾਏਦਾਰ ਕਮਰੇ ਦੇ QR ਕੋਡ ਤੋਂ ਸਿੱਧਾ ਇਸ ਐਪ ਉੱਤੇ, ਅਤੇ WhatsApp ਰਾਹੀਂ ਵੀ ਸ਼ਿਕਾਇਤਾਂ ਭੇਜ ਸਕਦੇ ਹਨ। ਵਿਕਲਪਿਕ।',
    AppLang.or: 'ଭଡ଼ିଆମାନେ ରୁମର QR କୋଡ୍‌ରୁ ସିଧାସଳଖ ଏହି ଆପ୍‌କୁ, ଏବଂ WhatsApp ମାଧ୍ୟମରେ ମଧ୍ୟ ଅଭିଯୋଗ ପଠାଇ ପାରିବେ। ଐଚ୍ଛିକ।',
    AppLang.ur: 'کرایہ دار کمرے کے QR کوڈ سے براہِ راست اس ایپ پر، اور WhatsApp کے ذریعے بھی شکایات بھیج سکتے ہیں۔ اختیاری۔',
    AppLang.as: 'ভাড়াটীয়াসকলে কোঠাৰ QR ক’ডৰ পৰা চোঁৱাকৈ এই এপলৈ, আৰু WhatsApp ৰ যোগেদি অভিযোগ পঠিয়াব পাৰে। ঐচ্ছিক।',
  },
  'propui_step_signin_label': {
    AppLang.en: 'Sign in the owner account', AppLang.hi: 'मालिक खाते में साइन इन करें', AppLang.te: 'యజమాని ఖాతాలో సైన్ ఇన్ చేయండి',
    AppLang.bn: 'মালিকের অ্যাকাউন্টে সাইন ইন করুন', AppLang.mr: 'मालकाच्या खात्यात साइन इन करा', AppLang.ta: 'உரிமையாளர் கணக்கில் உள்நுழையவும்',
    AppLang.kn: 'ಮಾಲೀಕರ ಖಾತೆಗೆ ಸೈನ್ ಇನ್ ಮಾಡಿ', AppLang.ml: 'ഉടമയുടെ അക്കൗണ്ടിൽ സൈൻ ഇൻ ചെയ്യുക', AppLang.gu: 'માલિકના ખાતામાં સાઇન ઇન કરો',
    AppLang.pa: 'ਮਾਲਕ ਦੇ ਖਾਤੇ ਵਿੱਚ ਸਾਈਨ ਇਨ ਕਰੋ', AppLang.or: 'ମାଲିକଙ୍କ ଆକାଉଣ୍ଟରେ ସାଇନ୍ ଇନ୍ କରନ୍ତୁ', AppLang.ur: 'مالک کے اکاؤنٹ میں سائن ان کریں',
    AppLang.as: 'মালিকৰ একাউণ্টত ছাইন ইন কৰক',
  },
  'propui_step_signin_hint': {
    AppLang.en: 'Needed only to receive those direct complaints on this phone. Verify your email once.',
    AppLang.hi: 'इस फ़ोन पर सीधी शिकायतें पाने के लिए ही ज़रूरी। अपना ईमेल एक बार सत्यापित करें।',
    AppLang.te: 'ఈ ఫోన్‌లో ఆ నేరుగా వచ్చే ఫిర్యాదులు అందుకోడానికి మాత్రమే అవసరం. మీ ఇమెయిల్‌ను ఒకసారి ధృవీకరించండి.',
    AppLang.bn: 'এই ফোনে সরাসরি সেই অভিযোগগুলো পেতে শুধু প্রয়োজন। একবার আপনার ইমেল যাচাই করুন।',
    AppLang.mr: 'या फोनवर थेट तक्रारी मिळवण्यासाठीच आवश्यक. तुमचा ईमेल एकदा पडताळा.',
    AppLang.ta: 'இந்தத் தொலைபேசியில் அந்த நேரடிப் புகார்களைப் பெறுவதற்கு மட்டுமே தேவை. உங்கள் மின்னஞ்சலை ஒருமுறை சரிபார்க்கவும்.',
    AppLang.kn: 'ಈ ಫೋನ್‌ನಲ್ಲಿ ನೇರ ದೂರುಗಳನ್ನು ಸ್ವೀಕರಿಸಲು ಮಾತ್ರ ಅಗತ್ಯ. ನಿಮ್ಮ ಇಮೇಲ್ ಅನ್ನು ಒಮ್ಮೆ ಪರಿಶೀಲಿಸಿ.',
    AppLang.ml: 'ഈ ഫോണിൽ നേരിട്ടുള്ള പരാതികൾ സ്വീകരിക്കാൻ മാത്രമാണ് ആവശ്യം. നിങ്ങളുടെ ഇമെയിൽ ഒരിക്കൽ സ്ഥിരീകരിക്കുക.',
    AppLang.gu: 'આ ફોન પર સીધી ફરિયાદો મેળવવા માટે જ જરૂરી. તમારું ઈમેલ એકવાર ચકાસો.',
    AppLang.pa: 'ਇਸ ਫ਼ੋਨ ਉੱਤੇ ਸਿੱਧੀਆਂ ਸ਼ਿਕਾਇਤਾਂ ਲੈਣ ਲਈ ਹੀ ਲੋੜੀਂਦਾ ਹੈ। ਆਪਣਾ ਈਮੇਲ ਇੱਕ ਵਾਰ ਤਸਦੀਕ ਕਰੋ।',
    AppLang.or: 'ଏହି ଫୋନରେ ସିଧାସଳଖ ସେହି ଅଭିଯୋଗ ପାଇବା ପାଇଁ କେବଳ ଆବଶ୍ୟକ। ଥରେ ଆପଣଙ୍କ ଇମେଲ୍ ଯାଞ୍ଚ କରନ୍ତୁ।',
    AppLang.ur: 'اس فون پر براہِ راست شکایات وصول کرنے کے لیے ہی ضروری ہے۔ اپنا ای میل ایک بار تصدیق کریں۔',
    AppLang.as: 'এই ফোনত সিধাসোঁ এই অভিযোগবোৰ পাবলৈহে লাগে। আপোনাৰ ইমেইল এবাৰ সত্যাপন কৰক।',
  },
  'propui_role_tenant': {
    AppLang.en: 'Tenant', AppLang.hi: 'किराएदार', AppLang.te: 'అద్దెదారు', AppLang.bn: 'ভাড়াটিয়া', AppLang.mr: 'भाडेकरू', AppLang.ta: 'வாடகைதாரர்',
    AppLang.kn: 'ಬಾಡಿಗೆದಾರ', AppLang.ml: 'വാടകക്കാരൻ', AppLang.gu: 'ભાડૂત', AppLang.pa: 'ਕਿਰਾਏਦਾਰ', AppLang.or: 'ଭଡ଼ିଆ', AppLang.ur: 'کرایہ دار', AppLang.as: 'ভাড়াটীয়া',
  },
  'propui_role_guest': {
    AppLang.en: 'Guest', AppLang.hi: 'मेहमान', AppLang.te: 'అతిథి', AppLang.bn: 'অতিথি', AppLang.mr: 'पाहुणा', AppLang.ta: 'விருந்தினர்',
    AppLang.kn: 'ಅತಿಥಿ', AppLang.ml: 'അതിഥി', AppLang.gu: 'મહેમાન', AppLang.pa: 'ਮਹਿਮਾਨ', AppLang.or: 'ଅତିଥି', AppLang.ur: 'مہمان', AppLang.as: 'অতিথি',
  },
  'propui_role_family': {
    AppLang.en: 'Family member', AppLang.hi: 'परिवार का सदस्य', AppLang.te: 'కుటుంబ సభ్యుడు', AppLang.bn: 'পরিবারের সদস্য', AppLang.mr: 'कुटुंब सदस्य', AppLang.ta: 'குடும்ப உறுப்பினர்',
    AppLang.kn: 'ಕುಟುಂಬ ಸದಸ್ಯ', AppLang.ml: 'കുടുംബാംഗം', AppLang.gu: 'કુટુંબના સભ્ય', AppLang.pa: 'ਪਰਿਵਾਰਕ ਮੈਂਬਰ', AppLang.or: 'ପରିବାର ସଦସ୍ୟ', AppLang.ur: 'خاندان کا فرد', AppLang.as: 'পৰিয়ালৰ সদস্য',
  },
  'propui_role_staff': {
    AppLang.en: 'Staff', AppLang.hi: 'स्टाफ़', AppLang.te: 'సిబ్బంది', AppLang.bn: 'কর্মী', AppLang.mr: 'कर्मचारी', AppLang.ta: 'ஊழியர்',
    AppLang.kn: 'ಸಿಬ್ಬಂದಿ', AppLang.ml: 'ജീവനക്കാരൻ', AppLang.gu: 'સ્ટાફ', AppLang.pa: 'ਸਟਾਫ਼', AppLang.or: 'କର୍ମଚାରୀ', AppLang.ur: 'عملہ', AppLang.as: 'কৰ্মচাৰী',
  },
  'propui_role_owner': {
    AppLang.en: 'Owner or manager', AppLang.hi: 'मालिक या प्रबंधक', AppLang.te: 'యజమాని లేదా మేనేజర్', AppLang.bn: 'মালিক বা ম্যানেজার', AppLang.mr: 'मालक किंवा व्यवस्थापक', AppLang.ta: 'உரிமையாளர் அல்லது மேலாளர்',
    AppLang.kn: 'ಮಾಲೀಕರು ಅಥವಾ ವ್ಯವಸ್ಥಾಪಕರು', AppLang.ml: 'ഉടമ അല്ലെങ്കിൽ മാനേജർ', AppLang.gu: 'માલિક અથવા મેનેજર', AppLang.pa: 'ਮਾਲਕ ਜਾਂ ਮੈਨੇਜਰ', AppLang.or: 'ମାଲିକ ବା ମ୍ୟାନେଜର', AppLang.ur: 'مالک یا منیجر', AppLang.as: 'মালিক বা মেনেজাৰ',
  },
};

const _personRoleKeys = <String, String>{
  'Tenant': 'propui_role_tenant',
  'Guest': 'propui_role_guest',
  'Family member': 'propui_role_family',
  'Staff': 'propui_role_staff',
  'Owner or manager': 'propui_role_owner',
};

/// Shows a person role (stored in English) in the current language.
String personRoleText(String stored) {
  final k = _personRoleKeys[stored];
  return k == null ? stored : tr(k);
}
