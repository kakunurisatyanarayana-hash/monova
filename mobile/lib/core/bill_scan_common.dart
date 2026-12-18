/// A problem reading a bill photo, with a message the user can act on.
class BillScanException implements Exception {
  const BillScanException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Closing the picker is a user choice. Keep any draft and scan suggestions.
class PhotoSelectionCancelled extends BillScanException {
  const PhotoSelectionCancelled() : super('No photo was chosen.');
}
