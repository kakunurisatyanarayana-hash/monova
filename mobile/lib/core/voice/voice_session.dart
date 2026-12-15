/// A session publishes at most one final result/error. Late plugin callbacks
/// must never replace a newer transcript or a user's edits.
class VoiceTranscriptSession {
  VoiceTranscriptSession({required this.onText, required this.onError});
  final void Function(String, bool) onText;
  final void Function(String) onError;
  String _last = '';
  bool _closed = false;
  void result(String text, bool finalResult) {
    if (_closed) return;
    _last = text;
    if (finalResult) _closed = true;
    onText(text, finalResult);
  }

  void finish() => result(_last, true);
  void fail(String message) {
    if (_closed) return;
    _closed = true;
    onError(message);
  }

  void cancel() => _closed = true;
}
