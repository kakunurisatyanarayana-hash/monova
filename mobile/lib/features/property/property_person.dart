import '../desk/live_host.dart';
import 'package:monova_app/core/input_rules.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/contacts_picker.dart';
import '../../core/format.dart';
import '../../core/i18n_property_ui.dart';
import '../../core/property_money.dart';
import '../../core/property_store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../tools/contact_picker_sheet.dart';
import 'owner_actions.dart';
import 'property_payments.dart';
import '../../core/i18n.dart';
import '../../core/i18n_property.dart';

bool _validPhone(String s) => s.replaceAll(RegExp(r'\D'), '').length >= 10;

/// Opens the phone's contacts and returns the one chosen, or null if nothing was picked.
Future<PickedContact?> pickOneContact(BuildContext context) async {
  final List<PickedContact> contacts;
  try {
    contacts = await loadContacts();
  } on ContactsException catch (e) {
    if (!context.mounted) { return null; }
    await showContactsProblem(context, e.message);
    return null;
  } catch (e) {
    if (!context.mounted) { return null; }
    await showContactsProblem(context, trf('prop_person_contacts_fail', {'error': e}));
    return null;
  }
  if (!context.mounted) return null;
  final picked = await FormSheet.show<List<PickedContact>>(
    context,
    title: tr('prop_person_pick_title'),
    child: ContactPickerSheet(contacts: contacts, singleSelect: true),
  );
  if (picked == null || picked.isEmpty) return null;
  return picked.first;
}

/// Adds a person to the book, or replaces the one with the same id.
PropertyBook withPerson(PropertyBook book, Person p) => book.copyWith(
  persons: book.personById(p.id) == null
      ? [...book.persons, p]
      : [for (final x in book.persons) x.id == p.id ? p : x],
);

/// The person form: name, mobile, address, emergency contact, and optional email and ID.
/// Everything except email and ID is required. An email, when given, must be valid and unique.
class PersonForm extends StatefulWidget {
  const PersonForm({
    super.key,
    this.initial,
    this.propertyId = '',
    this.role = 'Tenant',
    this.prefillName = '',
    this.prefillPhone = '',
    this.others = const [],
  });

  final Person? initial;
  final String propertyId;
  final String role;
  final String prefillName;
  final String prefillPhone;

  /// The people already saved, so a duplicate email can be refused.
  final List<Person> others;

  @override
  State<PersonForm> createState() => _PersonFormState();
}

class _PersonFormState extends State<PersonForm> {
  late final _name = TextEditingController(
    text: widget.initial?.name ?? widget.prefillName,
  );
  late final _phone = TextEditingController(
    text: widget.initial?.phone ?? widget.prefillPhone,
  );
  late final _email = TextEditingController(text: widget.initial?.email ?? '');
  late final _address = TextEditingController(
    text: widget.initial?.address ?? '',
  );
  late final _emName = TextEditingController(
    text: widget.initial?.emergencyName ?? '',
  );
  late final _emPhone = TextEditingController(
    text: widget.initial?.emergencyPhone ?? '',
  );
  late final _idNumber = TextEditingController();
  late String _idType = widget.initial?.idType ?? '';
  late String _role = widget.initial?.role ?? widget.role;
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _email,
      _address,
      _emName,
      _emPhone,
      _idNumber,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickContact() async {
    final c = await pickOneContact(context);
    if (c == null || !mounted) return;
    setState(() {
      _name.text = c.name;
      _phone.text = c.phone;
    });
  }

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool _validEmail(String text) => _emailPattern.hasMatch(text.trim());

  /// True when another saved person (not this one) already has the same email, ignoring case.
  bool _duplicateEmail(String text) {
    final e = text.trim().toLowerCase();
    if (e.isEmpty) return false;
    final self = widget.initial?.id;
    return widget.others.any(
      (p) => p.id != self && p.email.trim().toLowerCase() == e,
    );
  }

  void _save() {
    final name = _name.text.trim();
    String? problem;
    if (name.isEmpty) {
      problem = tr('prop_person_err_name');
    } else if (!_validPhone(_phone.text)) {
      problem = tr('prop_person_err_phone');
    } else if (_email.text.trim().isNotEmpty && !_validEmail(_email.text)) {
      problem = tr('prop_person_err_email');
    } else if (_duplicateEmail(_email.text)) {
      problem = tr('prop_person_err_email_dup');
    } else if (_address.text.trim().isEmpty) {
      problem = tr('prop_person_err_address');
    } else if (_emName.text.trim().isEmpty || !_validPhone(_emPhone.text)) {
      problem = tr('prop_person_err_emerg');
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final base = widget.initial;
    // Only the last four characters of an ID number are kept.
    final digits = _idNumber.text.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    final last4 = digits.length <= 4
        ? digits
        : digits.substring(digits.length - 4);
    Navigator.of(context).pop(
      Person(
        id: base?.id ?? PropertyStore.newId(),
        name: name,
        createdAt: base?.createdAt ?? DateTime.now(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        address: _address.text.trim(),
        emergencyName: _emName.text.trim(),
        emergencyPhone: _emPhone.text.trim(),
        idType: _idType,
        idLast4: last4.isEmpty ? (base?.idLast4 ?? '') : last4,
        role: _role,
        propertyId: base?.propertyId ?? widget.propertyId,
        rating: base?.rating ?? 0,
        review: base?.review ?? '',
        notes: base?.notes ?? '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.initial == null) ...[
          OutlinedButton.icon(
            onPressed: _pickContact,
            icon: const Icon(Icons.contacts_rounded, size: 18),
            label: Text(tr('prop_person_pick_contacts')),
          ),
          const SizedBox(height: 12),
        ],
        TextField(onChanged: (_) => _clearError(), 
          controller: _name,
          autofocus: widget.initial == null,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: tr('prop_person_full_name')),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _phone,
          keyboardType: TextInputType.phone,
          inputFormatters: phoneFormatters,
          decoration: InputDecoration(labelText: tr('prop_person_mobile_req')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: tr('prop_person_email_opt'),
            helperText:
                tr('prop_person_email_help'),
            helperMaxLines: 3,
            errorText:
                _email.text.trim().isNotEmpty && !_validEmail(_email.text)
                ? tr('prop_person_email_err')
                : null,
          ),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _address,
          textCapitalization: TextCapitalization.sentences,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(labelText: tr('prop_person_perm_addr')),
        ),
        const SizedBox(height: 12),
        // Required, so marked with an asterisk; stacked full width so the labels are not cut off.
        TextField(onChanged: (_) => _clearError(),
          controller: _emName,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            label: MonovaFieldLabel(tr('prop_person_emerg_name')),
          ),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(),
          controller: _emPhone,
          keyboardType: TextInputType.phone,
          inputFormatters: phoneFormatters,
          decoration: InputDecoration(
            label: MonovaFieldLabel(tr('prop_person_emerg_num')),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          itemHeight: null,
          initialValue: _role,
          decoration: InputDecoration(labelText: tr('prop_person_role')),
          items: [
            for (final r in personRoles)
              DropdownMenuItem(value: r, child: Text(personRoleText(r))),
          ],
          onChanged: (v) => setState(() => _role = v ?? _role),
        ),
        const SizedBox(height: 12),
        MonovaFieldPair(
          first: DropdownButtonFormField<String>(
            isExpanded: true,
            isDense: false,
            itemHeight: null,
            initialValue: _idType,
            decoration: InputDecoration(label: MonovaFieldLabel(tr('prop_person_id_opt'))),
            items: [
              DropdownMenuItem(value: '', child: Text(tr('prop_person_id_none'))),
              for (final t in idTypes)
                DropdownMenuItem(value: t, child: Text(propLabel(t))),
            ],
            onChanged: (v) => setState(() => _idType = v ?? ''),
          ),
          second: TextField(
            onChanged: (_) => _clearError(),
            controller: _idNumber,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              label: MonovaFieldLabel(tr('prop_person_id_number')),
              helperText: widget.initial?.idLast4.isNotEmpty == true
                  ? trf('prop_person_id_saved', {'last4': widget.initial!.idLast4})
                  : tr('prop_person_id_hint'),
              helperMaxLines: 3,
            ),
          ),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _save,
          child: Text(widget.initial == null ? tr('prop_person_save') : tr('prop_save_changes')),
        ),
      ],
    );
  }
}

class _SourceChooser extends StatelessWidget {
  const _SourceChooser({required this.hasSaved});

  final bool hasSaved;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasSaved) ...[
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop('saved'),
            icon: const Icon(Icons.people_outline_rounded),
            label: Text(tr('prop_person_choose_saved')),
          ),
          const SizedBox(height: 10),
        ],
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop('contacts'),
          icon: const Icon(Icons.contacts_rounded),
          label: Text(tr('prop_person_pick_contacts')),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop('manual'),
          icon: const Icon(Icons.edit_note_rounded),
          label: Text(tr('prop_person_enter_manual')),
        ),
      ],
    );
  }
}

class _SavedPicker extends StatelessWidget {
  const _SavedPicker({required this.persons});

  final List<Person> persons;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final list = [...persons]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in list) ...[
          MonovaCard(
            padding: const EdgeInsets.all(12),
            onTap: () => Navigator.of(context).pop(p),
            child: Row(
              children: [
                Icon(Icons.person_outline_rounded, color: c.accentStart),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${personRoleText(p.role)} · ${p.phone}',
                        style: TextStyle(color: c.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// Adds a person from the saved people, the phone's contacts, or typed details.
/// Returns the person (new or saved), or null if the owner backed out.
Future<Person?> addPersonFlow(
  BuildContext context,
  PropertyBook book,
  String propertyId, {
  String role = 'Tenant',
}) async {
  final saved = [
    for (final p in book.persons)
      if (!p.isOwner) p,
  ];
  final choice = await FormSheet.show<String>(
    context,
    title: tr('prop_person_add_title'),
    child: _SourceChooser(hasSaved: saved.isNotEmpty),
  );
  if (choice == null || !context.mounted) return null;
  if (choice == 'saved') {
    return FormSheet.show<Person>(
      context,
      title: tr('prop_person_saved_title'),
      child: _SavedPicker(persons: saved),
    );
  }
  String name = '';
  String phone = '';
  if (choice == 'contacts') {
    final c = await pickOneContact(context);
    if (c == null || !context.mounted) return null;
    name = c.name;
    phone = c.phone;
  }
  if (!context.mounted) return null;
  return FormSheet.show<Person>(
    context,
    title: tr('prop_person_details_title'),
    child: PersonForm(
      propertyId: propertyId,
      role: role,
      prefillName: name,
      prefillPhone: phone,
      others: book.persons,
    ),
  );
}

/// A person's page: contact details, stay history, the owner's review, edit, and delete.
class PersonScreen extends StatefulWidget {
  const PersonScreen({super.key, required this.id});

  final String id;

  @override
  State<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends State<PersonScreen> {
  PropertyBook _book = const PropertyBook();
  bool _loaded = false;
  Object? _error;
  int _rating = 0;
  final _review = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final b = await inModule(context, PropertyStore.load);
      if (!mounted) return;
      final p = b.personById(widget.id);
      setState(() {
        _book = b;
        _loaded = true;
        _rating = p?.rating ?? 0;
        _review.text = p?.review ?? '';
      });
    } catch (e) {
      debugPrint('Person load failed: $e');
      if (mounted) {
        setState(() {
          _error = e;
          _loaded = true;
        });
      }
    }
  }

  Future<void> _apply(PropertyBook next) async {
    setState(() => _book = next);
    try {
      final live = isLive(context);
      await inModule(context, () => PropertyStore.save(next), write: true);
      if (!live) await syncFinance(next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('prop_save_fail')),
          ),
        );
      }
    }
  }

  Future<void> _edit(Person p) async {
    final updated = await FormSheet.show<Person>(
      context,
      title: tr('prop_person_edit_title'),
      child: PersonForm(initial: p, others: _book.persons),
    );
    if (updated == null) return;
    await _apply(
      _book.copyWith(
        persons: [for (final x in _book.persons) x.id == p.id ? updated : x],
        tenancies: [
          for (final t in _book.tenancies)
            t.personId == p.id
                ? t.copyWith(name: updated.name, phone: updated.phone)
                : t,
        ],
      ),
    );
  }

  Future<void> _saveReview(Person p) async {
    await _apply(
      _book.copyWith(
        persons: [
          for (final x in _book.persons)
            x.id == p.id
                ? x.copyWith(rating: _rating, review: _review.text.trim())
                : x,
        ],
      ),
    );
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('prop_person_review_saved'))));
    }
  }

  Future<void> _delete(Person p, {required bool erase}) async {
    final problem = personDeletionProblem(_book, p.id, DateTime.now());
    if (problem != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          erase ? tr('prop_person_erase_title') : tr('prop_person_delete_title'),
        ),
        content: Text(
          trf('prop_person_delete_body', {'name': p.name}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('common_cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.monova.expense,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(erase ? tr('prop_person_erase') : tr('common_delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _apply(deletePerson(_book, p.id));
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/property');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    if (!_loaded) return const Scaffold(body: LoadingBox());
    final p = _book.personById(widget.id);
    if (_error != null || p == null) {
      return Scaffold(
        appBar: AppBar(title: MonovaPageTitle(tr('prop_person_title'))),
        body: EmptyState(
          icon: Icons.error_outline_rounded,
          title: _error != null
              ? tr('prop_person_open_fail')
              : tr('prop_person_not_found'),
          message: tr('prop_person_gone'),
        ),
      );
    }
    final property = _book.propertyById(p.propertyId);
    final stays = _book.staysOf(p.id);
    final today = dayOnly(DateTime.now());

    Widget info(String label, String value) {
      if (value.trim().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 118,
              child: Text(
                label,
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
            ),
            Expanded(
              child: SelectableText(
                value,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: tr('prop_copy'),
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.copy_rounded, size: 18, color: c.accentStart),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: value));
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(trf('prop_person_copied', {'label': label}))));
                }
              },
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(p.name),
        actions: [
          IconButton(
            tooltip: tr('prop_edit'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _edit(p),
          ),
          IconButton(
            tooltip: tr('common_delete'),
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _delete(p, erase: false),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          MonovaCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: c.accentStart,
                      child: Text(
                        p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
                        style: TextStyle(
                          color: c.onAccent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                          Text(
                            '${personRoleText(p.role)}${property == null ? '' : ' · ${property.name}'}',
                            style: TextStyle(color: c.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                info(tr('prop_person_mobile'), p.phone),
                info(tr('prop_person_email'), p.email),
                info(tr('prop_person_address'), p.address),
                info(tr('prop_person_emerg_contact'), p.emergencyName),
                info(tr('prop_person_emerg_number'), p.emergencyPhone),
                info(
                  tr('prop_person_id_proof'),
                  p.idType.isEmpty ? '' : '${propLabel(p.idType)} ····${p.idLast4}',
                ),
                info(tr('prop_person_added_on'), dayLabel(p.createdAt)),
              ],
            ),
          ),
          OwnerActions(person: p, book: _book),
          const SizedBox(height: 16),
          SectionTitle(tr('prop_review')),
          const SizedBox(height: 8),
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                        tooltip: i == 1 ? tr('prop_person_star_one') : trf('prop_person_stars', {'n': i}),
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          i <= _rating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: c.warning,
                        ),
                        onPressed: () => setState(() => _rating = i),
                      ),
                  ],
                ),
                TextField(
                  controller: _review,
                  minLines: 2,
                  maxLines: 5,
                  decoration: InputDecoration(
                    label: MonovaFieldLabel(tr('prop_person_your_review')),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => _saveReview(p),
                  child: Text(tr('prop_person_save_review')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionTitle(tr('prop_history')),
          const SizedBox(height: 8),
          if (stays.isEmpty)
            MonovaCard(
              child: Text(
                tr('prop_person_no_stays'),
                style: TextStyle(color: c.muted),
              ),
            )
          else
            for (final t in stays) ...[
              MonovaCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${trf('prop_room_n', {'n': _book.roomById(t.roomId)?.number ?? '?'})}${t.wholeRoom ? '' : ', ${trf('prop_bed_n', {'n': t.bed})}'} · ${property?.name ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      trf('prop_person_in', {'date': dayLabel(t.checkIn)}) + (t.actualCheckout != null ? ' · ${trf('prop_person_out', {'date': dayLabel(t.actualCheckout!)})}' : t.checkIn.isAfter(today) ? ' · ${tr('prop_person_booked')}' : ' · ${tr('prop_person_staying')}'),
                      style: TextStyle(color: c.muted, fontSize: 12),
                    ),
                    if (t.actualCheckout != null)
                      Text(
                        trf('prop_person_dep_refund', {'deposit': money(t.depositCents / 100), 'refund': money(t.refundCents / 100)}) + (t.deductionReason.isEmpty ? '' : ' · ${t.deductionReason}'),
                        style: TextStyle(color: c.muted, fontSize: 12),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          const SizedBox(height: 16),
          PaymentsSection(
            book: _book,
            payments: paymentsOfPerson(_book, p.id),
            onChanged: _apply,
            propertyId: stays.isNotEmpty
                ? stays.first.propertyId
                : p.propertyId,
            personId: p.id,
            roomId: stays.isNotEmpty ? stays.first.roomId : '',
            tenancyId: stays.isNotEmpty ? stays.first.id : '',
          ),
          if (property?.retainsGuestData == true) ...[
            const SizedBox(height: 16),
            MonovaCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trf('prop_person_erase_note', {'days': guestRetentionDays}),
                    style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _delete(p, erase: true),
                    icon: Icon(Icons.delete_sweep_outlined, color: c.expense),
                    label: Text(
                      tr('prop_person_erase_now'),
                      style: TextStyle(color: c.expense),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
