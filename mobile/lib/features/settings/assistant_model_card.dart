import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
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
        title: Text(tr('asst_confirm_title')),
        content: Text(
          tr('asst_confirm_body'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('asst_not_now'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('asst_download'))),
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
      _message = tr('asst_downloading');
    });
    try {
      await downloader.run(onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      });
      if (!mounted) return;
      if (downloader.wasCancelled) {
        _stopped(tr('asst_stopped'));
        return;
      }
      await _setStarted(false);
      setState(() {
        _busy = false;
        _installed = true;
        _message = tr('asst_installed');
      });
    } catch (e) {
      if (!mounted) return;
      if (downloader.wasCancelled) {
        _stopped(tr('asst_stopped'));
        return;
      }
      final text = '$e';
      // The partial file is kept, so Continue resumes it. Only a finished download clears the flag.
      _stopped(text.contains('403')
          ? tr('asst_hf_refused')
          : trf('asst_stopped_err', {'text': text}));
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
              Expanded(child: Text(tr('asst_model_title'), style: const TextStyle(fontWeight: FontWeight.w700))),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            installed
                ? tr('asst_installed_here')
                : tr('asst_not_installed'),
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
          ),
          if (!assistantTokenSet && !installed) ...[
            const SizedBox(height: 6),
            Text(
              tr('asst_no_token'),
              style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
            ),
          ],
          if (_pending && !_busy && !installed) ...[
            const SizedBox(height: 6),
            Text(
              tr('asst_pending'),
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
              label: Text(_pending ? tr('asst_continue_dl') : tr('asst_download_model')),
            ),
          ],
          if (showProgress) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(value: _progress.totalBytes > 0 ? _progress.receivedBytes / _progress.totalBytes : null),
            const SizedBox(height: 4),
            Text(
              _progress.totalBytes > 0
                  ? trf('asst_progress', {'got': _mb(_progress.receivedBytes), 'total': _mb(_progress.totalBytes), 'pct': _progress.percent})
                  : trf('asst_progress_only', {'got': _mb(_progress.receivedBytes)}),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ],
          if (_busy) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: _stop, child: Text(tr('asst_stop'))),
            ),
          ],
        ],
      ),
    );
  }
}
