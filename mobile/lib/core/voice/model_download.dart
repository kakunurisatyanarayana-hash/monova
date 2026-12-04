import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'edge_llm.dart';


export 'model_progress.dart';

const _totalKey = 'monova.assistant_model_total_bytes';

/// The HTTP Range header that continues from [partBytes] bytes already on disk, or null to start from zero.
String? rangeHeaderFor(int partBytes) => partBytes > 0 ? 'bytes=$partBytes-' : null;

/// A 206 reply keeps the partial file. A 200 reply sends the whole file again, so the partial file must be replaced.
bool keepsPartialFor(int statusCode) => statusCode == HttpStatus.partialContent;

Future<Directory> _modelDir() async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory('${docs.path}/assistant-model');
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

Future<File> _partFile() async => File('${(await _modelDir()).path}/$assistantModelFile.part');

Future<File> _finalFile() async => File('${(await _modelDir()).path}/$assistantModelFile');

/// The progress saved on this phone. It survives the app closing, so the screen can show it on reopen.
Future<ModelDownloadProgress> savedModelDownloadProgress() async {
  final part = await _partFile();
  final received = await part.exists() ? await part.length() : 0;
  final prefs = await SharedPreferences.getInstance();
  return ModelDownloadProgress(received, prefs.getInt(_totalKey) ?? 0);
}

/// Downloads the model into a partial file and continues it when run again. When the file is complete, it is
/// registered with the on-device engine. Progress is reported as bytes arrive.
///
/// Downloads run while the app is open. Android may pause them when the app goes to the background, and the
/// partial file keeps what was received, so the next run continues from there.
class ModelDownloader {
  HttpClient? _client;
  bool _cancelled = false;

  bool get wasCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
    _client?.close(force: true);
  }

  Future<void> run({required void Function(ModelDownloadProgress) onProgress}) async {
    _cancelled = false;
    final part = await _partFile();
    var offset = await part.exists() ? await part.length() : 0;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
    _client = client;
    try {
      final request = await client.getUrl(Uri.parse(assistantModelUrl));
      final token = assistantHuggingFaceToken;
      if (token.isNotEmpty) request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      final range = rangeHeaderFor(offset);
      if (range != null) request.headers.set(HttpHeaders.rangeHeader, range);

      final response = await request.close();
      if (response.statusCode != HttpStatus.ok && response.statusCode != HttpStatus.partialContent) {
        await response.drain<void>();
        throw HttpException('HTTP ${response.statusCode}');
      }
      if (!keepsPartialFor(response.statusCode)) {
        offset = 0;
        if (await part.exists()) await part.delete();
      }
      final total = offset + (response.contentLength > 0 ? response.contentLength : 0);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_totalKey, total);

      var received = offset;
      final sink = part.openWrite(mode: FileMode.append);
      try {
        onProgress(ModelDownloadProgress(received, total));
        await for (final chunk in response) {
          if (_cancelled) break;
          sink.add(chunk);
          received += chunk.length;
          onProgress(ModelDownloadProgress(received, total));
        }
      } finally {
        await sink.close();
      }
      if (_cancelled) return;
      if (total > 0 && received < total) {
        throw const HttpException('the download stopped before the end');
      }

      final finalFile = await _finalFile();
      if (await finalFile.exists()) await finalFile.delete();
      await part.rename(finalFile.path);
      await installAssistantModelFromFile(finalFile.path);
      await prefs.remove(_totalKey);
    } finally {
      _client = null;
      client.close(force: true);
    }
  }
}
