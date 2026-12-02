import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/voice/assistant_engine.dart';
import '../../core/widgets.dart';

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
  int _percent = 0;
  String? _message;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final installed = await assistantModelInstalled();
      if (mounted) setState(() => _installed = installed);
    } catch (_) {
      if (mounted) setState(() => _installed = false);
    }
  }

  Future<void> _download() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Download the voice model?'),
        content: const Text(
          'The model is about 0.6 GB and downloads once. Use Wi-Fi, and keep about 1 GB of free storage. '
          'It runs on this phone and does not send your sentences anywhere.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Download')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      _busy = true;
      _percent = 0;
      _message = 'Downloading… a notification shows the progress and the download continues if the screen locks.';
    });
    try {
      await installAssistantModel(onProgress: (p) {
        if (mounted) setState(() => _percent = p.clamp(0, 100));
      });
      if (!mounted) return;
      setState(() {
        _busy = false;
        _installed = true;
        _message = 'Installed. The assistant now understands any sentence.';
      });
    } catch (e) {
      if (!mounted) return;
      final text = '$e';
      setState(() {
        _busy = false;
        _message = text.contains('403')
            ? 'Hugging Face refused the download. Sign in to Hugging Face with the account that made the token, open the Gemma 3 1B model page, accept its licence, then try again.'
            : 'Could not install the model: $text';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final installed = _installed == true;
    final canDownload = !kIsWeb && assistantTokenSet && !installed && !_busy;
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
          if (_message != null) ...[
            const SizedBox(height: 6),
            Text(_message!, style: TextStyle(color: c.muted, fontSize: 12, height: 1.4)),
          ],
          if (canDownload) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _download,
              icon: const Icon(Icons.download_rounded),
              label: const Text('Download model'),
            ),
          ],
          if (_busy) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(value: _percent / 100),
            const SizedBox(height: 4),
            Text('Downloaded $_percent% of about 0.6 GB', style: TextStyle(color: c.muted, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
