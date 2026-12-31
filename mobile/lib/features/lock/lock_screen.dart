import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_lock.dart';
import '../../core/biometric_lock.dart';
import '../../core/local_erase.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/i18n.dart';

/// The app locks itself after this long without any touch, click or scroll (when a PIN is set).
const autoLockAfter = Duration(minutes: 2);

/// Shows the lock screen when a PIN is set and the app is closed, in the background, or idle for [autoLockAfter].
class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate>
    with WidgetsBindingObserver {
  Timer? _idle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restartIdle();
  }

  @override
  void dispose() {
    _idle?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Every touch, click, drag or scroll restarts the countdown. When it runs out, the app locks if a PIN is set.
  void _restartIdle() {
    _idle?.cancel();
    _idle = Timer(autoLockAfter, () {
      if (mounted) ref.read(appLockProvider.notifier).lockIfSet();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Android can return from Home before reaching hidden/paused. Lock as soon
    // as the activity becomes inactive so a quick return cannot bypass the PIN.
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _idle?.cancel();
      ref.read(appLockProvider.notifier).lockIfSet();
    } else if (state == AppLifecycleState.resumed) {
      _restartIdle();
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(appLockProvider).status;
    final blocked =
        status != LockStatus.disabled && status != LockStatus.unlocked;
    // Keep the router mounted so unlocking preserves the current page, but never
    // paint or expose the protected page while checking the PIN or locked.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _restartIdle(),
      onPointerMove: (_) => _restartIdle(),
      onPointerSignal: (_) => _restartIdle(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Offstage(
            offstage: blocked,
            child: TickerMode(
              enabled: !blocked,
              child: ExcludeFocus(excluding: blocked, child: widget.child),
            ),
          ),
          if (status == LockStatus.unavailable)
            Scaffold(
              backgroundColor: context.monova.base,
              body: _LockBackground(
                child: Center(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.lock_reset_rounded),
                    label: Text(tr('auto_retry')),
                    onPressed: () => ref.invalidate(appLockProvider),
                  ),
                ),
              ),
            ),
          if (status == LockStatus.checking)
            Scaffold(
              backgroundColor: context.monova.base,
              body: const _LockBackground(
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          // The lock sits above the app's Navigator, so it gets its own. Dialogs (erase, change PIN) need it.
          if (status == LockStatus.locked)
            Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const LockScreen()),
            ),
        ],
      ),
    );
  }
}

/// Draw the theme without exposing any of the protected route underneath it.
class _LockBackground extends StatelessWidget {
  const _LockBackground({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return DecoratedBox(
      key: const ValueKey('lock-theme-background'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(c.glowA, c.base),
            c.base,
            Color.alphaBlend(c.glowB, c.base),
          ],
        ),
      ),
      child: child,
    );
  }
}

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> with WidgetsBindingObserver {
  static const _minLength = 4;
  static const _maxLength = 6;

  String _pin = '';
  String? _message;
  bool _busy = false;

  /// Digits in the saved PIN. Null while loading or for an older PIN; then six digits is the most it can be.
  int? _expected;

  /// True when face or fingerprint unlock is switched on and the phone supports it.
  bool _bioAvailable = false;

  /// Automatic face or fingerprint checks used in this lock session. The PIN stays on screen throughout.
  int _autoTries = 0;
  static const _maxAutoTries = 3;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PinStore.storedLength().then((n) {
      if (mounted) setState(() => _expected = n);
    });
    _loadBiometric();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Coming back to the app asks again, because the first check may run before the screen is fully active.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _scheduleAutoBiometric();
  }

  /// Offers face or fingerprint when it is on. Asked as the screen opens and on resume, up to [_maxAutoTries] times.
  Future<void> _loadBiometric() async {
    final on = await BiometricLock.isOn();
    final available = on && await BiometricLock.available();
    if (!mounted) return;
    setState(() => _bioAvailable = available);
    if (available) _scheduleAutoBiometric();
  }

  void _scheduleAutoBiometric() {
    if (!_bioAvailable) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _busy || _autoTries >= _maxAutoTries) return;
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) return;
      _autoTries++;
      unawaited(_useBiometric(automatic: true));
    });
  }

  /// Asks the phone for a face or fingerprint. Automatic tries that fail stay quiet; a tap that fails says so.
  Future<void> _useBiometric({bool automatic = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await BiometricLock.authenticate(
      reason: tr('bio_unlock_reason'),
    );
    if (!mounted) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (ok && (lifecycle == null || lifecycle == AppLifecycleState.resumed)) {
      ref.read(appLockProvider.notifier).unlockFromBiometric();
    } else {
      setState(() {
        _busy = false;
        if (!automatic) _message = tr('bio_failed');
      });
    }
  }

  void _press(String digit) {
    if (_busy || _pin.length >= _maxLength) return;
    setState(() {
      _pin += digit;
      _message = null;
    });
    // Check as soon as the last digit is typed, so the Unlock button is needed only for an older PIN of unknown length.
    final target = _expected ?? _maxLength;
    if (_pin.length == target) unawaited(_unlock());
  }

  void _backspace() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  void _submit() {
    if (_busy || _pin.length < _minLength) return;
    _unlock();
  }

  Future<void> _unlock() async {
    setState(() => _busy = true);
    final problem = await ref.read(appLockProvider.notifier).tryUnlock(_pin);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (problem != null) {
        _pin = '';
        _message = problem;
      }
    });
  }

  Future<void> _eraseEverything() async {
    final typed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _EraseConfirm(),
    );
    if (typed != true) return;
    await eraseLocalData();
    await ref.read(appLockProvider.notifier).forgetAll();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final failures = ref.watch(appLockProvider).failures;
    return Scaffold(
      backgroundColor: c.base,
      body: _LockBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          gradient: c.aurora,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.lock_rounded,
                          color: c.onAccent,
                          size: 30,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        tr('lock_enter_pin'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tr('lock_is_locked'),
                        style: TextStyle(color: c.muted),
                      ),
                      const SizedBox(height: 22),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // One dot per digit of the saved PIN (4, 5 or 6). Older PINs without a stored length show 6.
                          for (var i = 0; i < (_expected ?? _maxLength); i++)
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i < _pin.length
                                    ? c.accentStart
                                    : Colors.transparent,
                                border: Border.all(
                                  color: i < _pin.length
                                      ? c.accentStart
                                      : c.border,
                                  width: 1.5,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 22,
                        child: Text(
                          _message ?? '',
                          style: TextStyle(
                            color: c.expense,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _Keypad(
                        onDigit: _press,
                        onBackspace: _backspace,
                        onSubmit: _submit,
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: (_busy || _pin.length < _minLength)
                              ? null
                              : _unlock,
                          child: Text(
                            _busy ? tr('lock_checking') : tr('lock_unlock'),
                          ),
                        ),
                      ),
                      if (_bioAvailable) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : _useBiometric,
                            icon: const Icon(Icons.fingerprint_rounded),
                            label: Text(tr('bio_unlock_button')),
                          ),
                        ),
                      ],
                      if (failures >= 3) ...[
                        const SizedBox(height: 8),
                        Text(
                          tr('lock_forgot'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: c.muted,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                      TextButton(
                        onPressed: _eraseEverything,
                        child: Text(
                          tr('lock_erase_remove'),
                          style: TextStyle(color: c.expense),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.onDigit,
    required this.onBackspace,
    required this.onSubmit,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final keys = [
      '1',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
      'ok',
      '0',
      'back',
    ];
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.6,
      children: [
        for (final k in keys)
          if (k == 'ok')
            _KeyButton(
              onTap: onSubmit,
              child: Icon(
                Icons.check_rounded,
                color: context.monova.accentStart,
              ),
            )
          else if (k == 'back')
            _KeyButton(
              onTap: onBackspace,
              child: Icon(
                Icons.backspace_outlined,
                color: context.monova.muted,
              ),
            )
          else
            _KeyButton(
              onTap: () => onDigit(k),
              child: Text(
                k,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Material(
      color: c.raised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Center(child: child),
      ),
    );
  }
}

class _EraseConfirm extends StatefulWidget {
  @override
  State<_EraseConfirm> createState() => _EraseConfirmState();
}

class _EraseConfirmState extends State<_EraseConfirm> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _controller.text.trim() == 'ERASE';
    return AlertDialog(
      title: Text(tr('lock_erase_title')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('lock_erase_body')),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: tr('lock_type_erase')),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(tr('common_cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: context.monova.expense,
          ),
          onPressed: ready ? () => Navigator.pop(context, true) : null,
          child: Text(tr('lock_erase')),
        ),
      ],
    );
  }
}

/// Sets a new PIN: 4 to 6 digits, typed twice.
class PinSetupSheet extends StatefulWidget {
  const PinSetupSheet({super.key});

  @override
  State<PinSetupSheet> createState() => _PinSetupSheetState();
}

class _PinSetupSheetState extends State<PinSetupSheet> {
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  /// How many digits the PIN has. Chosen here, and the lock screen checks as soon as that many are typed.
  int _length = 4;

  @override
  void dispose() {
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _setLength(int n) {
    setState(() {
      _length = n;
      _pin.clear();
      _confirm.clear();
      _error = null;
    });
  }

  void _save() {
    final pin = _pin.text;
    if (pin.length != _length) {
      setState(() => _error = trf('lock_type_digits', {'n': _length}));
      return;
    }
    if (pin != _confirm.text) {
      setState(() => _error = tr('lock_pins_differ'));
      return;
    }
    Navigator.of(context).pop(pin);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('lock_pin_length'),
          style: TextStyle(
            color: c.muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        SegmentedButton<int>(
          segments: [
            ButtonSegment(
              value: 4,
              label: Text(trf('lock_n_digits', {'n': 4})),
            ),
            ButtonSegment(
              value: 5,
              label: Text(trf('lock_n_digits', {'n': 5})),
            ),
            ButtonSegment(
              value: 6,
              label: Text(trf('lock_n_digits', {'n': 6})),
            ),
          ],
          selected: {_length},
          showSelectedIcon: false,
          onSelectionChanged: (s) => _setLength(s.first),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _pin,
          obscureText: true,
          maxLength: _length,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(_length),
          ],
          decoration: InputDecoration(
            labelText: trf('lock_new_pin', {'n': _length}),
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _confirm,
          obscureText: true,
          maxLength: _length,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(_length),
          ],
          decoration: InputDecoration(
            labelText: tr('lock_pin_again'),
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            counterText: '',
          ),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 16),
        FilledButton(onPressed: _save, child: Text(tr('lock_set_pin'))),
        const SizedBox(height: 8),
        Text(
          tr('lock_needed_note'),
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}

/// Settings entry: sets a PIN when none is set, or turns the PIN off after the current one is typed.
Future<void> togglePinFromSettings(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final state = ref.read(appLockProvider);
  if (state.status == LockStatus.disabled) {
    final pin = await FormSheet.show<String>(
      context,
      title: tr('lock_set_title'),
      child: const PinSetupSheet(),
    );
    if (pin == null) return;
    await ref.read(appLockProvider.notifier).setPin(pin);
    messenger.showSnackBar(SnackBar(content: Text(tr('lock_pin_set_done'))));
    return;
  }
  final current = await showDialog<String>(
    context: context,
    builder: (ctx) => _CurrentPinDialog(),
  );
  if (current == null) return;
  if (!await PinStore.matches(current)) {
    messenger.showSnackBar(SnackBar(content: Text(tr('lock_pin_wrong'))));
    return;
  }
  await ref.read(appLockProvider.notifier).removePin();
  // Without a PIN there is no lock screen, so the face or fingerprint setting is switched off with it.
  await BiometricLock.setOn(false);
  messenger.showSnackBar(SnackBar(content: Text(tr('lock_pin_off'))));
}

/// Always visible: explains the PIN requirement and device enrollment status.
class BiometricLockTile extends ConsumerStatefulWidget {
  const BiometricLockTile({super.key});
  @override
  ConsumerState<BiometricLockTile> createState() => _BiometricLockTileState();
}

class _BiometricLockTileState extends ConsumerState<BiometricLockTile>
    with WidgetsBindingObserver {
  BiometricAvailability? _availability;
  bool _on = false, _busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_load());
  }

  Future<void> _load() async {
    final availability = await BiometricLock.availability();
    final on = await BiometricLock.isOn();
    if (mounted) {
      setState(() {
        _availability = availability;
        _on = on;
      });
    }
  }

  Future<void> _toggle(bool value) async {
    if (_busy) return;
    final wasUnlocked = ref.read(appLockProvider).status == LockStatus.unlocked;
    setState(() => _busy = true);
    try {
      if (value &&
          !await BiometricLock.authenticate(reason: tr('bio_unlock_reason'))) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(tr('bio_failed'))));
        }
        return;
      }
      if (!mounted || ref.read(appLockProvider).status == LockStatus.disabled) {
        return;
      }
      if (value &&
          WidgetsBinding.instance.lifecycleState != null &&
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      await BiometricLock.setOn(value);
      if (mounted) {
        setState(() => _on = value);
        if (value &&
            wasUnlocked &&
            ref.read(appLockProvider).status == LockStatus.locked) {
          ref.read(appLockProvider.notifier).unlockFromBiometric();
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSettings() async {
    if (!await BiometricLock.openSettings() && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('bio_not_enrolled'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(appLockProvider).status;
    final pinOn = status == LockStatus.locked || status == LockStatus.unlocked;
    final ready = _availability == BiometricAvailability.ready;
    final message = _availability == BiometricAvailability.web
        ? 'bio_web'
        : !pinOn
        ? 'bio_pin_first'
        : switch (_availability) {
            BiometricAvailability.ready => 'bio_unlock_sub',
            BiometricAvailability.notEnrolled => 'bio_not_enrolled',
            BiometricAvailability.unsupported => 'bio_unsupported',
            _ => 'bio_unavailable',
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          key: const ValueKey('biometric-unlock-setting'),
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.fingerprint_rounded),
          title: Text(tr('bio_unlock_title')),
          subtitle: Text(tr(message)),
          value: pinOn && ready && _on,
          onChanged: pinOn && ready && !_busy ? _toggle : null,
        ),
        if (!kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android &&
            pinOn &&
            _availability != null &&
            !ready)
          TextButton.icon(
            onPressed: _busy ? null : _openSettings,
            icon: const Icon(Icons.settings_outlined),
            label: Text(tr('bio_setup')),
          ),
      ],
    );
  }
}

class _CurrentPinDialog extends StatefulWidget {
  @override
  State<_CurrentPinDialog> createState() => _CurrentPinDialogState();
}

class _CurrentPinDialogState extends State<_CurrentPinDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('lock_turn_off_title')),
      content: TextField(
        controller: _controller,
        obscureText: true,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: tr('lock_current_pin')),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('common_cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(tr('lock_turn_off')),
        ),
      ],
    );
  }
}
