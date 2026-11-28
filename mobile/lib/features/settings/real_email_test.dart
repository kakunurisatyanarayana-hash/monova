import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/message_service.dart';
import '../../core/test_backend.dart';
import '../../core/theme.dart';

/// Test builds only: sends one real test email to an address you type here.
/// The address goes to the test server once, to send the email. The server does not keep it.
class RealEmailTest extends StatefulWidget {
  const RealEmailTest({super.key});

  @override
  State<RealEmailTest> createState() => _RealEmailTestState();
}

class _RealEmailTestState extends State<RealEmailTest> {
  final _address = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final address = _address.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Type a valid email address first.')),
      );
      return;
    }
    setState(() => _busy = true);
    final msg = await MessageService.send(
      MessageChannel.email,
      'app.test',
      target: address,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    if (!testBackendEnabled) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        TextField(
          controller: _address,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Test email address (your own)',
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _busy ? null : _send,
          icon: const Icon(Icons.mark_email_read_outlined),
          label: Text(_busy ? 'Sending...' : 'Send a real test email'),
        ),
        const SizedBox(height: 4),
        Text(
          'Real delivery only if the server has real email switched on. Otherwise it goes to the sandbox inbox.',
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: () => context.push('/sign-up'),
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Create an account with a code (test)'),
        ),
      ],
    );
  }
}
