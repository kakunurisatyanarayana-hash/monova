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
};
