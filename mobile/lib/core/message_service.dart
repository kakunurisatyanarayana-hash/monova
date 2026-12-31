import 'package:dio/dio.dart';

import 'app_events.dart';
import 'test_backend.dart';

/// Messages for every transaction, by email, SMS or WhatsApp.
/// Only the channel and a template name leave the phone. The message text is built on the phone and is never sent to the server.
/// In test builds the test server records the message with its test sender. Nothing is really sent.
enum MessageChannel { email, sms, whatsapp }

/// Template names: short, lower-case, dotted. For example rent.reminder or split.shared.
final _template = RegExp(r'^[a-z][a-z0-9._-]{1,39}$');

class MessageService {
  MessageService._();

  static final _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );

  /// Records one message. Returns a short message for the screen.
  static Future<String> send(
    MessageChannel channel,
    String template, {
    String? target,
  }) async {
    if (!_template.hasMatch(template)) {
      return 'That message template name is not valid.';
    }
    if (!testBackendEnabled) {
      await AppEvents.add('message.requested', {
        'module': 'messages',
        'kind': channel.name,
        'status': template,
      });
      return 'Saved on this phone. It will be recorded when the test server is connected.';
    }
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '$testBackendUrl/messages',
        data: {
          'channel': channel.name,
          'template': template,
          if (target != null && target.trim().isNotEmpty)
            'target': target.trim(),
        },
        options: Options(headers: {'x-test-token': testBackendToken}),
      );
      // Show what the server really did (sent, or the reason it was refused), not a fixed line.
      final status = r.data?['status']?.toString() ?? 'no status returned';
      return '${channel.name}: $status';
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      return code == 401
          ? 'The test token was refused. Check the build settings.'
          : 'Could not record the message (${e.message ?? e.type.name}). It will be sent next time.';
    }
  }
}
