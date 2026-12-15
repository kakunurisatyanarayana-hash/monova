import 'package:flutter/foundation.dart';

/// Never log transcripts, model replies, names, amounts, tokens or exception text.
void voiceFailure(String stage, Object error) {
  debugPrint('Voice: $stage failed (${error.runtimeType}).');
}
