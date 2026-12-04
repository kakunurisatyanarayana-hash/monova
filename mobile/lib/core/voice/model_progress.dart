/// How much of the model is on the phone, and how much it should be in total (0 when not known yet).
/// Plain Dart, so the web build can use it too.
class ModelDownloadProgress {
  const ModelDownloadProgress(this.receivedBytes, this.totalBytes);

  final int receivedBytes;
  final int totalBytes;

  /// 0 to 100. Zero until the total is known.
  int get percent => totalBytes <= 0 ? 0 : (receivedBytes * 100 ~/ totalBytes).clamp(0, 100);

  bool get hasStarted => receivedBytes > 0;
}
