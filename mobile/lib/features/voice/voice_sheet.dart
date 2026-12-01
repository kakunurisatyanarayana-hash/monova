import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/agri/farm_store_json.dart';
import '../../core/property_store.dart';
import '../../core/voice/assistant_engine.dart';
import '../../core/voice/assistant_model.dart';
import '../../core/voice/llm_command.dart';
import '../../core/voice/voice_actions.dart';
import '../../core/voice/voice_input.dart';
import '../../core/voice/voice_parser.dart';

/// Opens the assistant from any screen. One microphone button, a text box as the fallback, then a preview.
/// Nothing is saved until the user presses Confirm on the preview.
Future<void> showVoiceSheet(BuildContext context, {VoiceInput? input}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // The on-device model reads the sentence when it is installed. Otherwise the rules are used.
    builder: (_) => VoiceSheet(
      input: input ?? DeviceVoiceInput(),
      model: LocalLlmAssistant(const EdgeGemmaLlm()),
    ),
  );
}

class VoiceSheet extends StatefulWidget {
  const VoiceSheet({super.key, required this.input, this.farm, this.today, this.model = const NoAssistantModel()});

  final VoiceInput input;

  /// The language model that reads sentences, when one is attached. The rules are used otherwise.
  final AssistantModel model;

  /// Injected in tests. Null means the saved data on this phone.
  final FarmStore? farm;
  final DateTime? today;

  @override
  State<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<VoiceSheet> {
  static const _languages = {'Telugu': 'te-IN', 'Hindi': 'hi-IN', 'English': 'en-IN'};

  final _text = TextEditingController();
  String _language = 'English';
  bool _listening = false;
  bool _busy = false;
  String? _notice;
  VoicePlan? _plan;

  @override
  void dispose() {
    _text.dispose();
    widget.input.stop();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await widget.input.stop();
      setState(() => _listening = false);
      return;
    }
    setState(() {
      _listening = true;
      _notice = 'Listening… speak now, then tap the mic again to stop.';
      _plan = null;
    });
    await widget.input.listen(
      localeId: _languages[_language]!,
      onText: (words, done) {
        if (!mounted) return;
        setState(() {
          _text.text = words;
          _text.selection = TextSelection.collapsed(offset: words.length);
          if (done) _listening = false;
        });
      },
      onError: (message) {
        if (!mounted) return;
        setState(() {
          _listening = false;
          _notice = message;
        });
      },
    );
  }

  Future<void> _check() async {
    final said = _text.text.trim();
    if (said.isEmpty) {
      setState(() => _notice = 'Say or type the entry first.');
      return;
    }
    setState(() {
      _busy = true;
      _notice = null;
    });
    final router = GoRouter.maybeOf(context);
    final navigator = Navigator.of(context);
    final farm = widget.farm ?? FarmStore();
    final book = (await PropertyStore.loadWithRetention(widget.today ?? DateTime.now())).$1;
    final today = widget.today ?? DateTime.now();
    final command = await understandVoice(said, today: today, model: widget.model);
    final plan = await planVoice(command, farm: farm, book: book, today: today);
    if (!mounted) return;
    if (plan.route != null) {
      // Opening a screen saves nothing: close the sheet and go there.
      navigator.pop();
      router?.push(plan.route!);
      return;
    }
    setState(() {
      _busy = false;
      _plan = plan;
    });
  }

  Future<void> _confirm() async {
    final commit = _plan?.commit;
    if (commit == null || _busy) return;
    setState(() => _busy = true);
    final problem = await commit();
    if (!mounted) return;
    if (problem != null) {
      setState(() {
        _busy = false;
        _notice = problem;
      });
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Saved.')));
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Speak or type', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final lang in _languages.keys)
                  ChoiceChip(
                    label: Text(lang),
                    selected: _language == lang,
                    onSelected: _listening ? null : (_) => setState(() => _language = lang),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: Column(
                children: [
                  IconButton.filled(
                    iconSize: 40,
                    tooltip: _listening ? 'Stop listening' : 'Speak',
                    style: IconButton.styleFrom(
                      backgroundColor: _listening ? Theme.of(context).colorScheme.error : null,
                      minimumSize: const Size(72, 72),
                    ),
                    onPressed: _toggleMic,
                    icon: Icon(_listening ? Icons.stop : Icons.mic),
                  ),
                  Text(_listening ? 'Listening…' : 'Tap the mic to speak'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _text,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'What you said (edit if needed)',
                hintText: 'e.g. Ravi customer ki today 50 bags add cheyyi',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _plan = null),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _busy ? null : _check, child: const Text('Check')),
            if (_notice != null) ...[
              const SizedBox(height: 12),
              Text(_notice!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            if (plan != null) ...[
              const SizedBox(height: 16),
              _PlanView(plan: plan, busy: _busy, onConfirm: _confirm, onEdit: () => setState(() => _plan = null)),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlanView extends StatelessWidget {
  const _PlanView({required this.plan, required this.busy, required this.onConfirm, required this.onEdit});

  final VoicePlan plan;
  final bool busy;
  final VoidCallback onConfirm;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    if (plan.problem != null) {
      return Text(plan.problem!, style: TextStyle(color: Theme.of(context).colorScheme.error));
    }
    if (plan.followUps.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('I need a little more:', style: TextStyle(fontWeight: FontWeight.bold)),
          for (final q in plan.followUps) Text('• $q'),
          const SizedBox(height: 8),
          const Text('Add the answer to the text box above, then tap Check.'),
        ],
      );
    }
    if (plan.answer != null) {
      return Text(plan.answer!);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Please check before saving:', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        for (final line in plan.preview) Text(line),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: OutlinedButton(onPressed: busy ? null : onEdit, child: const Text('Edit'))),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(onPressed: busy || !plan.canConfirm ? null : onConfirm, child: const Text('Confirm')),
            ),
          ],
        ),
      ],
    );
  }
}
