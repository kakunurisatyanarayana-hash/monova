import 'package:dio/dio.dart';

/// The phone could not reach the server (no network, timeout, server asleep). The queue is kept and sent later.
class SyncOffline implements Exception {
  const SyncOffline(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The server answered with an error (not a conflict; those come back as results). Retry later.
class SyncServerError implements Exception {
  const SyncServerError(this.status, this.message);
  final int status;
  final String message;
  @override
  String toString() => 'Server error $status: $message';
}

/// How the sync client talks to the server. Tests use a fake; the app uses [DioSyncTransport].
abstract class SyncTransport {
  Future<Map<String, dynamic>> postJson(String path, Map<String, dynamic> body);
  Future<Map<String, dynamic>> getJson(String path, Map<String, String> query);
}

/// Real transport over HTTPS. Sends the signed-in owner's Firebase token as a bearer token.
/// [devOwner] is for development builds only: the server accepts it only when it runs in Development mode.
class DioSyncTransport implements SyncTransport {
  DioSyncTransport({
    required String baseUrl,
    this.tokenProvider,
    this.devOwner,
    Dio? dio,
  }) : _dio = dio ?? Dio(BaseOptions(baseUrl: baseUrl, connectTimeout: const Duration(seconds: 15), receiveTimeout: const Duration(seconds: 30)));

  final Future<String?> Function()? tokenProvider;
  final String? devOwner;
  final Dio _dio;

  Future<Options> _options() async {
    final headers = <String, String>{};
    final token = await tokenProvider?.call();
    if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
    if (devOwner != null && devOwner!.isNotEmpty) headers['X-Dev-Owner'] = devOwner!;
    return Options(headers: headers);
  }

  @override
  Future<Map<String, dynamic>> postJson(String path, Map<String, dynamic> body) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(path, data: body, options: await _options());
      return response.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<Map<String, dynamic>> getJson(String path, Map<String, String> query) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(path, queryParameters: query, options: await _options());
      return response.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _translate(e);
    }
  }

  Object _translate(DioException e) {
    final status = e.response?.statusCode;
    if (status == null) return SyncOffline('No connection to the server. Changes stay on this phone until it is back.');
    final body = e.response?.data;
    final message = body is Map && body['error'] is String ? body['error'] as String : 'The server could not finish the request.';
    return SyncServerError(status, message);
  }
}
