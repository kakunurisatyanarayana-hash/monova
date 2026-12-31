import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

class DriveBackup {
  static const scope = 'https://www.googleapis.com/auth/drive.appdata';
  static const webClientId = String.fromEnvironment(
    'MONOVA_GOOGLE_WEB_CLIENT_ID',
  );
  static const serverClientId = String.fromEnvironment(
    'MONOVA_GOOGLE_SERVER_CLIENT_ID',
  );
  static Future<void>? _init;
  static final _http = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(minutes: 2),
      sendTimeout: const Duration(minutes: 2),
    ),
  );
  static bool get supported =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;
  static bool get configured =>
      supported &&
      (kIsWeb ? webClientId.isNotEmpty : serverClientId.isNotEmpty);

  /// Sets up the Google sign-in SDK once. Shared with the optional account sign-in.
  static Future<void> ensureInitialized() => _initialize();

  static Future<void> _initialize() async {
    if (!configured) {
      throw StateError('Google Drive is not configured in this build.');
    }
    try {
      await (_init ??= GoogleSignIn.instance.initialize(
        clientId: kIsWeb ? webClientId : null,
        serverClientId: serverClientId.isEmpty ? null : serverClientId,
      ));
    } catch (_) {
      _init = null;
      rethrow;
    }
  }

  /// Only the explicit Connect button may open Google consent UI.
  static Future<void> connect() async {
    try {
      await _initialize();
      await GoogleSignIn.instance.authorizationClient.authorizeScopes([scope]);
    } catch (error) {
      // Record the SDK failure without logging credentials, tokens or account data.
      final code = switch (error) {
        GoogleSignInException e => e.code.name,
        PlatformException e => e.code,
        _ => error.runtimeType.toString(),
      };
      final description = switch (error) {
        GoogleSignInException e => e.description ?? '',
        PlatformException e => e.message ?? '',
        _ => '',
      };
      debugPrint('MONOVA Drive connect failed [$code]: $description');
      rethrow;
    }
  }

  static Future<Options> _authorization({ResponseType? responseType}) async {
    await _initialize();
    final auth = await GoogleSignIn.instance.authorizationClient
        .authorizationForScopes([scope]);
    if (auth == null) {
      throw StateError('Reconnect Google Drive in Backup settings.');
    }
    return Options(
      headers: {'Authorization': 'Bearer ${auth.accessToken}'},
      responseType: responseType,
    );
  }

  static Future<void> upload(String encrypted, String name) async {
    if (!encrypted.startsWith('MONOVA-BACKUP-1:')) {
      throw ArgumentError('Only encrypted backups can be uploaded.');
    }
    final boundary = 'monova-${DateTime.now().microsecondsSinceEpoch}';
    final body =
        '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${jsonEncode({
          'name': name,
          'parents': ['appDataFolder'],
          'appProperties': {'kind': 'monova-encrypted-backup'},
        })}\r\n--$boundary\r\nContent-Type: application/octet-stream\r\n\r\n$encrypted\r\n--$boundary--\r\n';
    final options = await _authorization();
    options.contentType = 'multipart/related; boundary=$boundary';
    final response = await _http.post<Map<String, dynamic>>(
      'https://www.googleapis.com/upload/drive/v3/files',
      queryParameters: {'uploadType': 'multipart', 'fields': 'id'},
      data: body,
      options: options,
    );
    if (response.data?['id'] is! String) {
      throw StateError('Google Drive did not confirm the backup.');
    }
  }

  static Future<List<Map<String, dynamic>>> list() async {
    final options = await _authorization();
    return loadDriveBackupPages((pageToken) async {
      final response = await _http.get<Map<String, dynamic>>(
        'https://www.googleapis.com/drive/v3/files',
        queryParameters: {
          'spaces': 'appDataFolder',
          'q': "trashed = false and appProperties has { key='kind' and value='monova-encrypted-backup' }",
          'fields': 'nextPageToken,files(id,name,createdTime)',
          'orderBy': 'createdTime desc',
          'pageSize': 100,
          'pageToken': ?pageToken,
        },
        options: options,
      );
      if (response.data == null) {
        throw const FormatException('Missing Drive backup list.');
      }
      return response.data!;
    });
  }

  static Future<String> download(String id) async {
    final response = await _http.get<String>(
      'https://www.googleapis.com/drive/v3/files/${Uri.encodeComponent(id)}',
      queryParameters: {'alt': 'media'},
      options: await _authorization(responseType: ResponseType.plain),
    );
    final text = response.data ?? '';
    if (!text.startsWith('MONOVA-BACKUP-1:')) {
      throw const FormatException('Invalid backup file.');
    }
    return text;
  }
}

/// Follow Drive pagination so older recovery points remain selectable.
/// Fail the listing on a bad page instead of presenting a misleading empty list.
Future<List<Map<String, dynamic>>> loadDriveBackupPages(
  Future<Map<String, dynamic>> Function(String? pageToken) fetch,
) async {
  final files = <String, Map<String, dynamic>>{};
  final tokens = <String>{};
  String? token;
  do {
    final page = await fetch(token);
    for (final row in (page['files'] as List? ?? const [])) {
      final file = Map<String, dynamic>.from(row as Map);
      final id = file['id'];
      if (id is! String || id.isEmpty || file['name'] is! String) {
        throw const FormatException('Invalid Drive backup entry.');
      }
      files[id] = file;
    }
    token = page['nextPageToken'] as String?;
    if (token != null && token.isEmpty) token = null;
    if (token != null && !tokens.add(token)) {
      throw const FormatException('Repeated Drive backup page.');
    }
  } while (token != null);
  return files.values.toList();
}
