import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/agri/farm_store_json.dart';
import '../../core/i18n.dart';
import '../../core/property_store.dart';
import '../../core/voice/assistant_engine.dart';
import '../../core/voice/assistant_model.dart';
import '../../core/voice/llm_command.dart';
import '../../core/voice/voice_actions.dart';
import '../../core/voice/voice_input.dart';
import '../../core/voice/voice_speak.dart';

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
  const VoiceSheet({
    super.key,
    required this.input,
    this.farm,
    this.today,
    this.model = const NoAssistantModel(),
    this.speaker,
  });

  final VoiceInput input;

  /// The language model that reads sentences, when one is attached. The rules are used otherwise.
  final AssistantModel model;

  /// Reads answers aloud. Injected in tests; null means the device's text-to-speech.
  final VoiceSpeaker? speaker;

  /// Injected in tests. Null means the saved data on this phone.
  final FarmStore? farm;
  final DateTime? today;

  @override
  State<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<VoiceSheet> {
  static const _languageNames = {
    'as': 'Assamese', 'bn': 'Bengali', 'en': 'English', 'fr': 'French',
    'de': 'German', 'gu': 'Gujarati', 'hi': 'Hindi', 'kn': 'Kannada',
    'ml': 'Malayalam', 'mr': 'Marathi', 'or': 'Odia', 'pa': 'Punjabi',
    'es': 'Spanish', 'ta': 'Tamil', 'te': 'Telugu', 'ur': 'Urdu',
  };

  final _text = TextEditingController();
  List<String> _languages = ['en-IN', 'hi-IN', 'te-IN'];

  /// The recognition language follows the app language (English, Hindi or Telugu), and the user can change it.
  String _language = speechLocaleFor(currentLang.code);
  bool _loadingLanguages = false;
  bool _listening = false;
  bool _busy = false;
  String? _notice;
  String? _saved;
  VoicePlan? _plan;

  late final VoiceSpeaker _speaker = widget.speaker ?? VoiceSpeaker();
  bool _readAloud = VoiceSpeaker.enabled;

  /// Speaks [text] when read-aloud is on. The answer and the confirmation use this.
  void _say(String text) {
    if (_readAloud) _speaker.speak(text, langCode: currentLang.code);
  }

  Future<void> _toggleReadAloud() async {
    final on = !_readAloud;
    setState(() => _readAloud = on);
    await VoiceSpeaker.setEnabled(on);
    if (!on) await _speaker.stop();
  }

  String _languageLabel(String id) {
    final parts = id.replaceAll('_', '-').split('-');
    final name = _languageNames[parts.first];
    return name == null ? id : '$name ($id)';
  }

  @override
  void initState() {
    super.initState();
    if (!widget.input.supported) {
      _notice = kIsWeb
          ? 'Microphone is not available in this browser. Type your entry instead.'
          : 'Speech is not available on this device. Type your entry instead.';
    }
    VoiceSpeaker.loadPreference().then((_) {
      if (mounted) setState(() => _readAloud = VoiceSpeaker.enabled);
    });
  }

  Future<void> _loadLanguages() async {
    setState(() => _loadingLanguages = true);
    List<String> locales;
    try {
      locales = await widget.input.locales();
    } catch (_) {
      locales = [];
    }
    if (!mounted) return;
    setState(() {
      _loadingLanguages = false;
      if (locales.isEmpty) {
        _notice = 'No speech languages are available. You can type instead.';
        return;
      }
      _languages = locales.toSet().toList()..sort((a, b) => _languageLabel(a).compareTo(_languageLabel(b)));
      // Keep the chosen language when the device has it; otherwise use the app language, then en-IN.
      _language = pickSpeechLocale(_languages, _language) ?? _language;
      _notice = null;
    });
  }

  @override
  void dispose() {
    _text.dispose();
    widget.input.stop();
    _speaker.stop();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await widget.input.stop();
      if (!mounted) return;
      setState(() => _listening = false);
      return;
    }
    // Clear the last sentence, answer and confirmation, so the new speech is not mixed with old text.
    _text.clear();
    setState(() {
      _listening = true;
      _notice = 'Listening… speak now, then tap the mic again to stop.';
      _plan = null;
      _saved = null;
    });
    await widget.input.listen(
      localeId: _language,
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
      _saved = null;
    });
    try {
      final router = GoRouter.maybeOf(context);
      final navigator = Navigator.of(context);
      final farm = widget.farm ?? FarmStore();
      final today = widget.today ?? DateTime.now();
      final book = (await PropertyStore.loadWithRetention(today)).$1;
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
      if (plan.answer != null) _say(plan.answer!);
    } catch (_) {
      // A failed read must not leave the sheet stuck on "busy" with no message.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _notice = 'Could not check that entry. Try again.';
      });
    }
  }

  Future<void> _confirm() async {
    final plan = _plan;
    final commit = plan?.commit;
    if (commit == null || _busy) return;
    setState(() => _busy = true);
    String? problem;
    try {
      problem = await commit();
    } catch (_) {
      problem = 'Could not save this entry. Nothing was changed. Try again.';
    }
    if (!mounted) return;
    if (problem != null) {
      setState(() {
        _busy = false;
        _notice = problem;
      });
      return;
    }
    // Stay on the sheet and confirm what was saved, so the user sees it did save.
    final confirmation = plan?.savedText ?? 'Saved.';
    setState(() {
      _busy = false;
      _plan = null;
      _text.clear();
      _saved = confirmation;
    });
    _say(confirmation);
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
            Row(
              children: [
                Expanded(child: Text('Speak or type', style: Theme.of(context).textTheme.titleLarge)),
                IconButton(
                  tooltip: 'Read answers aloud',
                  isSelected: _readAloud,
                  onPressed: _toggleReadAloud,
                  icon: Icon(_readAloud ? Icons.volume_up : Icons.volume_off),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (widget.input.supported) ...[
              DropdownButtonFormField<String>(
                key: ValueKey(_language),
                initialValue: _language,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Speech language'),
                items: [for (final id in _languages) DropdownMenuItem(value: id, child: Text(_languageLabel(id)))],
                onChanged: _listening || _loadingLanguages ? null : (id) {
                  if (id != null) setState(() => _language = id);
                },
              ),
              TextButton(onPressed: _listening || _loadingLanguages ? null : _loadLanguages, child: const Text('Load device languages')),
            ],
            if (widget.input.supported) ...[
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
            ],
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
            if (_saved != null) ...[
              const SizedBox(height: 12),
              Text(_saved!, key: const ValueKey('voice-saved'), style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done')),
            ],
            if (plan != null) ...[
              const SizedBox(height: 16),
              _PlanView(
                plan: plan,
                busy: _busy,
                onConfirm: _confirm,
                onEdit: () => setState(() => _plan = null),
                onReadAgain: () => _speaker.speak(plan.answer ?? '', langCode: currentLang.code),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlanView extends StatelessWidget {
  const _PlanView({
    required this.plan,
    required this.busy,
    required this.onConfirm,
    required this.onEdit,
    required this.onReadAgain,
  });

  final VoicePlan plan;
  final bool busy;
  final VoidCallback onConfirm;
  final VoidCallback onEdit;
  final VoidCallback onReadAgain;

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
      return Row(
        children: [
          Expanded(child: Text(plan.answer!)),
          TextButton(onPressed: onReadAgain, child: const Text('Read again')),
        ],
      );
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
