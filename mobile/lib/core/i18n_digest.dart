import 'i18n.dart';

/// Morning digest text: greetings, festival wishes and the day's dues. All 13 languages.
const digestStrings = <String, Map<AppLang, String>>{
  'dg_greet_morning': {
    AppLang.en: 'Good morning', AppLang.hi: 'शुभ प्रभात', AppLang.te: 'శుభోదయం', AppLang.bn: 'শুভ সকাল',
    AppLang.mr: 'सुप्रभात', AppLang.ta: 'காலை வணக்கம்', AppLang.kn: 'ಶುಭೋದಯ', AppLang.ml: 'സുപ്രഭാതം',
    AppLang.gu: 'સુપ્રભાત', AppLang.pa: 'ਸ਼ੁਭ ਸਵੇਰ', AppLang.or: 'ଶୁଭ ସକାଳ', AppLang.ur: 'صبح بخیر',
    AppLang.as: 'শুভ্ৰ প্ৰভাত',
  },
  'dg_greet_named': {
    AppLang.en: 'Good morning, {name}', AppLang.hi: 'शुभ प्रभात, {name}', AppLang.te: 'శుభోదయం, {name}', AppLang.bn: 'শুভ সকাল, {name}',
    AppLang.mr: 'सुप्रभात, {name}', AppLang.ta: 'காலை வணக்கம், {name}', AppLang.kn: 'ಶುಭೋದಯ, {name}', AppLang.ml: 'സുപ്രഭാതം, {name}',
    AppLang.gu: 'સુપ્રભાત, {name}', AppLang.pa: 'ਸ਼ੁਭ ਸਵੇਰ, {name}', AppLang.or: 'ଶୁଭ ସକାଳ, {name}', AppLang.ur: 'صبح بخیر، {name}',
    AppLang.as: 'শুভ্ৰ প্ৰভাত, {name}',
  },
  'dg_wish_festival': {
    AppLang.en: 'Happy {festival}', AppLang.hi: '{festival} की शुभकामनाएँ', AppLang.te: '{festival} శుభాకాంక్షలు', AppLang.bn: '{festival}-এর শুভেচ্ছা',
    AppLang.mr: '{festival}च्या शुभेच्छा', AppLang.ta: '{festival} நல்வாழ்த்துகள்', AppLang.kn: '{festival} ಶುಭಾಶಯಗಳು', AppLang.ml: '{festival} ആശംസകൾ',
    AppLang.gu: '{festival}ની શુભેચ્છાઓ', AppLang.pa: '{festival} ਦੀਆਂ ਸ਼ੁਭਕਾਮਨਾਵਾਂ', AppLang.or: '{festival}ର ଶୁଭେଚ୍ଛା', AppLang.ur: '{festival} کی مبارکباد',
    AppLang.as: '{festival}ৰ শুভেচ্ছা',
  },
  'dg_due_today': {
    AppLang.en: 'Due today: {items}', AppLang.hi: 'आज देय: {items}', AppLang.te: 'ఈ రోజు చెల్లించాల్సినవి: {items}', AppLang.bn: 'আজ দেয়: {items}',
    AppLang.mr: 'आज देय: {items}', AppLang.ta: 'இன்று செலுத்த வேண்டியவை: {items}', AppLang.kn: 'ಇಂದು ಬಾಕಿ: {items}', AppLang.ml: 'ഇന്ന് അടയ്ക്കേണ്ടവ: {items}',
    AppLang.gu: 'આજે બાકી: {items}', AppLang.pa: 'ਅੱਜ ਬਕਾਇਆ: {items}', AppLang.or: 'ଆଜି ଦେୟ: {items}', AppLang.ur: 'آج واجب الادا: {items}',
    AppLang.as: 'আজিৰ দায়: {items}',
  },
  'dg_more': {
    AppLang.en: 'and {n} more', AppLang.hi: 'और {n}', AppLang.te: 'మరో {n}', AppLang.bn: 'আরও {n}',
    AppLang.mr: 'आणखी {n}', AppLang.ta: 'மேலும் {n}', AppLang.kn: 'ಇನ್ನೂ {n}', AppLang.ml: 'കൂടാതെ {n}',
    AppLang.gu: 'અને {n} વધુ', AppLang.pa: 'ਹੋਰ {n}', AppLang.or: 'ଆହୁରି {n}', AppLang.ur: 'اور {n} مزید',
    AppLang.as: 'আৰু {n}',
  },
  'dg_none': {
    AppLang.en: 'Nothing is due today. Have a good day.', AppLang.hi: 'आज कुछ देय नहीं है। शुभ दिन!', AppLang.te: 'ఈ రోజు ఏదీ చెల్లించాల్సిన అవసరం లేదు. శుభ దినం!', AppLang.bn: 'আজ কিছু দেয় নেই। শুভ দিন।',
    AppLang.mr: 'आज काहीही देय नाही. शुभ दिवस!', AppLang.ta: 'இன்று எதுவும் செலுத்த வேண்டியதில்லை. நல்ல நாள்!', AppLang.kn: 'ಇಂದು ಯಾವುದೂ ಬಾಕಿ ಇಲ್ಲ. ಶುಭ ದಿನ!', AppLang.ml: 'ഇന്ന് അടയ്ക്കാനുള്ളതൊന്നുമില്ല. നല്ലൊരു ദിനം!',
    AppLang.gu: 'આજે કોઈ બાકી નથી. શુભ દિવસ!', AppLang.pa: 'ਅੱਜ ਕੋਈ ਬਕਾਇਆ ਨਹੀਂ ਹੈ। ਸ਼ੁਭ ਦਿਨ!', AppLang.or: 'ଆଜି କୌଣସି ଦେୟ ନାହିଁ। ଶୁଭ ଦିନ!', AppLang.ur: 'آج کوئی ادائیگی واجب نہیں۔ اچھا دن گزاریں!',
    AppLang.as: 'আজি কোনো দায় নাই। শুভ দিন।',
  },
};
