/// Festival photos bundled with the app (assets/festival_photos). Each photo is from Wikimedia Commons, used unchanged,
/// with the author and licence shown on screen as the licence requires. Full credits are in assets/festival_photos/CREDITS.md.
class FestivalPhoto {
  const FestivalPhoto({required this.asset, required this.author, required this.license});

  final String asset;
  final String author;
  final String license;

  String get credit => 'Photo: $author · $license (Wikimedia Commons)';
}

const festivalPhotos = <String, FestivalPhoto>{
  'deepavali': FestivalPhoto(
    asset: 'assets/festival_photos/deepavali.jpg',
    author: 'Subharnab Majumdar',
    license: 'CC BY 2.0',
  ),
  'ganesh_chaturthi': FestivalPhoto(
    asset: 'assets/festival_photos/ganesh_chaturthi.jpg',
    author: 'Shyjucherian98',
    license: 'CC BY-SA 4.0',
  ),
  'navaratri': FestivalPhoto(
    asset: 'assets/festival_photos/navaratri.jpg',
    author: 'Augustus Binu',
    license: 'CC BY-SA 3.0',
  ),
  'makar_sankranti': FestivalPhoto(
    asset: 'assets/festival_photos/makar_sankranti.jpg',
    author: 'Kaushik Patel',
    license: 'CC BY 2.0',
  ),
  'janmashtami': FestivalPhoto(
    asset: 'assets/festival_photos/janmashtami.jpg',
    author: 'Pratap Public School',
    license: 'CC BY-SA 4.0',
  ),
  'maha_shivaratri': FestivalPhoto(
    asset: 'assets/festival_photos/maha_shivaratri.jpg',
    author: 'Suvan Singh',
    license: 'CC BY-SA 4.0',
  ),
  'raksha_bandhan': FestivalPhoto(
    asset: 'assets/festival_photos/raksha_bandhan.jpg',
    author: 'Saroj Kumar Behera',
    license: 'CC BY-SA 4.0',
  ),
  'ram_navami': FestivalPhoto(
    asset: 'assets/festival_photos/ram_navami.jpg',
    author: 'Phanidharvaranasi',
    license: 'CC BY-SA 4.0',
  ),
  'hanuman_jayanti': FestivalPhoto(
    asset: 'assets/festival_photos/hanuman_jayanti.jpg',
    author: 'Rajesh Dhungana',
    license: 'CC BY-SA 4.0',
  ),
  'vaikuntha_ekadashi': FestivalPhoto(
    asset: 'assets/festival_photos/vaikuntha_ekadashi.jpg',
    author: 'Nikhilb239',
    license: 'CC BY-SA 4.0',
  ),
  'vasant_panchami': FestivalPhoto(
    asset: 'assets/festival_photos/vasant_panchami.jpg',
    author: 'Koushikroy39',
    license: 'CC BY-SA 4.0',
  ),
  'ratha_saptami': FestivalPhoto(
    asset: 'assets/festival_photos/ratha_saptami.jpg',
    author: 'Jayantanth',
    license: 'CC BY 3.0',
  ),
  'narasimha_jayanti': FestivalPhoto(
    asset: 'assets/festival_photos/narasimha_jayanti.jpg',
    author: 'Gpkp',
    license: 'CC BY-SA 4.0',
  ),
  'kalabhairav_jayanti': FestivalPhoto(
    asset: 'assets/festival_photos/kalabhairav_jayanti.jpg',
    author: 'Rabin Tuladhar',
    license: 'CC BY-SA 4.0',
  ),
  'dattatreya_jayanti': FestivalPhoto(
    asset: 'assets/festival_photos/dattatreya_jayanti.jpg',
    author: 'Rajesh Dhungana',
    license: 'CC BY-SA 4.0',
  ),
  'akshaya_tritiya': FestivalPhoto(
    asset: 'assets/festival_photos/akshaya_tritiya.jpg',
    author: 'Marajozkee',
    license: 'CC BY 4.0',
  ),
};
