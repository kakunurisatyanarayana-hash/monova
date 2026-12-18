import 'dart:convert';

import 'package:monova_app/core/input_rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/profile_store.dart';
import '../../core/theme.dart';
import '../../core/ui/profile_avatar.dart';
import '../../core/widgets.dart';
import '../../core/i18n.dart';

/// Asked once, on the first open: your name and contact details. Also used to edit the profile later.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key, this.editing = false});

  /// True when opened from Settings (edit), false on the first open.
  final bool editing;

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  /// Base64 image bytes for the profile picture; empty for none.
  String _photo = '';

  @override
  void initState() {
    super.initState();
    if (widget.editing) {
      final p = ref.read(profileProvider).profile;
      if (p != null) {
        _name.text = p.name;
        _phone.text = p.phone;
        _email.text = p.email;
        _photo = p.photo;
      }
    }
  }

  Future<void> _pickPhoto() async {
    // Scaled down here so the saved picture stays small.
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 256, maxHeight: 256, imageQuality: 80);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() => _photo = base64Encode(bytes));
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    if (name.isEmpty) {
      setState(() => _error = tr('setup_name_required'));
      return;
    }
    if (email.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = tr('setup_email_bad'));
      return;
    }
    await ref.read(profileProvider.notifier).set(LocalProfile(name: name, phone: _phone.text.trim(), email: email, photo: _photo));
    if (!mounted) return;
    if (widget.editing) {
      Navigator.of(context).maybePop();
    } else {
      context.go('/home');
    }
  }

  Future<void> _restoreExisting() async {
    await context.push('/backup');
    if (!mounted) return;
    await ref.read(profileProvider.notifier).reload();
    if (mounted && ref.read(profileProvider).profile != null) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      children: [
        if (!widget.editing) ...[
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(gradient: c.aurora, shape: BoxShape.circle),
            child: Icon(Icons.account_balance_wallet_rounded, color: c.onAccent, size: 30),
          ),
          const SizedBox(height: 18),
          Text(tr('setup_welcome'), style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            tr('setup_intro'),
            style: TextStyle(color: c.muted, height: 1.45),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _restoreExisting,
            icon: const Icon(Icons.restore_rounded),
            label: Text(tr('auto_reinstall')),
          ),
          const SizedBox(height: 16),
        ],
        if (widget.editing) ...[
          Center(child: ProfileAvatar(name: _name.text, photo: _photo, radius: 44)),
          const SizedBox(height: 10),
          Center(
            child: Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(onPressed: _pickPhoto, icon: const Icon(Icons.photo_camera_outlined, size: 18), label: Text(_photo.isEmpty ? tr('setup_add_photo') : tr('setup_change_photo'))),
                if (_photo.isNotEmpty)
                  TextButton(onPressed: () => setState(() => _photo = ''), child: Text(tr('setup_remove_photo'))),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        MonovaCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(textInputAction: TextInputAction.next,
                controller: _name,
                onChanged: (_) => setState(() {}),
                autofocus: !widget.editing,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(label: MonovaFieldLabel(tr('setup_your_name')), prefixIcon: const Icon(Icons.person_outline_rounded)),
              ),
              const SizedBox(height: 12),
              TextField(onChanged: (_) => _clearError(), textInputAction: TextInputAction.next, 
                controller: _phone,
                keyboardType: TextInputType.phone, inputFormatters: phoneFormatters,
                decoration: InputDecoration(label: MonovaFieldLabel(tr('setup_phone_optional')), prefixIcon: const Icon(Icons.phone_outlined)),
              ),
              const SizedBox(height: 12),
              TextField(onChanged: (_) => _clearError(), textInputAction: TextInputAction.next, 
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: InputDecoration(label: MonovaFieldLabel(tr('setup_email_optional')), prefixIcon: const Icon(Icons.mail_outline_rounded)),
              ),
              FormErrorLine(_error, gap: 10),
              const SizedBox(height: 16),
              FilledButton(onPressed: _save, child: Text(widget.editing ? tr('setup_save_profile') : tr('setup_continue'))),
            ],
          ),
        ),
        if (!widget.editing) ...[
          const SizedBox(height: 14),
          Text(
            tr('setup_change_later'),
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
        ],
      ],
    );
    if (widget.editing) {
      return Scaffold(appBar: AppBar(title: MonovaPageTitle(tr('setup_your_profile'))), body: body);
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: body),
        ),
      ),
    );
  }
}
