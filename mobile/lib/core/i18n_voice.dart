import 'i18n.dart';

/// Names of the speech languages shown in the voice sheet's language list. Every key lists all 13 languages.
const voiceStrings = <String, Map<AppLang, String>>{
  'voice_lang_as': {
    AppLang.en: 'Assamese', AppLang.hi: 'असमिया', AppLang.te: 'అస్సామీ',
    AppLang.bn: 'অসমীয়া', AppLang.mr: 'आसामी', AppLang.ta: 'அசாமிய',
    AppLang.kn: 'ಅಸ್ಸಾಮಿ', AppLang.ml: 'അസമീസ്', AppLang.gu: 'આસામી',
    AppLang.pa: 'ਅਸਾਮੀ', AppLang.or: 'ଅସମିୟା', AppLang.ur: 'آسامی',
    AppLang.as: 'অসমীয়া',
  },
  'voice_lang_bn': {
    AppLang.en: 'Bengali', AppLang.hi: 'बांग्ला', AppLang.te: 'బెంగాలీ',
    AppLang.bn: 'বাংলা', AppLang.mr: 'बंगाली', AppLang.ta: 'வங்காளம்',
    AppLang.kn: 'ಬೆಂಗಾಳಿ', AppLang.ml: 'ബംഗാളി', AppLang.gu: 'બંગાળી',
    AppLang.pa: 'ਬੰਗਾਲੀ', AppLang.or: 'ବଙ୍ଗଳା', AppLang.ur: 'بنگالی',
    AppLang.as: 'বাংলা',
  },
  'voice_lang_en': {
    AppLang.en: 'English', AppLang.hi: 'अंग्रेज़ी', AppLang.te: 'ఇంగ్లీష్',
    AppLang.bn: 'ইংরেজি', AppLang.mr: 'इंग्रजी', AppLang.ta: 'ஆங்கிலம்',
    AppLang.kn: 'ಇಂಗ್ಲಿಷ್', AppLang.ml: 'ഇംഗ്ലീഷ്', AppLang.gu: 'અંગ્રેજી',
    AppLang.pa: 'ਅੰਗਰੇਜ਼ੀ', AppLang.or: 'ଇଂରାଜୀ', AppLang.ur: 'انگریزی',
    AppLang.as: 'ইংৰাজী',
  },
  'voice_lang_fr': {
    AppLang.en: 'French', AppLang.hi: 'फ़्रेंच', AppLang.te: 'ఫ్రెంచ్',
    AppLang.bn: 'ফরাসি', AppLang.mr: 'फ्रेंच', AppLang.ta: 'பிரெஞ்சு',
    AppLang.kn: 'ಫ್ರೆಂಚ್', AppLang.ml: 'ഫ്രഞ്ച്', AppLang.gu: 'ફ્રેન્ચ',
    AppLang.pa: 'ਫ਼ਰਾਂਸੀਸੀ', AppLang.or: 'ଫରାସୀ', AppLang.ur: 'فرانسیسی',
    AppLang.as: 'ফৰাসী',
  },
  'voice_lang_de': {
    AppLang.en: 'German', AppLang.hi: 'जर्मन', AppLang.te: 'జర్మన్',
    AppLang.bn: 'জার্মান', AppLang.mr: 'जर्मन', AppLang.ta: 'ஜெர்மன்',
    AppLang.kn: 'ಜರ್ಮನ್', AppLang.ml: 'ജർമ്മൻ', AppLang.gu: 'જર્મન',
    AppLang.pa: 'ਜਰਮਨ', AppLang.or: 'ଜର୍ମାନ', AppLang.ur: 'جرمن',
    AppLang.as: 'জাৰ্মান',
  },
  'voice_lang_gu': {
    AppLang.en: 'Gujarati', AppLang.hi: 'गुजराती', AppLang.te: 'గుజరాతీ',
    AppLang.bn: 'গুজরাটি', AppLang.mr: 'गुजराती', AppLang.ta: 'குஜராத்தி',
    AppLang.kn: 'ಗುಜರಾತಿ', AppLang.ml: 'ഗുജറാത്തി', AppLang.gu: 'ગુજરાતી',
    AppLang.pa: 'ਗੁਜਰਾਤੀ', AppLang.or: 'ଗୁଜରାଟୀ', AppLang.ur: 'گجراتی',
    AppLang.as: 'গুজৰাটী',
  },
  'voice_lang_hi': {
    AppLang.en: 'Hindi', AppLang.hi: 'हिन्दी', AppLang.te: 'హిందీ',
    AppLang.bn: 'হিন্দি', AppLang.mr: 'हिंदी', AppLang.ta: 'இந்தி',
    AppLang.kn: 'ಹಿಂದಿ', AppLang.ml: 'ഹിന്ദി', AppLang.gu: 'હિન્દી',
    AppLang.pa: 'ਹਿੰਦੀ', AppLang.or: 'ହିନ୍ଦୀ', AppLang.ur: 'ہندی',
    AppLang.as: 'হিন্দী',
  },
  'voice_lang_kn': {
    AppLang.en: 'Kannada', AppLang.hi: 'कन्नड़', AppLang.te: 'కన్నడ',
    AppLang.bn: 'কন্নড়', AppLang.mr: 'कन्नड', AppLang.ta: 'கன்னடம்',
    AppLang.kn: 'ಕನ್ನಡ', AppLang.ml: 'കന്നഡ', AppLang.gu: 'કન્નડ',
    AppLang.pa: 'ਕੰਨੜ', AppLang.or: 'କନ୍ନଡ଼', AppLang.ur: 'کنڑ',
    AppLang.as: 'কানাড়ী',
  },
  'voice_lang_ml': {
    AppLang.en: 'Malayalam', AppLang.hi: 'मलयालम', AppLang.te: 'మలయాళం',
    AppLang.bn: 'মালয়ালম', AppLang.mr: 'मल्याळम', AppLang.ta: 'மலையாளம்',
    AppLang.kn: 'ಮಲಯಾಳಂ', AppLang.ml: 'മലയാളം', AppLang.gu: 'મલયાલમ',
    AppLang.pa: 'ਮਲਿਆਲਮ', AppLang.or: 'ମଲୟାଲମ୍', AppLang.ur: 'ملیالم',
    AppLang.as: 'মালয়ালম',
  },
  'voice_lang_mr': {
    AppLang.en: 'Marathi', AppLang.hi: 'मराठी', AppLang.te: 'మరాఠీ',
    AppLang.bn: 'মারাঠি', AppLang.mr: 'मराठी', AppLang.ta: 'மராத்தி',
    AppLang.kn: 'ಮರಾಠಿ', AppLang.ml: 'മറാത്തി', AppLang.gu: 'મરાઠી',
    AppLang.pa: 'ਮਰਾਠੀ', AppLang.or: 'ମରାଠୀ', AppLang.ur: 'مراٹھی',
    AppLang.as: 'মাৰাঠী',
  },
  'voice_lang_or': {
    AppLang.en: 'Odia', AppLang.hi: 'ओड़िया', AppLang.te: 'ఒడియా',
    AppLang.bn: 'ওড়িয়া', AppLang.mr: 'ओडिया', AppLang.ta: 'ஒடியா',
    AppLang.kn: 'ಒಡಿಯಾ', AppLang.ml: 'ഒഡിയ', AppLang.gu: 'ઓડિયા',
    AppLang.pa: 'ਓੜੀਆ', AppLang.or: 'ଓଡ଼ିଆ', AppLang.ur: 'اڑیہ',
    AppLang.as: 'ওড়িয়া',
  },
  'voice_lang_pa': {
    AppLang.en: 'Punjabi', AppLang.hi: 'पंजाबी', AppLang.te: 'పంజాబీ',
    AppLang.bn: 'পাঞ্জাবি', AppLang.mr: 'पंजाबी', AppLang.ta: 'பஞ்சாபி',
    AppLang.kn: 'ಪಂಜಾಬಿ', AppLang.ml: 'പഞ്ചാബി', AppLang.gu: 'પંજાબી',
    AppLang.pa: 'ਪੰਜਾਬੀ', AppLang.or: 'ପଞ୍ଜାବୀ', AppLang.ur: 'پنجابی',
    AppLang.as: 'পাঞ্জাবী',
  },
  'voice_lang_es': {
    AppLang.en: 'Spanish', AppLang.hi: 'स्पेनिश', AppLang.te: 'స్పానిష్',
    AppLang.bn: 'স্প্যানিশ', AppLang.mr: 'स्पॅनिश', AppLang.ta: 'ஸ்பானிஷ்',
    AppLang.kn: 'ಸ್ಪ್ಯಾನಿಷ್', AppLang.ml: 'സ്പാനിഷ്', AppLang.gu: 'સ્પેનિશ',
    AppLang.pa: 'ਸਪੇਨੀ', AppLang.or: 'ସ୍ପାନିସ୍', AppLang.ur: 'ہسپانوی',
    AppLang.as: 'স্পেনিশ',
  },
  'voice_lang_ta': {
    AppLang.en: 'Tamil', AppLang.hi: 'तमिल', AppLang.te: 'తమిళం',
    AppLang.bn: 'তামিল', AppLang.mr: 'तमिळ', AppLang.ta: 'தமிழ்',
    AppLang.kn: 'ತಮಿಳು', AppLang.ml: 'തമിഴ്', AppLang.gu: 'તમિલ',
    AppLang.pa: 'ਤਮਿਲ', AppLang.or: 'ତମିଲ', AppLang.ur: 'تامل',
    AppLang.as: 'তামিল',
  },
  'voice_lang_te': {
    AppLang.en: 'Telugu', AppLang.hi: 'तेलुगु', AppLang.te: 'తెలుగు',
    AppLang.bn: 'তেলুগু', AppLang.mr: 'तेलुगू', AppLang.ta: 'தெலுங்கு',
    AppLang.kn: 'ತೆಲುಗು', AppLang.ml: 'തെലുങ്ക്', AppLang.gu: 'તેલુગુ',
    AppLang.pa: 'ਤੇਲੁਗੂ', AppLang.or: 'ତେଲୁଗୁ', AppLang.ur: 'تیلگو',
    AppLang.as: 'তেলুগু',
  },
  'voice_lang_ur': {
    AppLang.en: 'Urdu', AppLang.hi: 'उर्दू', AppLang.te: 'ఉర్దూ',
    AppLang.bn: 'উর্দু', AppLang.mr: 'उर्दू', AppLang.ta: 'உருது',
    AppLang.kn: 'ಉರ್ದು', AppLang.ml: 'ഉറുദു', AppLang.gu: 'ઉર્દૂ',
    AppLang.pa: 'ਉਰਦੂ', AppLang.or: 'ଉର୍ଦୁ', AppLang.ur: 'اردو',
    AppLang.as: 'উৰ্দু',
  },
};

/// Stored speech-language code (the part before the dash, e.g. 'te' in 'te-IN') to its tr key.
const _voiceLanguageKeys = <String, String>{
  'as': 'voice_lang_as', 'bn': 'voice_lang_bn', 'en': 'voice_lang_en', 'fr': 'voice_lang_fr',
  'de': 'voice_lang_de', 'gu': 'voice_lang_gu', 'hi': 'voice_lang_hi', 'kn': 'voice_lang_kn',
  'ml': 'voice_lang_ml', 'mr': 'voice_lang_mr', 'or': 'voice_lang_or', 'pa': 'voice_lang_pa',
  'es': 'voice_lang_es', 'ta': 'voice_lang_ta', 'te': 'voice_lang_te', 'ur': 'voice_lang_ur',
};

/// The shown name of a speech language, or null when the code has no name in the table.
String? voiceLanguageName(String code) {
  final key = _voiceLanguageKeys[code];
  return key == null ? null : tr(key);
}
