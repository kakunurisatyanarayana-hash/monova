import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cloud_status.dart';
import '../../core/google_account.dart';

import '../../core/cloud.dart';
import '../../core/drive_backup.dart';
import '../../core/cloud_sync.dart';
import '../../core/page_width.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/i18n.dart';

final _ownerChanges = StreamProvider.autoDispose((ref) {
  ref.watch(cloudStatusProvider);
  return GoogleAccount.changes;
});

/// Owner account for sharing hostel complaints: sign up, email verification, sign in, password reset, sign out.
/// Everything here is optional. The app works offline without it.
class OwnerAccountScreen extends ConsumerStatefulWidget {
  const OwnerAccountScreen({super.key});

  @override
  ConsumerState<OwnerAccountScreen> createState() => _OwnerAccountScreenState();
}

class _OwnerAccountScreenState extends ConsumerState<OwnerAccountScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _message;
  bool _busy = false;
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    _loadPending();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadPending() async {
    final n = await CloudSync.pendingCount();
    if (mounted) setState(() => _pending = n);
  }

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result = await action();
      if (!mounted) return;
      _message = result;
      if (OwnerAccount.user != null) {
        _email.clear();
        _password.clear();
      }
      await _loadPending();
    } catch (_) {
      if (mounted) _message = tr('auth_generic_error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _syncNow() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final sent = await CloudSync.pushPending(report: (m) {
      if (mounted) setState(() => _message = m);
    });
    // Upload first, then bring in what other phones shared, so both directions happen in one press.
    await CloudSync.pullOwnerComplaints(report: (m) {
      if (mounted) setState(() => _message = m);
    });
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (sent == 0 && _message == null) _message = tr('cloud_nothing_waiting');
    });
    await _loadPending();
  }

  Future<void> _getShared() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    await CloudSync.pullOwnerComplaints(report: (m) {
      if (mounted) setState(() => _message = m);
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    // A deep link can build before Firebase or its persisted session is ready.
    final session = ref.watch(_ownerChanges);
    // Paint both gutters with the same surface as the centered form.
    return ColoredBox(
      color: c.base,
      child: PageWidth(
        maxWidth: 760,
        child: !cloudReady
            ? _accountForm(context, null, CloudSync.blockedReason())
            : session.when(
                skipLoadingOnRefresh: false,
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Scaffold(
                  body: Center(
                    child: TextButton.icon(
                      onPressed: () => ref.invalidate(_ownerChanges),
                      icon: const Icon(Icons.refresh),
                      label: Text('${tr('auth_generic_error')} ${tr('auto_retry')}'),
                    ),
                  ),
                ),
                data: (user) => _accountForm(context, user, null),
              ),
      ),
    );
  }

  Widget _accountForm(BuildContext context, User? user, String? reason) {
    final c = context.monova;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: MonovaPageTitle(tr('cloud_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Text(
              "${tr('cloud_intro')}\n\n${tr('bridge_shared')}\n${tr('bridge_notice')}",
              style: TextStyle(color: c.muted, height: 1.45, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Text(
              _pending == 0
                  ? tr('cloud_none_waiting')
                  : _pending == 1
                      ? tr('cloud_pending_one')
                      : trf('cloud_pending_many', {'n': _pending}),
              style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
            ),
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            MonovaCard(
              padding: const EdgeInsets.all(14),
              child: Text(_message!, style: TextStyle(color: c.ink, height: 1.45)),
            ),
          ],
          const SizedBox(height: 16),
          if (!cloudReady)
            MonovaCard(
              padding: const EdgeInsets.all(14),
              child: Text(reason ?? tr('cloud_unavailable'), style: TextStyle(color: c.muted, height: 1.45)),
            )
          else if (user == null) ...[
            if (DriveBackup.supported) ...[
              OwnerGoogleButton(
                onPressed: _busy ? null : () => _run(OwnerAccount.continueWithGoogle),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(tr('auth_or'), textAlign: TextAlign.center,
                    style: TextStyle(color: c.muted)),
              ),
            ],
            TextField(
              controller: _email,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: InputDecoration(labelText: tr('cloud_owner_email')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              enabled: !_busy,
              obscureText: true,
              decoration: InputDecoration(labelText: tr('auth_password'), helperText: tr('cloud_password_help')),
            ),
            const SizedBox(height: 14),
            MonovaFieldPair(
              first: FilledButton(
                onPressed: _busy ? null : () => _run(() => OwnerAccount.signIn(_email.text, _password.text)),
                child: Text(tr('sign_in')),
              ),
              second: OutlinedButton(
                onPressed: _busy ? null : () => _run(() => OwnerAccount.register(_email.text, _password.text)),
                child: Text(tr('auth_create_account')),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : () => _run(() => OwnerAccount.resetPassword(_email.text)),
              child: Text(tr('cloud_forgot')),
            ),
          ] else ...[
            MonovaCard(
              padding: const EdgeInsets.all(14),
              child: Text(
                user.emailVerified
                    ? trf('cloud_signed_in_verified', {'email': user.email})
                    : trf('cloud_signed_in_unverified', {'email': user.email}),
                style: TextStyle(color: c.ink, height: 1.45),
              ),
            ),
            const SizedBox(height: 12),
            if (!user.emailVerified) ...[
              FilledButton(
                onPressed: _busy ? null : () => _run(OwnerAccount.checkVerified),
                child: Text(tr('cloud_verified_btn')),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : () => _run(OwnerAccount.resendVerification),
                child: Text(tr('cloud_resend_verify')),
              ),
            ] else ...[
              FilledButton(
                onPressed: _busy ? null : _syncNow,
                child: Text(tr('cloud_share_now')),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : _getShared,
                child: Text(tr('cloud_only_get')),
              ),
            ],
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : () => _run(() async {
                await OwnerAccount.signOut();
                return tr('cloud_signed_out');
              }),
              child: Text(tr('cloud_sign_out')),
            ),
          ],
          ExpansionTile(
            title: Text(tr('account_removal')),
            children: [
              const SelectableText('ourmonova@gmail.com'),
              TextButton.icon(
                icon: const Icon(Icons.mail_outline),
                label: Text(tr('account_removal')),
                onPressed: () async {
                  try {
                    final opened = await launchUrl(Uri.parse(
                      'mailto:ourmonova@gmail.com?subject=MONOVA%20account%20and%20data%20deletion%20request',
                    ));
                    if (opened) return;
                  } catch (_) {
                    // Keep the copyable support address available offline.
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('ourmonova@gmail.com')),
                    );
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class OwnerGoogleButton extends StatelessWidget {
  const OwnerGoogleButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xff1f1f1f),
        side: const BorderSide(color: Color(0xff747775)),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      icon: Image.asset('assets/google_g.png', width: 20, height: 20, excludeFromSemantics: true),
      label: Text(tr('owner_continue_google'), textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
    );
  }
}
