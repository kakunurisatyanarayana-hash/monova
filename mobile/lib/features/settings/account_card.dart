import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/google_account.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Optional Google account row for Settings. Hidden when this build has no cloud setup.
/// Signing in is never required; it only ties cloud copy, backup and restore to one account.
const bool accountCardEnabled = false;

class AccountCard extends StatefulWidget {
  const AccountCard({super.key});

  @override
  State<AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends State<AccountCard> {
  User? _user;
  bool _busy = false;
  String? _error;
  StreamSubscription<User?>? _sub;

  @override
  void initState() {
    super.initState();
    if (!GoogleAccount.available) return;
    _user = GoogleAccount.currentUser;
    _sub = GoogleAccount.changes.listen((u) {
      if (mounted) setState(() => _user = u);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final u = await GoogleAccount.signIn();
      if (mounted) setState(() => _user = u);
    } catch (_) {
      if (mounted) setState(() => _error = tr('acct_signin_failed'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await GoogleAccount.signOut();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Off until accounts keep their own data on the device. Showing sign-in before that would let one
    // person's data be seen by the next person who signs in on the same phone.
    if (!accountCardEnabled || !GoogleAccount.available) return const SizedBox.shrink();
    final c = context.monova;
    final user = _user;
    return MonovaCard(
      padding: EdgeInsets.zero,
      child: user == null
          ? ListTile(
              leading: Icon(Icons.account_circle_outlined, color: c.accentStart),
              title: Text(tr('acct_google_title')),
              subtitle: _error == null
                  ? Text(tr('acct_google_sub'))
                  : Text(_error!, style: TextStyle(color: c.expense)),
              trailing: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.chevron_right_rounded),
              onTap: _busy ? null : _signIn,
            )
          : ListTile(
              leading: Icon(Icons.verified_user_outlined, color: c.accentStart),
              title: Text(trf('acct_signed_in_as', {'email': user.email ?? user.displayName ?? ''})),
              trailing: TextButton(
                onPressed: _busy ? null : _signOut,
                child: Text(tr('acct_signout')),
              ),
            ),
    );
  }
}
