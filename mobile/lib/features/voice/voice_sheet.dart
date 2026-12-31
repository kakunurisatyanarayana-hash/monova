import '../../core/voice/record_search.dart';
import 'dart:async';

import '../../core/voice/voice_diagnostics.dart';
import '../../core/voice/voice_parser.dart';
import '../../core/voice/local_commands.dart';
import '../../core/voice/online_voice_labels.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/agri/farm_store_json.dart';
import '../../core/i18n.dart';
import '../../core/i18n_voice.dart';
import '../../core/local_store.dart';
import '../../core/property_store.dart';
import '../../core/credit_ledger.dart';
import '../../core/voice/assistant_engine.dart';
import '../../core/voice/assistant_model.dart';
import '../../core/voice/llm_command.dart';
import '../../core/voice/voice_actions.dart';
import '../../core/voice/voice_input.dart';
import '../../core/voice/voice_speak.dart';
import '../../core/voice/voice_confirmation.dart';
import '../../core/voice/voice_script.dart';
import '../../core/cloud.dart';
import '../../services/voice_action_service.dart' as gemini;
import '../../services/app_action_registry.dart';

/// Opens the assistant from any screen. One microphone button, a text box as the fallback, then a preview.
/// Nothing is saved until the user presses Confirm on the preview.
Future<void> showVoiceSheet(BuildContext context, {VoiceInput? input}) {
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // The on-device model reads the sentence when it is installed. Otherwise the rules are used.
    builder: (_) => VoiceSheet(
      input: input ?? DeviceVoiceInput(),
      autoStart: true,
      model: LocalLlmAssistant(const EdgeGemmaLlm()),
    ),
  );
}

/// Set once the microphone explanation has been shown, so it is not repeated.
const micExplainedFlag = 'monova.mic_explained';

class VoiceSheet extends StatefulWidget {
  const VoiceSheet({
    super.key,
    required this.input,
    this.autoStart = false,
    this.farm,
    this.reloadCredit,
    this.persistCredit,
    this.today,
    this.model = const NoAssistantModel(),
    this.speaker,
    this.geminiService,
  });

  final VoiceInput input;
  final bool autoStart;
  final gemini.VoiceActionService? geminiService;

  /// The language model that reads sentences, when one is attached. The rules are used otherwise.
  final AssistantModel model;

  /// Reads answers aloud. Injected in tests; null means the device's text-to-speech.
  final VoiceSpeaker? speaker;

  /// Injected in tests. Null means the saved data on this phone.
  final FarmStore? farm;
  final Future<List<CreditAccount>> Function()? reloadCredit;
  final Future<void> Function(List<CreditAccount>)? persistCredit;
  final DateTime? today;

  @override
  State<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<VoiceSheet> with WidgetsBindingObserver {
  final _text = TextEditingController();
  List<String> _languages = [
    for (final lang in AppLang.values) speechLocaleFor(lang.code),
  ];

  /// The recognition language follows the app language, and the user can change it.
  String _language = speechLocaleFor(currentLang.code);
  bool _loadingLanguages = false;
  bool _listening = false;
  bool _busy = false;
  bool _startingMic = false, _navigating = false;
  int _capture = 0;
  String? _notice;
  String? _saved;
  VoicePlan? _plan;
  late final _gemini = widget.geminiService ?? gemini.VoiceActionService();
  gemini.VoiceAction? _toolAction;
  bool _onlineHelp = false;

  late final VoiceSpeaker _speaker = widget.speaker ?? VoiceSpeaker();
  bool _readAloud = VoiceSpeaker.enabled;
  AppLang _reply = currentLang;
  bool get _telugu => _reply == AppLang.te;
  String _label(String key) => translatedLabel(key, _reply);
  String? _voiceHint;

  Future<void> _read(String text) async {
    final language = _reply;
    try {
      await _speaker.speak(text, langCode: language.code);
      if (mounted && language == _reply && language == AppLang.te) {
        setState(
          () => _voiceHint = _speaker.unavailableLocale == null ? null : 'తెలుగు వాయిస్ అందుబాటులో లేదు. పరికరంలో తెలుగు వాయిస్‌ను ఇన్‌స్టాల్ చేయండి.',
        );
      }
    } catch (e) {
      voiceFailure('spoken reply', e);
    }
  }

  /// What the sheet is doing right now, so the user always knows whether it is waiting, starting, or listening.
  String _statusText() {
    if (_busy) {
      return _onlineHelp && _gemini.cloudConfigured
          ? _label('voice_status_online')
          : _label('voice_status_checking');
    }
    if (_startingMic) return _label('voice_status_starting');
    if (_listening) return _label('voice_listening');
    return _label('voice_tap_mic');
  }

  /// Speaks [text] when read-aloud is on. The answer and the confirmation use this.
  void _say(String text) {
    if (_readAloud) unawaited(_read(text));
  }

  Future<void> _toggleReadAloud() async {
    final on = !_readAloud;
    setState(() => _readAloud = on);
    await VoiceSpeaker.setEnabled(on);
    if (!on) await _speaker.stop();
  }

  String _languageLabel(String id) {
    final parts = id.replaceAll('_', '-').split('-');
    final name = voiceLanguageName(parts.first);
    return name == null ? id : '$name ($id)';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!widget.input.supported) {
      _notice = kIsWeb ? tr('voice_no_mic_web') : tr('voice_no_speech');
    }
    unawaited(_prepareVoice());
  }

  static const _speechKey = 'monova.voice.speechLocale';
  Future<void> _prepareVoice() async {
    try {
      final store = await LocalStore.open();
      await VoiceSpeaker.loadPreference();
      if (!mounted) return;
      final saved = store.readText(_speechKey);
      setState(() {
        if (_capture == 0 && saved != null && _languages.contains(saved)) {
          _language = saved;
        }
        _onlineHelp = kOnlineVoiceEnabled && (store.readFlag('monova.voice.cloudConsent') ?? false);
        _readAloud = VoiceSpeaker.enabled;
      });
    } catch (error) {
      voiceFailure('voice preferences', error);
    }
    if (mounted &&
        widget.autoStart &&
        widget.input.supported &&
        _capture == 0 &&
        _text.text.isEmpty) {
      await _toggleMic();
    }
  }

  Future<void> _selectLanguage(String? id) async {
    if (id == null || id == _language) return;
    final restart = _listening;
    final turn = ++_capture;
    setState(() {
      _listening = false;
      _language = id;
      _voiceHint = null;
    });
    if (restart) await _stopInput();
    try {
      await (await LocalStore.open()).writeText(_speechKey, id);
    } catch (error) {
      voiceFailure('saving speech preference', error);
    }
    if (mounted && restart && turn == _capture && _text.text.isEmpty) {
      await _toggleMic();
    }
  }

  /// Speaks [notice] (when read-aloud is on), switches the microphone to [id] and listens again.
  /// The notice stays on screen while listening.
  Future<void> _switchAndListen(String id, String notice) async {
    if (_busy || _startingMic) return;
    if (_readAloud) await _read(notice);
    if (!mounted) return;
    await _selectLanguage(id);
    if (!mounted) return;
    await _toggleMic();
    if (mounted) setState(() => _notice = notice);
  }

  static const _quickLanguageIds = ['en-IN', 'hi-IN', 'te-IN'];

  Future<void> _loadLanguages() async {
    setState(() => _loadingLanguages = true);
    List<String> locales;
    try {
      locales = await widget.input.locales();
    } catch (error) {
      voiceFailure('speech languages', error);
      locales = [];
    }
    if (!mounted) return;
    setState(() {
      _loadingLanguages = false;
      if (locales.isEmpty) {
        _notice = tr('voice_no_languages');
        return;
      }
      _languages = locales.toSet().toList()
        ..sort((a, b) => _languageLabel(a).compareTo(_languageLabel(b)));
      // Keep the chosen language when the device has it; otherwise use the app language, then en-IN.
      _language = pickSpeechLocale(_languages, _language) ?? _language;
      _notice = null;
    });
  }

  Future<void> _stopInput() async {
    try {
      await widget.input.stop();
    } catch (error) {
      voiceFailure('microphone stop', error);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _capture++;
      setState(() {
        _listening = false;
        _startingMic = false;
      });
      unawaited(_stopInput());
      unawaited(_speaker.stop());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _capture++;
    unawaited(_gemini.dispose());
    _text.dispose();
    unawaited(_stopInput());
    // The navigation reply belongs to the destination, so closing the sheet
    // must not immediately cancel it.
    if (!_navigating) unawaited(_speaker.stop());
    super.dispose();
  }

  void _edited() {
    final stop = _listening || _startingMic;
    _capture++;
    setState(() {
      _plan = null;
      _toolAction = null;
      _saved = null;
      _notice = null;
      _listening = false;
      _startingMic = false;
    });
    if (stop) unawaited(_stopInput());
  }

  /// Explains the microphone before the phone asks for permission. Shown once; after that the mic starts directly.
  Future<bool> _micExplained() async {
    final store = await LocalStore.open();
    if (store.readFlag(micExplainedFlag) == true) return true;
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('voice_mic_explain_title')),
        content: Text(tr('voice_mic_explain_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('voice_mic_explain_ok'))),
        ],
      ),
    );
    if (ok != true) return false;
    await store.writeFlag(micExplainedFlag, true);
    return true;
  }

  Future<void> _toggleMic() async {
    if (_busy || _startingMic) return;
    if (_listening) {
      if (widget.autoStart && _text.text.trim().isNotEmpty) return _check();
      _capture++;
      setState(() => _listening = false);
      await _stopInput();
      return;
    }
    if (!await _micExplained()) return;
    if (!mounted) return;
    final capture = ++_capture;
    _text.clear();
    setState(() {
      _startingMic = true;
      _listening = true;
      _notice = null;
      _plan = null;
      _toolAction = null;
      _saved = null;
    });
    try {
      await _speaker.stop();
      if (!mounted || capture != _capture) return;
      await widget.input.listen(
        localeId: _language,
        onText: (words, done) {
          if (!mounted || capture != _capture) return;
          setState(() {
            _text.value = TextEditingValue(
              text: words,
              selection: TextSelection.collapsed(offset: words.length),
            );
            if (done) {
              _listening = false;
              _notice = words.trim().isEmpty ? speechRetryMessage(_language) : null;
            }
          });
          if (done && words.trim().isNotEmpty && widget.autoStart) {
            unawaited(_check());
          }
        },
        onError: (message) {
          if (!mounted || capture != _capture) return;
          _capture++;
          setState(() {
            _listening = false;
            _notice = message;
          });
        },
      );
    } catch (error) {
      voiceFailure('microphone start', error);
      if (mounted && capture == _capture) {
        setState(() {
          _listening = false;
          _notice = tr('voice_no_speech');
        });
      }
    } finally {
      if (mounted) setState(() => _startingMic = false);
    }
  }

  /// The app language the spoken words are in when it differs from the microphone's writing system; otherwise null.
  /// Romanized Telugu or Hindi (Latin letters) is caught by its marker words when the script check finds nothing.
  String? _heardOtherLanguage(String said) {
    final heardCode = scriptLanguageCode(said) ?? romanizedLanguageHint(said);
    if (heardCode == null) return null;
    return sameWriting(heardCode, _language.split('-').first) ? null : heardCode;
  }

  Future<void> _check() async {
    if (_busy) return;
    final said = _text.text.trim();
    if (said.isEmpty) {
      setState(() => _notice = tr('voice_say_first'));
      return;
    }
    setState(() {
      _busy = true;
      _notice = null;
      _saved = null;
      _plan = null;
      _toolAction = null;
      _listening = false;
      _capture++;
    });
    _reply = voiceReplyLanguage(said, _language);
    _voiceHint = null;
    final request = _capture;
    try {
      await _stopInput();
      if (!mounted || request != _capture) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final router = GoRouter.maybeOf(context);
      final navigator = Navigator.of(context);
      final query = localSearchQuery(said);
      if (router != null && query != null) {
        _navigating = ModalRoute.of(context) is PopupRoute;
        if (_navigating) {
          navigator.pop();
        } else {
          setState(() => _busy = false);
        }
        unawaited(router.push('/voice-search', extra: query));
        _say(_label('prop_map_search'));
        return;
      }
      final today = widget.today ?? DateTime.now();
      final local = parseVoice(said, today: today);
      if (local.needsLedgerClarification) {
        final question = _label('voice_ledger_clarify');
        setState(() {
          _busy = false;
          _plan = VoicePlan(followUps: [question]);
        });
        _say(question);
        return;
      }
      // Spoken numbers (e.g. “one hundred”) must not become part of a name.
      final draft = local.action == VoiceAction.addCustomerBill
          ? null
          : partyDraft(said);
      final personal = draft == null ? personalDraft(said) : null;
      final route = draft != null
          ? '/ledger'
          : personal?.route ?? spokenScreen(said);
      if (route != null && router != null) {
        _navigating = ModalRoute.of(context) is PopupRoute;
        if (_navigating) {
          navigator.pop();
        } else {
          setState(() => _busy = false);
        }
        final extra = draft != null
            ? {'draftName': draft.name, 'supplier': draft.supplier}
            : personal == null
            ? null
            : {'draftName': personal.value};
        unawaited(router.push(route, extra: extra));
        _say(
          draft != null
              ? _label('ledger_led_add_title')
              : personal != null
              ? _label(route == '/reminders' ? 'rem_new' : 'bd_add')
              : _telugu
              ? voiceDestination(route, _reply)
              : said,
        );
        return;
      }
      final farm = widget.farm ?? FarmStore();
      final capture = _capture;
      final wantsCalculator = isVoiceCalculation(said);
      final gst = localGst(said);
      if (gst == null &&
          RegExp(r'\bgst\b', caseSensitive: false).hasMatch(said) &&
          RegExp(r'\p{Nd}', unicode: true).hasMatch(said) &&
          RegExp(
                r'\p{Nd}+(?:[.,]\p{Nd}+)*',
                unicode: true,
              ).allMatches(said).length <
              2 &&
          !RegExp(
            r'\b(lakh|thousand|hundred|crore)\b',
            caseSensitive: false,
          ).hasMatch(said)) {
        setState(() {
          _busy = false;
          _notice = _telugu
              ? 'ధర, జీఎస్‌టీ శాతం రెండూ చెప్పండి.'
              : '${_label('fin_gst_rate')} + ${_label('fin_gst_price')} · GST 18% 1000';
        });
        return;
      }
      final utility = _gemini.parseIntent(
        said,
        localeId: speechLocaleFor(_reply.code),
      );
      final special =
          utility.type == gemini.VoiceActionType.search ||
          utility.type == gemini.VoiceActionType.back;
      if (!hasInvalidVoiceNumbers(said) &&
          (wantsCalculator || special || local.action == VoiceAction.unknown)) {
        gemini.VoiceAction action;
        if (gst != null) {
          action = gemini.VoiceAction(
            type: gemini.VoiceActionType.navigate,
            rawText: said,
            toolName: 'calculate_gst',
            toolArgs: gst,
            confirmationMessage: gst['mode'] == 'inclusive'
                ? _label('fin_gst_remove')
                : _label('fin_gst_add'),
          );
        } else if (special) {
          action = utility;
        } else if (_onlineHelp && _gemini.cloudConfigured) {
          // Online help can take a while; past this limit the sheet says so instead of waiting silently.
          action = await _gemini
              .processTranscript(said, localeId: speechLocaleFor(_reply.code))
              .timeout(
                const Duration(seconds: 30),
                onTimeout: () => gemini.VoiceAction(
                  type: gemini.VoiceActionType.unknown,
                  rawText: said,
                  confirmationMessage: _label('voice_online_timeout'),
                ),
              );
        } else if (!wantsCalculator &&
            utility.type != gemini.VoiceActionType.unknown) {
          action = utility;
        } else {
          action = gemini.VoiceAction(
            type: gemini.VoiceActionType.unknown,
            rawText: said,
            confirmationMessage: wantsCalculator
                ? (_gemini.cloudConfigured
                      ? 'Enable online help below to understand calculator details. You can still enter them manually.'
                      : 'Online help is unavailable in this build. Please enter calculator details manually.')
                : null,
          );
        }
        if (!mounted || capture != _capture) {
          if (mounted) setState(() => _busy = false);
          return;
        }
        if (action.type != gemini.VoiceActionType.unknown) {
          final json = action.toJson();
          final name = json['name'] as String;
          final args = Map<String, dynamic>.from(json['args'] as Map);
          final error = AppActionRegistry.validateAction(name, args);
          if (error != null) {
            setState(() {
              _busy = false;
              _plan = VoicePlan(problem: error);
            });
            return;
          }
          setState(() {
            _busy = false;
            _toolAction = action;
            _plan = VoicePlan(
              preview: [
                if (_telugu)
                  name == 'calculate_gst'
                      ? 'జీఎస్‌టీ లెక్కించాలా?'
                      : _label('voice_check_before')
                else
                  action.confirmationMessage ?? _label('voice_check_before'),
                ...args.entries.map((entry) {
                  if (!_telugu) return '${entry.key}: ${entry.value}';
                  final field =
                      const {
                        'amount': 'మొత్తం',
                        'gstRate': 'జీఎస్‌టీ శాతం',
                        'mode': 'విధానం',
                        'principal': 'అసలు',
                        'rate': 'వడ్డీ శాతం',
                        'months': 'నెలలు',
                        'years': 'సంవత్సరాలు',
                        'expression': 'లెక్క',
                        'route': 'పేజీ',
                      }[entry.key] ??
                      entry.key;
                  final value = switch (entry.value) {
                    'exclusive' => 'పన్ను అదనంగా',
                    'inclusive' => 'పన్నుతో కలిపి',
                    _ => entry.value,
                  };
                  return '$field: $value';
                }),
              ],
              commit: () async => null,
            );
          });
          return;
        }
        if (wantsCalculator ||
            (_onlineHelp && action.confirmationMessage != null)) {
          setState(() {
            _busy = false;
            _plan = VoicePlan(
              problem:
                  action.confirmationMessage ?? _label('voice_check_failed'),
            );
          });
          return;
        }
      }
      final command = await understandVoice(
        said,
        today: today,
        model: widget.model,
      );
      // Nothing understood the words (local rules and the optional model): if the speech is in another language,
      // say so, switch the microphone to that language and listen again.
      if (command.action == VoiceAction.unknown) {
        final heardCode = _heardOtherLanguage(said);
        if (heardCode != null) {
          final micCode = _language.split('-').first;
          final notice = wrongLanguageNotice(
            heardLabel: voiceLanguageName(heardCode) ?? heardCode,
            micLabel: voiceLanguageName(micCode) ?? micCode,
            lang: _reply,
          );
          setState(() {
            _busy = false;
            _plan = null;
            _saved = null;
            _notice = notice;
          });
          final heardId = speechLocaleFor(heardCode);
          if (_languages.contains(heardId)) {
            unawaited(_switchAndListen(heardId, notice));
          } else if (_readAloud) {
            unawaited(_read(notice));
          }
          return;
        }
      }
      // Navigation and finance commands do not need property data. Planning is
      // read-only: retention cleanup must not mutate records during a preview.
      final needsProperty = {
        VoiceAction.rentPayment,
        VoiceAction.pendingQuery,
        VoiceAction.vacancyQuery,
        VoiceAction.roomOccupants,
      }.contains(command.action);
      final book = needsProperty
          ? await PropertyStore.load()
          : const PropertyBook();
      final localPlan = await planVoice(
        command,
        farm: farm,
        replyLanguage: _reply,
        reloadCredit: widget.reloadCredit,
        persistCredit: widget.persistCredit,
        book: book,
        today: today,
      );
      // Online help is switched on but this build cannot reach it: say so, instead of a plain "did not catch".
      final plan = command.action == VoiceAction.unknown && _onlineHelp && !_gemini.cloudConfigured && localPlan.problem != null
          ? VoicePlan(problem: '${_label('voice_online_not_set_up')} ${localPlan.problem}')
          : localPlan;
      if (!mounted || request != _capture) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      if (plan.route != null) {
        // Opening a screen saves nothing: close the sheet and go there.
        if (router == null) throw StateError('Voice navigation needs GoRouter');
        final speaker = _speaker;
        final readAloud = _readAloud;
        final language = _reply.code;
        _navigating = ModalRoute.of(context) is PopupRoute;
        if (_navigating) {
          navigator.pop();
        } else {
          setState(() => _busy = false);
        }
        unawaited(router.push(plan.route!));
        if (readAloud && plan.answer != null) {
          unawaited(
            speaker
                .speak(plan.answer!, langCode: language)
                .catchError((Object e) => voiceFailure('navigation reply', e)),
          );
        }
        return;
      }
      setState(() {
        _busy = false;
        _plan = plan;
      });
      if (plan.answer != null) {
        _say(plan.answer!);
      } else if (plan.canConfirm) {
        // Saving needs a yes or no: ask by voice, so the user does not have to press a button.
        unawaited(_askToConfirm(plan));
      } else if (plan.problem != null || plan.followUps.isNotEmpty || plan.preview.isNotEmpty) {
        // Anything the assistant could not do, or needs more for, is also said aloud, not only shown.
        _say(plan.problem ?? [...plan.preview, ...plan.followUps].join(' '));
      }
    } catch (error) {
      voiceFailure('command planning or navigation', error);
      // A failed read must not leave the sheet stuck on "busy" with no message.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _notice = _label('voice_check_failed');
      });
    }
  }

  /// Speaks the save question, then listens once for "yes" or "no". Confirm and Cancel buttons still work.
  Future<void> _askToConfirm(VoicePlan plan) async {
    final capture = ++_capture;
    final language = _reply;
    final question = '${plan.preview.join(' ')} ${voiceYesNoPrompt(language)}';
    setState(() => _listening = false);
    await _read(question);
    if (!mounted || capture != _capture || !identical(_plan, plan)) return;
    setState(() {
      _startingMic = true;
      _listening = true;
      _notice = null;
    });
    try {
      await widget.input.listen(
        localeId: _language,
        onText: (words, done) {
          if (!mounted || capture != _capture) return;
          if (!done) {
            setState(() {
              _text.value = TextEditingValue(
                text: words,
                selection: TextSelection.collapsed(offset: words.length),
              );
            });
            return;
          }
          setState(() => _listening = false);
          if (!identical(_plan, plan)) return;
          switch (parseVoiceAnswer(words)) {
            case VoiceAnswer.yes:
              unawaited(_confirm());
            case VoiceAnswer.no:
              setState(() {
                _plan = null;
                _notice = voiceCancelled(language);
              });
            case VoiceAnswer.unclear:
              setState(() => _notice = voiceUnclearAnswer(language));
          }
        },
        onError: (message) {
          if (!mounted || capture != _capture) return;
          _capture++;
          setState(() {
            _listening = false;
            _notice = message;
          });
        },
      );
    } catch (error) {
      voiceFailure('yes or no listening', error);
      if (mounted && capture == _capture) {
        setState(() {
          _listening = false;
          _notice = tr('voice_no_speech');
        });
      }
    } finally {
      if (mounted) setState(() => _startingMic = false);
    }
  }

  Future<void> _confirm() async {
    final tool = _toolAction;
    if (tool != null && !_busy) {
      setState(() => _busy = true);
      try {
        final json = tool.toJson();
        final router = GoRouter.of(context);
        final name = json['name'] as String;
        final args = Map<String, dynamic>.from(json['args'] as Map);
        // Validate before dismissing the preview. Capture the router, never use a disposed modal context.
        final destination = AppActionRegistry.destination(name, args);
        final speaker = _speaker, readAloud = _readAloud;
        final lang = _reply.code;
        _toolAction = null;
        _navigating = ModalRoute.of(context) is PopupRoute;
        if (_navigating) Navigator.of(context).pop();
        final result = AppActionRegistry.executeRouter(router, name, args);
        if (!_navigating && mounted) {
          setState(() {
            _busy = false;
            _plan = null;
            _saved = result.message;
          });
        }
        if (result.success && readAloud) {
          unawaited(
            speaker
                .speak(
                  _telugu
                      ? (destination == null
                            ? 'పూర్తయింది.'
                            : voiceDestination(destination.route, _reply))
                      : tool.confirmationMessage ?? result.message,
                  langCode: lang,
                )
                .catchError((Object e) => voiceFailure('tool reply', e)),
          );
        }
      } catch (error) {
        voiceFailure('voice tool execution', error);
        if (mounted) {
          setState(() {
            _busy = false;
            _notice = _label('voice_check_failed');
          });
        }
      }
      return;
    }
    final plan = _plan;
    final commit = plan?.commit;
    if (commit == null || _busy) return;
    setState(() => _busy = true);
    String? problem;
    try {
      problem = await commit();
    } catch (error) {
      voiceFailure('confirmed save', error);
      problem = _label('voice_save_failed');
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
    final confirmation = plan?.savedText ?? _label('voice_saved');
    setState(() {
      _busy = false;
      _plan = null;
      _toolAction = null;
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
                Expanded(
                  child: Text(
                    tr('voice_title'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: tr('voice_read_aloud'),
                  isSelected: _readAloud,
                  onPressed: _toggleReadAloud,
                  icon: Icon(_readAloud ? Icons.volume_up : Icons.volume_off),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (widget.input.supported) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final id in _quickLanguageIds)
                    if (_languages.contains(id))
                      ChoiceChip(
                        label: Text(voiceLanguageName(id.split('-').first) ?? id),
                        selected: _language == id,
                        onSelected: _busy || _startingMic || _loadingLanguages
                            ? null
                            : (_) => _selectLanguage(id),
                      ),
                ],
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                itemHeight: null,
                key: ValueKey(_language),
                initialValue: _language,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: tr('voice_speech_language'),
                ),
                items: [
                  for (final id in _languages)
                    DropdownMenuItem(
                      value: id,
                      child: Text(_languageLabel(id)),
                    ),
                ],
                onChanged: _busy || _startingMic || _loadingLanguages
                    ? null
                    : _selectLanguage,
              ),
              TextButton(
                onPressed: _busy || _listening || _loadingLanguages
                    ? null
                    : _loadLanguages,
                child: Text(tr('voice_load_languages')),
              ),
            ],
            if (widget.input.supported) ...[
              const SizedBox(height: 16),
              Center(
                child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        if (_listening)
                          SizedBox.square(
                            dimension: 86,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        IconButton.filled(
                          iconSize: 40,
                          tooltip: _listening
                              ? tr('voice_stop_listening')
                              : tr('voice_speak'),
                          style: IconButton.styleFrom(
                            backgroundColor: _listening
                                ? Theme.of(context).colorScheme.error
                                : null,
                            minimumSize: const Size(72, 72),
                          ),
                          onPressed: _busy || _startingMic ? null : _toggleMic,
                          icon: Icon(_listening ? Icons.graphic_eq : Icons.mic),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _statusText(),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _text,
              readOnly: _busy,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: tr('voice_said_label'),
                hintText: tr('voice_title'),
                border: const OutlineInputBorder(),
              ),
              onTap: () {
                if (_listening || _startingMic) _edited();
              },
              onChanged: (_) => _edited(),
            ),
            const SizedBox(height: 12),
            if (plan == null && !_listening && _saved == null)
              FilledButton(
                onPressed: _busy ? null : _check,
                child: Text(tr(_busy ? 'lock_checking' : 'voice_check')),
              ),
            if (kOnlineVoiceEnabled && _gemini.cloudConfigured)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(onlineVoiceLabels[currentLang]!.$1),
                subtitle: Text(onlineVoiceLabels[currentLang]!.$2),
                value: _onlineHelp,
                onChanged: _busy
                    ? null
                    : (value) async {
                        setState(() => _onlineHelp = value);
                        try {
                          await (await LocalStore.open()).writeFlag(
                            'monova.voice.cloudConsent',
                            value,
                          );
                        } catch (error) {
                          voiceFailure('online voice preference save', error);
                          if (mounted) {
                            setState(() {
                              _onlineHelp = !value;
                              _notice = tr('voice_save_failed');
                            });
                          }
                        }
                      },
              ),
            if (!_busy && !_listening && _saved == null && _text.text.trim().isNotEmpty && _toolAction == null && plan?.canConfirm != true && GoRouter.maybeOf(context) != null)
              OutlinedButton.icon(
                onPressed: () {
                  final router = GoRouter.of(context);
                  final words = _text.text.trim();
                  _navigating = ModalRoute.of(context) is PopupRoute;
                  if (_navigating) Navigator.pop(context);
                  unawaited(router.push('/voice-search', extra: words));
                },
                icon: const Icon(Icons.manage_search),
                label: Text(tr('prop_map_search')),
              ),
            if (_voiceHint != null) Text(_voiceHint!),
            if (_notice != null) ...[
              const SizedBox(height: 12),
              Text(
                _notice!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (_saved != null) ...[
              const SizedBox(height: 12),
              Text(
                _saved!,
                key: const ValueKey('voice-saved'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(tr('voice_done')),
              ),
            ],
            if (plan != null) ...[
              const SizedBox(height: 16),
              _PlanView(
                language: _reply,
                plan: plan,
                busy: _busy,
                onConfirm: _confirm,
                onEdit: () => setState(() {
                  _plan = null;
                  _toolAction = null;
                }),
                onReadAgain: () => _read(plan.answer ?? ''),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlanView extends StatelessWidget {
  final AppLang language;
  String _label(String key) => translatedLabel(key, language);
  const _PlanView({
    required this.language,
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
      return Text(
        plan.problem!,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      );
    }
    if (plan.followUps.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _label('voice_need_more'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          for (final q in plan.followUps) Text('• $q'),
          const SizedBox(height: 8),
          Text(_label('voice_add_answer')),
        ],
      );
    }
    if (plan.answer != null) {
      return Row(
        children: [
          Expanded(child: Text(plan.answer!)),
          TextButton(
            onPressed: onReadAgain,
            child: Text(_label('voice_read_again')),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _label('voice_check_before'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        for (final line in plan.preview) Text(line),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: busy ? null : onEdit,
                child: Text(_label('voice_edit')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: busy || !plan.canConfirm ? null : onConfirm,
                child: Text(_label('voice_confirm')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
