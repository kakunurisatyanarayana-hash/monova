import 'photo_types.dart';

class RecognizedPhoto {
  const RecognizedPhoto(this.photo, this.text, this.sourceLines);
  final PickedPhoto photo;
  final String text;
  final List<String> sourceLines;
}
