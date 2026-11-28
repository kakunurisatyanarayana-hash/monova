import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/test_backend.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Sign-up with a one-time code. You choose email or mobile, the server sends a code to it,
/// and you type the code to verify. Works in test builds that have the test server set up.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
  final _target = TextEditingController();
  final _code = TextEditingController();
  bool _byEmail = true;
  bool _byWhatsApp = false;
  bool _codeSent = false;
  bool _busy = false;
  String? _message;
  bool _verified = false;

  @override
  void dispose() {
    _target.dispose();
    _code.dispose();
    super.dispose();
  }

  String get _channel =>
      _byEmail ? 'email' : (_byWhatsApp ? 'whatsapp' : 'sms');

  String? _validateTarget(String t) {
    if (_byEmail) {
      return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(t)
          ? null
          : 'Type a valid email address.';
    }
    return RegExp(r'^\+\d{8,15}$').hasMatch(t)
        ? null
        : 'Type the mobile number with + and the country code, for example +919848012345.';
  }

  Future<void> _sendCode() async {
    final target = _target.text.trim();
    final problem = _validateTarget(target);
    if (problem != null) {
      setState(() => _message = problem);
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '$testBackendUrl/otp/request',
        data: {'channel': _channel, 'target': target},
        options: Options(headers: {'x-test-token': testBackendToken}),
      );
      final testCode = r.data?['testCode'];
      setState(() {
        _codeSent = true;
        _message = testCode != null
            ? 'Code sent. (Test server also shows it: $testCode)'
            : 'Code sent to your ${_byEmail ? 'email' : 'mobile'}. Enter it below.';
      });
    } on DioException catch (e) {
      final error = (e.response?.data is Map)
          ? (e.response!.data as Map)['error']
          : null;
      setState(
        () => _message =
            error?.toString() ??
            'Could not send the code: ${e.message ?? e.type.name}',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '$testBackendUrl/otp/verify',
        data: {
          'channel': _channel,
          'target': _target.text.trim(),
          'code': _code.text.trim(),
        },
        options: Options(headers: {'x-test-token': testBackendToken}),
      );
      final ok = r.data?['verified'] == true;
      setState(() {
        _verified = ok;
        _message = ok ? 'Verified. Your account is confirmed.' : 'That code is wrong, expired, or already used. Ask for a new code.';
      });
    } on DioException catch (e) {
      setState(
        () =>
            _message = 'Could not check the code: ${e.message ?? e.type.name}',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(title: const Text('Create your account')),
      body: !testBackendEnabled
          ? const EmptyState(
              icon: Icons.person_add_alt_1_rounded,
              title: 'Not available in this build',
              message: 'Sign-up with a code needs the test server. Use a test build to try it.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Text(
                  'Choose how to verify it is you.',
                  style: TextStyle(color: c.muted),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Email'),
                      selected: _byEmail,
                      onSelected: (_) => setState(() {
                        _byEmail = true;
                        _codeSent = false;
                      }),
                    ),
                    ChoiceChip(
                      label: const Text('Mobile SMS'),
                      selected: !_byEmail && !_byWhatsApp,
                      onSelected: (_) => setState(() {
                        _byEmail = false;
                        _byWhatsApp = false;
                        _codeSent = false;
                      }),
                    ),
                    ChoiceChip(
                      label: const Text('WhatsApp'),
                      selected: _byWhatsApp,
                      onSelected: (_) => setState(() {
                        _byEmail = false;
                        _byWhatsApp = true;
                        _codeSent = false;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _target,
                  enabled: !_verified,
                  keyboardType: _byEmail
                      ? TextInputType.emailAddress
                      : TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: _byEmail
                        ? 'Email address'
                        : 'Mobile number (+ and country code)',
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: (_busy || _verified) ? null : _sendCode,
                  child: Text(_codeSent ? 'Send a new code' : 'Send code'),
                ),
                if (_codeSent && !_verified) ...[
                  const SizedBox(height: 16),
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '6-digit code',
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: _busy ? null : _verify,
                    child: const Text('Verify code'),
                  ),
                ],
                if (_message != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _message!,
                    style: TextStyle(
                      color: _verified ? c.income : c.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
