import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'cloud.dart';

/// True once Firebase has started. Cloud starts in the background, so providers that depend on it watch this
/// and rebuild when it changes, instead of keeping the offline value they read when the app first opened.
class CloudStatus extends Notifier<bool> {
  @override
  bool build() => false;

  void markReady(bool ready) => state = ready;
}

final cloudStatusProvider = NotifierProvider<CloudStatus, bool>(CloudStatus.new);
