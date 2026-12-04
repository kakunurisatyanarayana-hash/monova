import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/local_store.dart';
import '../../core/theme.dart';
import '../../core/voice/assistant_engine.dart';
import '../../core/widgets.dart';

/// Remembers that a download was started and has not finished, so reopening the app offers to continue it.
const _downloadStartedKey = 'monova.assistant_model_download_started';

/// Settings card for the on-device voice assistant model: shows whether it is installed, and downloads it on request.
/// Nothing is downloaded without the user confirming the size first.
class AssistantModelCard extends StatefulWidget {
  const AssistantModelCard({super.key});

  @override
  State<AssistantModelCard> createState() => _AssistantModelCardState();
}

class _AssistantModelCardState extends State<AssistantModelCard> {
  bool? _installed;
  bool _busy = false;
  bool _pending = false;
  ModelDownloadProgress _progress = const ModelDownloadProgress(0, 0);
  ModelDownloader? _downloader;
  String? _message;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final installed = await assistantModelInstalled();
      final store = await LocalStore.open();
      final saved = await savedModelDownloadProgress();
      if (mounted) {
        setState(() {
          _installed = installed;
          _progress = saved;
          _pending = !installed && (store.readFlag(_downloadStartedKey) ?? false);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _installed = false);
    }
  }

  Future<void> _setStarted(bool started) async {
    final store = await LocalStore.open();
    await store.writeFlag(_downloadStartedKey, started);
  }

  Future<void> _confirmDownload() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Download the voice model?'),
        content: const Text(
          'The model is about 0.6 GB and downloads once. Use Wi-Fi, and keep about 1 GB of free storage. '
          'It runs on this phone and does not send your sentences anywhere. Keep the app open until it finishes.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Download')),
        ],
      ),
    );
    if (ok != true) return;
    await _startInstall();
  }

  /// Starts the download, or continues a partial one. Progress comes from the bytes actually written to the phone.
  Future<void> _startInstall() async {
    await _setStarted(true);
    final downloader = ModelDownloader();
    _downloader = downloader;
    setState(() {
      _busy = true;
      _pending = false;
      _message = 'Downloading. Keep the app open on Wi-Fi until it finishes.';
    });
    try {
      await downloader.run(onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      });
      if (!mounted) return;
      if (downloader.wasCancelled) {
        _stopped('Download stopped. Tap Continue to resume it.');
        return;
      }
      await _setStarted(false);
      setState(() {
        _busy = false;
        _installed = true;
        _message = 'Installed. The assistant now understands any sentence.';
      });
    } catch (e) {
      if (!mounted) return;
      if (downloader.wasCancelled) {
        _stopped('Download stopped. Tap Continue to resume it.');
        return;
      }
      final text = '$e';
      // The partial file is kept, so Continue resumes it. Only a finished download clears the flag.
      _stopped(text.contains('403')
          ? 'Hugging Face refused the download. Sign in to Hugging Face with the account that made the token, open the Gemma 3 1B model page, accept its licence, then try again.'
          : 'The download stopped ($text). Tap Continue to resume it.');
    }
  }

  void _stopped(String message) {
    setState(() {
      _busy = false;
      _pending = true;
      _message = message;
    });
  }

  void _stop() => _downloader?.cancel();

  static String _mb(int bytes) => '${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB';

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final installed = _installed == true;
    final canDownload = !kIsWeb && assistantTokenSet && !installed && !_busy;
    final showProgress = (_busy || _pending) && _progress.hasStarted && !installed;
    return MonovaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.record_voice_over_rounded, color: c.accentStart),
              const SizedBox(width: 12),
              const Expanded(child: Text('Voice assistant model', style: TextStyle(fontWeight: FontWeight.w700))),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            installed
                ? 'Installed on this phone.'
                : 'Not installed. The assistant uses its built-in rules until the model is downloaded.',
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
          ),
          if (!assistantTokenSet && !installed) ...[
            const SizedBox(height: 6),
            Text(
              'This build has no Hugging Face token, so the model cannot be downloaded.',
              style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
            ),
          ],
          if (_pending && !_busy && !installed) ...[
            const SizedBox(height: 6),
            Text(
              'A download was started earlier and did not finish. Tap Continue to resume it.',
              style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: 6),
            Text(_message!, style: TextStyle(color: c.muted, fontSize: 12, height: 1.4)),
          ],
          if (canDownload) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _pending ? _startInstall : _confirmDownload,
              icon: const Icon(Icons.download_rounded),
              label: Text(_pending ? 'Continue download' : 'Download model'),
            ),
          ],
          if (showProgress) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(value: _progress.totalBytes > 0 ? _progress.receivedBytes / _progress.totalBytes : null),
            const SizedBox(height: 4),
            Text(
              _progress.totalBytes > 0
                  ? 'Downloaded ${_mb(_progress.receivedBytes)} of ${_mb(_progress.totalBytes)} (${_progress.percent}%)'
                  : 'Downloaded ${_mb(_progress.receivedBytes)}',
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ],
          if (_busy) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: _stop, child: const Text('Stop download')),
            ),
          ],
        ],
      ),
    );
  }
}
