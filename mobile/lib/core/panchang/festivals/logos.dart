/// Outline logos for each festival, drawn in one style: 64 by 64, stroked, and coloured by the theme.
/// Each symbol is chosen for what the festival is known by: a linga for Shivaratri, the conch and discus for
/// Vishnu's festivals, the bow for Ram Navami, and so on. Festivals that share a deity or observance share a symbol.
library;

String _svg(String body) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="currentColor" '
    'stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round">$body</svg>';

final _linga = _svg(
    '<path d="M24 14c0-4 16-4 16 0v24c4 4 6 8 6 12H18c0-4 2-8 6-12z"/><ellipse cx="32" cy="52" rx="20" ry="5"/>');
final _trident = _svg('<path d="M32 22v36M22 6l4 14c0 4 6 6 6 6s6-2 6-6l4-14M22 20h20"/>');
final _bull = _svg(
    '<path d="M10 18l10 8h24l10-8-3 14c0 10-8 18-17 18s-17-8-17-18z"/><circle cx="26" cy="32" r="1.5"/><circle cx="38" cy="32" r="1.5"/>');
final _conch = _svg('<path d="M12 46c0-16 10-30 24-30 10 0 16 8 14 16-2 6-8 8-12 4-3-3 0-8 4-7"/>');
final _discus = _svg('<circle cx="32" cy="32" r="20"/><circle cx="32" cy="32" r="6"/><path d="M32 12v8M32 44v8M12 32h8M44 32h8"/>');
final _lotus = _svg(
    '<path d="M32 50c-6-4-12-14-12-22 4 2 8 6 12 8 4-2 8-6 12-8 0 8-6 18-12 22z"/><path d="M20 28c-4-6-2-14 4-16M44 28c4-6 2-14-4-16M32 50v8"/>');
final _diya = _svg('<path d="M14 36h36c0 10-8 16-18 16s-18-6-18-16z"/><path d="M32 36V26"/><path d="M32 12c3 4 4 7 4 10a4 4 0 01-8 0c0-3 1-6 4-10z"/>');
final _flute = _svg('<path d="M8 44L56 24"/><circle cx="26" cy="36" r="1.5"/><circle cx="34" cy="32" r="1.5"/><circle cx="42" cy="28" r="1.5"/>');
final _feather = _svg('<path d="M32 58C18 44 16 26 32 6c16 20 14 38 0 52z"/><circle cx="32" cy="26" r="6"/>');
final _bow = _svg('<path d="M16 8c14 16 14 32 0 48"/><path d="M16 8v48"/><path d="M12 32h42M46 26l8 6-8 6"/>');
final _sword = _svg('<path d="M32 6v40M24 40h16M32 46v8M28 54h8"/>');
final _lion = _svg(
    '<path d="M16 26c0-12 8-18 16-18s16 6 16 18c0 8-4 12-6 16l-10 8-10-8c-2-4-6-8-6-16z"/><circle cx="26" cy="28" r="2"/><circle cx="38" cy="28" r="2"/>');
final _elephant = _svg('<path d="M20 14c-8 4-10 14-6 24 3 8 10 14 18 14 8 0 16-6 16-16 0-10-6-20-14-22"/><path d="M28 36c0 8-4 12-8 16"/>');
final _monkey = _svg('<circle cx="32" cy="32" r="18"/><circle cx="24" cy="30" r="2"/><circle cx="40" cy="30" r="2"/><path d="M26 40c3 3 9 3 12 0"/>');
final _sun = _svg('<circle cx="32" cy="32" r="10"/><path d="M32 8v8M32 48v8M8 32h8M48 32h8M15 15l6 6M43 43l6 6M49 15l-6 6M21 43l-6 6"/>');
final _wheel = _svg('<circle cx="32" cy="32" r="20"/><circle cx="32" cy="32" r="4"/><path d="M32 12v40M12 32h40M19 19l26 26M45 19L19 45"/>');
final _crescent = _svg('<path d="M40 10a22 22 0 1 0 14 34 18 18 0 0 1-14-34z"/>');
final _crescentStar = _svg('<path d="M40 10a22 22 0 1 0 14 34 18 18 0 0 1-14-34z"/><path d="M50 14l2 5 5 1-4 3 1 5-4-3-4 3 1-5-4-3 5-1z"/>');
final _fullMoon = _svg('<circle cx="32" cy="32" r="20"/>');
final _newMoon = _svg('<circle cx="32" cy="32" r="20" stroke-dasharray="4 4"/>');
final _halfMoon = _svg('<circle cx="32" cy="32" r="20"/><path d="M32 12a20 20 0 0 1 0 40z"/>');
final _waning = _svg('<path d="M24 12a20 20 0 1 1 0 40 16 16 0 0 0 0-40z"/>');
final _star = _svg('<path d="M32 8l6 16h16l-13 10 5 16-14-10-14 10 5-16-13-10h16z"/>');
final _tree = _svg('<path d="M32 8l-14 20h8l-12 16h10l-6 8h32l-6-8h10L46 28h8z"/><path d="M32 52v6"/>');
final _egg = _svg('<ellipse cx="32" cy="34" rx="14" ry="18"/><path d="M26 24c2-2 4-2 6-2"/>');
final _cross = _svg('<path d="M28 6h8v18h18v8H36v26h-8V32H10v-8h18z"/>');
final _khanda = _svg('<path d="M32 8v48M22 20c-6 8-6 22 0 32M42 20c6 8 6 22 0 32"/><circle cx="32" cy="32" r="16"/>');
final _hand = _svg('<path d="M22 32v-10c0-3 4-3 4 0v8M26 26v-14c0-3 4-3 4 0v14M30 24v-16c0-3 4-3 4 0v16M34 26v-12c0-3 4-3 4 0v14M38 30v-6c0-3 4-3 4 0v14c0 10-6 16-14 16-6 0-10-4-12-10"/>');
final _knot = _svg('<path d="M8 32h48M20 24c0 16 24 16 24 0"/>');
final _siblings = _svg('<circle cx="24" cy="24" r="6"/><circle cx="40" cy="24" r="6"/><path d="M12 52c0-10 6-14 12-14M52 52c0-10-6-14-12-14"/>');
final _boat = _svg('<path d="M8 36h48c-4 10-12 14-24 14S12 46 8 36zM32 36V12M32 14l14 12"/>');
final _pot = _svg('<path d="M16 26h32c0 14-6 24-16 24S16 40 16 26zM16 26c-4-8 0-14 4-16h24c4 2 8 8 4 16"/>');
final _dhol = _svg('<ellipse cx="32" cy="22" rx="20" ry="8"/><path d="M12 22v20c0 4 9 8 20 8s20-4 20-8V22M20 22v20M44 22v20"/>');
final _bonfire = _svg('<path d="M32 10c6 8 10 14 10 22a10 10 0 01-20 0c0-6 4-10 6-14 0 4 2 6 4 6 0-6-2-10 0-14z"/><path d="M16 54h32M20 48l24 6"/>');
final _tulsi = _svg('<path d="M18 40h28l-4 14H22z"/><path d="M32 40V24M32 24c-8 0-10-8-8-12 6 0 8 6 8 12zM32 24c8 0 10-8 8-12-6 0-8 6-8 12z"/>');
final _flower = _svg(
    '<circle cx="32" cy="32" r="6"/><path d="M32 8a8 8 0 010 16 8 8 0 010-16zM32 40a8 8 0 010 16 8 8 0 010-16zM8 32a8 8 0 0116 0 8 8 0 01-16 0zM40 32a8 8 0 0116 0 8 8 0 01-16 0z"/>');
final _wheat = _svg('<path d="M32 58V14M32 26c-6-2-8-8-6-14 6 2 8 8 6 14zM32 26c6-2 8-8 6-14-6 2-8 8-6 14zM32 40c-6-2-8-8-6-14 6 2 8 8 6 14zM32 40c6-2 8-8 6-14-6 2-8 8-6 14z"/>');
final _bowl = _svg('<path d="M10 32h44c0 12-10 20-22 20S10 44 10 32zM22 20c0-4 4-6 10-6s10 2 10 6"/>');
final _book = _svg('<path d="M10 14h16c3 0 6 2 6 4 0-2 3-4 6-4h16v36H38c-3 0-6 2-6 4 0-2-3-4-6-4H10z"/>');
final _swan = _svg('<path d="M12 40c4-12 14-16 22-12 6 3 10 10 14 6-2 8-10 16-22 16-8 0-12-4-14-10z"/>');
final _cow = _svg('<path d="M16 22c0-6 6-8 16-8s16 2 16 8v10c0 10-6 16-16 16S16 42 16 32z"/><path d="M16 22l-6-6M48 22l6-6M26 40h12"/>');
final _dog = _svg('<path d="M14 26c0-6 4-10 10-10 4 0 6 2 8 4 6 0 12 4 12 12v12H42V40H24v10H14V26z"/>');
final _snake = _svg('<path d="M10 52c10-4 4-16 16-16s6-20 18-20 14 10 10 14"/><circle cx="50" cy="26" r="1.5"/>');
final _lantern = _svg('<path d="M22 14h20l4 8v22l-4 8H22l-4-8V22z"/><path d="M26 34h12"/>');
final _dandiya = _svg('<path d="M20 12l24 40M44 12L20 52"/>');
final _spectacles = _svg('<circle cx="22" cy="32" r="8"/><circle cx="42" cy="32" r="8"/><path d="M30 32h4M14 30L8 26M50 30l6-4"/>');
final _scales = _svg('<path d="M32 10v44M16 18h32M16 18l-8 16c0 4 4 6 8 6s8-2 8-6zM48 18l8 16c0 4-4 6-8 6s-8-2-8-6z"/>');
final _globe = _svg('<circle cx="32" cy="32" r="22"/><path d="M10 32h44M32 10c-8 8-8 36 0 44M32 10c8 8 8 36 0 44"/>');
final _sapling = _svg('<path d="M32 58V30M32 30c-10 0-14-8-12-14 8 0 12 6 12 14zM32 30c10 0 14-8 12-14-8 0-12 6-12 14z"/>');
final _drop = _svg('<path d="M32 10c8 12 14 20 14 28a14 14 0 01-28 0c0-8 6-16 14-28z"/>');
final _duck = _svg('<path d="M10 40h36c8 0 10-6 6-10-2-2-6-2-8 0l-8 6H10z"/>');
final _stethoscope = _svg('<path d="M20 10v18a10 10 0 0020 0V10M30 38v4a8 8 0 0016 0v-4"/>');
final _ribbon = _svg('<path d="M24 16c-6 0-8 6-8 12s2 10 8 10M40 16c6 0 8 6 8 12s-2 10-8 10M24 38l-6 16M40 38l6 16"/>');
final _family = _svg(
    '<circle cx="22" cy="22" r="5"/><circle cx="42" cy="22" r="5"/><circle cx="32" cy="34" r="5"/><path d="M14 46c0-6 4-8 8-8s8 2 8 8M34 46c0-6 4-8 8-8s8 2 8 8"/>');
final _person = _svg('<circle cx="32" cy="18" r="8"/><path d="M18 56c0-12 6-20 14-20s14 8 14 20"/>');
final _wheelchair = _svg('<circle cx="28" cy="14" r="5"/><path d="M26 22v16h16l4 10M26 30h12M26 38l-6 14"/><circle cx="24" cy="46" r="8"/>');
final _yoga = _svg('<circle cx="32" cy="14" r="6"/><path d="M32 22v14M18 30h28M32 36l-10 16M32 36l10 16"/>');
final _newspaper = _svg('<rect x="10" y="14" width="44" height="38" rx="2"/><path d="M18 24h28M18 32h28M18 40h16"/>');
final _museum = _svg('<path d="M8 26L32 12l24 14M12 28v22M22 28v22M32 28v22M42 28v22M52 28v22M8 54h48"/>');
final _peace = _svg('<circle cx="32" cy="32" r="22"/><path d="M32 10v44M32 32L16 50M32 32l16 18"/>');
final _balloon = _svg('<ellipse cx="32" cy="24" rx="12" ry="14"/><path d="M32 38c-2 6 2 10 0 16"/>');
final _tie = _svg('<path d="M26 10h12l3 8-9 30-9-30z"/>');
final _female = _svg('<circle cx="32" cy="24" r="12"/><path d="M32 36v18M24 48h16"/>');
final _apple = _svg('<path d="M32 18c-6-4-18-2-18 12 0 12 8 22 18 16 10 6 18-4 18-16 0-14-12-16-18-12z"/><path d="M32 18c0-4 2-8 6-8"/>');
final _popper = _svg('<path d="M12 52l14-30 16 16zM36 22c4-6 10-8 16-6M44 14l4-6M34 10l-2-6M50 28l6-2"/>');
final _flag = _svg('<path d="M20 8v48M20 10h26l-6 8 6 8H20"/>');
final _fireworks = _svg('<path d="M32 32L32 10M32 32l16-12M32 32l16 12M32 32l-16 12M32 32l-16-12M32 32L12 32M32 32L52 32"/>');
final _coin = _svg('<circle cx="32" cy="32" r="20"/><path d="M32 20v24M26 28c0-3 3-4 6-4s6 1 6 4-3 4-6 4-6 1-6 4 3 4 6 4 6-1 6-4"/>');
final _splash = _svg('<path d="M10 44c6-16 14-22 22-22 10 0 14 8 22 4-4 10-10 16-20 16-6 0-10 2-12 6-4-2-8-4-12-4z"/>');
final _mosque = _svg('<path d="M12 56V34c0-10 8-16 20-16s20 6 20 16v22M32 18v-6M28 12h8M22 56V44h20v12"/>');
final _candle = _svg('<rect x="26" y="26" width="12" height="28"/><path d="M32 20c-2-4 2-6 0-10"/>');
final _cloud = _svg('<path d="M16 44a10 10 0 010-20 14 14 0 0126-4 12 12 0 010 24z"/>');
final _wind = _svg('<path d="M8 24h34a8 8 0 10-8-8M8 36h44a8 8 0 11-8 8M8 48h20"/>');
final _leaf = _svg('<path d="M12 52c0-24 16-40 40-40 0 24-16 40-40 40zM12 52l24-24"/>');
final _trimurti = _svg('<circle cx="20" cy="32" r="8"/><circle cx="32" cy="24" r="8"/><circle cx="44" cy="32" r="8"/>');
final _hill = _svg('<path d="M6 52l20-30 8 10 6-6 18 26z"/>');
final _fallback = _svg('<rect x="12" y="14" width="40" height="40" rx="4"/><path d="M12 26h40M24 8v12M40 8v12"/>');

/// The logo for a festival id, or a calendar mark for any festival not listed.
String festivalLogo(String id) => _logos[id] ?? _fallback;

final Map<String, String> _logos = {
  // Hindu
  'akshaya_tritiya': _coin, 'amavasya': _newMoon, 'ambedkar_jayanti': _scales, 'bhai_dooj': _siblings,
  'bhogi': _bonfire, 'chhath': _sun, 'dattatreya_jayanti': _trimurti, 'deepavali': _diya,
  'dhanteras': _pot, 'durga_ashtami': _lion, 'ekadashi': _halfMoon, 'ganesh_chaturthi': _elephant,
  'govardhan_puja': _hill, 'gudi_padwa': _flag, 'guru_purnima': _book, 'hanuman_jayanti': _monkey,
  'holi': _splash, 'janmashtami': _flute, 'kalabhairav_jayanti': _dog, 'kanuma': _cow,
  'kartika_purnima': _fullMoon, 'karva_chauth': _crescent, 'maha_shivaratri': _trident,
  'masik_shivaratri': _waning, 'mahalaya_amavasya': _bowl, 'makar_sankranti': _sun, 'nag_panchami': _snake,
  'narasimha_jayanti': _lion, 'navaratri': _dandiya, 'pradosham': _bull, 'purnima': _fullMoon,
  'raksha_bandhan': _knot, 'ram_navami': _bow, 'ratha_saptami': _wheel, 'sankashti_chaturthi': _elephant,
  'tulsi_pujan_diwas': _tulsi, 'ugadi': _sapling, 'vaikuntha_ekadashi': _conch, 'vaisakhi': _wheat,
  'vasant_panchami': _swan, 'vijayadashami': _sword, 'lohri': _bonfire, 'thai_pongal': _pot,
  'bohag_bihu': _dhol, 'rath_yatra': _wheel, 'karthika_deepam': _lantern, 'bathukamma': _flower,
  'onam': _boat, 'varalakshmi_vratam': _lotus,
  // Islamic
  'eid_al_adha': _crescentStar, 'eid_al_fitr': _crescent, 'islamic_new_year': _star, 'ashura': _mosque,
  'laylat_al_qadr': _star, 'mawlid': _book, 'ramadan_start': _crescent,
  // Sikh, Jain, Buddhist
  'guru_nanak_jayanti': _khanda, 'mahavir_jayanti': _hand, 'buddha_purnima': _wheel, 'paryushan': _leaf,
  // Christian
  'christmas': _tree, 'easter': _egg, 'good_friday': _cross, 'ash_wednesday': _candle,
  'epiphany': _star, 'ascension': _cloud, 'pentecost': _wind,
  // National and international days
  'republic_day': _flag, 'independence_day': _fireworks, 'gandhi_jayanti': _spectacles,
  'human_rights_day': _scales, 'earth_day': _globe, 'world_environment_day': _sapling, 'world_water_day': _drop,
  'world_wetlands_day': _duck, 'world_food_day': _bowl, 'world_health_day': _stethoscope,
  'world_blood_donor_day': _drop, 'world_aids_day': _ribbon, 'world_literacy_day': _book,
  'world_population_day': _family, 'families_day': _family, 'older_persons_day': _person,
  'disability_day': _wheelchair, 'peace_day': _peace, 'un_day': _globe, 'museum_day': _museum,
  'yoga_day': _yoga, 'world_press_freedom_day': _newspaper,
  'childrens_day': _balloon, 'fathers_day': _tie, 'mens_day': _person, 'mothers_day': _flower,
  'womens_day': _female, 'teachers_day': _apple, 'new_year': _popper, 'navroz': _flower,
};
