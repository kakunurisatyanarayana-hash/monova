import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/data_revision.dart';
import '../../core/i18n.dart';
import '../../core/notify.dart';
import '../../core/reminders.dart';
import '../../core/reminder_feed.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shared/date_inputs.dart';

/// Where a reminder can take the user, shown in the form as a plain choice.
List<(String, String)> get _links => [
  ('', tr('rem_no_link')),
  ('/purchases', tr('shell_purchase')),
  ('/property', tr('rem_link_property')),
  ('/ledger', tr('rem_link_credit')),
  ('/tools/split', tr('rem_link_split')),
  ('/saved-cards', tr('rem_link_card')),
  ('/vault', tr('shell_pw_note')),
];

String _linkLabel(String route) {
  for (final l in _links) {
    if (l.$1 == route) return l.$2;
  }
  return route.isEmpty ? '' : tr('rem_linked');
}

String _repeatLabel(String repeat) => switch (repeat) {
  'monthly' => tr('rem_every_month'),
  'yearly' => tr('rem_every_year'),
  _ => tr('rem_once'),
};

String _when(DateTime d) {
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '${dayLabel(d)} · $hh:$mm';
}

/// Every reminder: what is due first, then what is coming, then what is done.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key, this.draftName});
  final String? draftName;

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  List<Reminder> _all = const [];
  bool _loaded = false;
  List<Reminder> _automatic = const [];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load().then((_) {
      if (!mounted || !_loaded || _failed || widget.draftName == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          _add(draft: widget.draftName!);
        }
      });
    });
    dataRevision.addListener(_load);
  }

  @override
  void dispose() {
    dataRevision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final feed = await loadReminderFeed();
      if (mounted) {
        setState(() {
          _all = feed.personal;
          _automatic = feed.automatic;
          _loaded = true;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loaded = true;
          _failed = true;
        });
      }
    }
  }

  /// Saves the list and updates the phone alert for [changed].
  Future<void> _store(
    List<Reminder> next, {
    Reminder? changed,
    bool removed = false,
  }) async {
    setState(() => _all = next);
    final generated = (await ReminderStore.load()).where(isRecordReminder);
    await ReminderStore.save([...generated, ...next]);
    if (changed != null && reminderAlertsSupported) {
      if (removed) {
        await cancelReminderAlert(changed);
      } else {
        await scheduleReminderAlert(changed);
      }
    }
  }

  Future<void> _add({String draft = ''}) async {
    final r = await FormSheet.show<Reminder>(
      context,
      title: tr('rem_new'),
      child: _ReminderForm(draft: draft),
    );
    if (r == null) return;
    if (reminderAlertsSupported && _all.isEmpty) {
      final granted = await requestReminderAlertPermission();
      if (!granted && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('rem_notif_off'))));
      }
      // Exact alarms let the reminder fire on its time; without them Android may delay it.
      if (!await canScheduleExactReminders()) await requestExactReminderPermission();
    }
    await _store([..._all, r], changed: r);
  }

  Future<void> _edit(Reminder r) async {
    final updated = await FormSheet.show<Reminder>(
      context,
      title: tr('rem_edit_title'),
      child: _ReminderForm(initial: r),
    );
    if (updated == null) return;
    await _store([
      for (final x in _all) x.id == r.id ? updated : x,
    ], changed: updated);
  }

  Future<void> _markDone(Reminder r) async {
    if (r.repeats) {
      final next = r.advanced();
      await _store([
        for (final x in _all) x.id == r.id ? next : x,
      ], changed: next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(trf('rem_done_next', {'when': _when(next.dueAt)})),
          ),
        );
      }
    } else {
      final done = r.copyWith(done: true);
      await _store([
        for (final x in _all) x.id == r.id ? done : x,
      ], changed: done);
    }
  }

  Future<void> _undo(Reminder r) async {
    final open = r.copyWith(done: false);
    await _store([
      for (final x in _all) x.id == r.id ? open : x,
    ], changed: open);
  }

  Future<void> _delete(Reminder r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('rem_delete_q')),
        content: Text(trf('rem_delete_body', {'title': r.title})),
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
            child: Text(tr('common_delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store(
      [
        for (final x in _all)
          if (x.id != r.id) x,
      ],
      changed: r,
      removed: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final now = DateTime.now();
    final open = [
      for (final r in _all)
        if (!r.done) r,
    ]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    final due = [
      for (final r in open)
        if (r.isDueToday(now)) r,
    ];
    final coming = [
      for (final r in open)
        if (!r.isDueToday(now)) r,
    ];
    final done = [
      for (final r in _all)
        if (r.done) r,
    ]..sort((a, b) => b.dueAt.compareTo(a.dueAt));
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('reminders_title'))),
      bottomNavigationBar: _loaded
          ? PageActionBar(
              onPressed: _add,
              icon: Icon(Icons.add_alarm_rounded),
              label: Text(tr('ux_add_own')),
            )
          : null,
      body: !_loaded
          ? const LoadingBox()
          : _failed
          ? ErrorState(error: StateError('reminders'), onRetry: _load)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                if (!reminderAlertsSupported)
                  MonovaCard(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      tr('rem_web_note'),
                      style: TextStyle(
                        color: c.muted,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                SectionTitle(tr('ux_from_records')),
                const SizedBox(height: 8),
                Text(
                  tr('ux_auto_help'),
                  style: TextStyle(color: c.muted, height: 1.4),
                ),
                const SizedBox(height: 12),
                for (final r in _automatic)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.auto_awesome_outlined,
                        color: c.accentStart,
                      ),
                      title: Text(r.title),
                      subtitle: Text(recordReminderSubtitle(r)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        await context.push(r.route);
                        if (mounted) _load();
                      },
                    ),
                  ),
                if (_automatic.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      tr('ux_auto_empty'),
                      style: TextStyle(color: c.muted),
                    ),
                  ),
                const SizedBox(height: 20),
                SectionTitle(tr('ux_your_reminders')),
                if (_all.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      tr('ux_manual_help'),
                      style: TextStyle(color: c.muted, height: 1.4),
                    ),
                  ),
                if (due.isNotEmpty) ...[
                  SectionTitle(tr('rem_sec_due')),
                  const SizedBox(height: 8),
                  for (final r in due)
                    _ReminderTile(
                      r,
                      now: now,
                      onDone: () => _markDone(r),
                      onEdit: () => _edit(r),
                      onDelete: () => _delete(r),
                      onUndo: null,
                    ),
                  const SizedBox(height: 16),
                ],
                if (coming.isNotEmpty) ...[
                  SectionTitle(tr('rem_sec_coming')),
                  const SizedBox(height: 8),
                  for (final r in coming)
                    _ReminderTile(
                      r,
                      now: now,
                      onDone: () => _markDone(r),
                      onEdit: () => _edit(r),
                      onDelete: () => _delete(r),
                      onUndo: null,
                    ),
                  const SizedBox(height: 16),
                ],
                if (done.isNotEmpty) ...[
                  SectionTitle(tr('rem_sec_done')),
                  const SizedBox(height: 8),
                  for (final r in done)
                    _ReminderTile(
                      r,
                      now: now,
                      onDone: null,
                      onEdit: () => _edit(r),
                      onDelete: () => _delete(r),
                      onUndo: () => _undo(r),
                    ),
                ],
              ],
            ),
    );
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile(
    this.r, {
    required this.now,
    required this.onDone,
    required this.onEdit,
    required this.onDelete,
    required this.onUndo,
  });

  final Reminder r;
  final DateTime now;
  final VoidCallback? onDone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final overdue = r.isOverdue(now);
    final link = _linkLabel(r.route);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MonovaCard(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        onTap: onEdit,
        child: Row(
          children: [
            Icon(
              r.done
                  ? Icons.check_circle_rounded
                  : Icons.notifications_active_outlined,
              color: overdue ? c.expense : c.accentStart,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      decoration: r.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${overdue ? '${tr('home_overdue')} · ' : ''}${_when(r.dueAt)} · ${_repeatLabel(r.repeat)}${link.isEmpty ? '' : ' · $link'}',
                    style: TextStyle(
                      color: overdue ? c.expense : c.muted,
                      fontSize: 12,
                    ),
                  ),
                  if (r.notes.isNotEmpty)
                    Text(
                      r.notes,
                      style: TextStyle(color: c.muted, fontSize: 12),
                    ),
                ],
              ),
            ),
            if (onDone != null)
              IconButton(
                tooltip: r.repeats
                    ? tr('rem_tip_done_next')
                    : tr('rem_mark_done'),
                icon: Icon(Icons.check_rounded, color: c.income),
                onPressed: onDone,
              ),
            if (onUndo != null)
              IconButton(
                tooltip: tr('rem_mark_undone'),
                icon: Icon(Icons.undo_rounded, color: c.muted),
                onPressed: onUndo,
              ),
            PopupMenuButton<String>(
              tooltip: tr('rem_more'),
              onSelected: (v) {
                if (v == 'open') context.push(r.route);
                if (v == 'edit') onEdit();
                if (v == 'delete') onDelete();
              },
              itemBuilder: (_) => [
                if (r.route.isNotEmpty)
                  PopupMenuItem(
                    value: 'open',
                    child: Text(tr('rem_open_linked')),
                  ),
                PopupMenuItem(value: 'edit', child: Text(tr('home_edit'))),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(tr('common_delete')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Adds or edits a reminder: what, when, how often, and the record it is about.
class _ReminderForm extends StatefulWidget {
  const _ReminderForm({this.initial, this.draft = ''});
  final String draft;

  final Reminder? initial;

  @override
  State<_ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends State<_ReminderForm> {
  late final _title = TextEditingController(text: widget.initial?.title ?? widget.draft);
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');
  late DateTime _date = _dayOf(
    widget.initial?.dueAt ?? DateTime.now().add(const Duration(days: 1)),
  );
  late TimeOfDay _time = TimeOfDay.fromDateTime(
    widget.initial?.dueAt ?? DateTime(2000, 1, 1, 9),
  );
  late String _repeat = widget.initial?.repeat ?? 'none';
  late String _route = widget.initial?.route ?? '';
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null && mounted) setState(() => _time = t);
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = tr('rem_err_title'));
      return;
    }
    final due = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _time.hour,
      _time.minute,
    );
    final base = widget.initial;
    Navigator.of(context).pop(
      Reminder(
        id: base?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        notes: _notes.text.trim(),
        dueAt: due,
        repeat: _repeat,
        route: _route,
        done: false,
        createdAt: base?.createdAt ?? DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), 
          controller: _title,
          autofocus: widget.initial == null,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: tr('rem_what_for')),
        ),
        const SizedBox(height: 12),
        DateSelector(
          label: tr('home_date'),
          value: _date,
          firstYear: DateTime.now().year - 1,
          lastYear: DateTime.now().year + 10,
          onChanged: (d) => setState(() => _date = d),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _pickTime,
          icon: const Icon(Icons.schedule_rounded, size: 18),
          label: Text(trf('rem_time', {'time': _time.format(context)})),
        ),
        const SizedBox(height: 12),
        ExpansionTile(
          title: Text(tr('safe_optional')),
          tilePadding: EdgeInsets.zero,
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              itemHeight: null,
              initialValue: _repeat,
              decoration: InputDecoration(labelText: tr('rem_how_often')),
              items: [
                DropdownMenuItem(value: 'none', child: Text(tr('rem_once'))),
                DropdownMenuItem(
                  value: 'monthly',
                  child: Text(tr('rem_every_month')),
                ),
                DropdownMenuItem(
                  value: 'yearly',
                  child: Text(tr('rem_every_year')),
                ),
              ],
              onChanged: (v) => setState(() => _repeat = v ?? _repeat),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              itemHeight: null,
              initialValue: _route,
              decoration: InputDecoration(labelText: tr('rem_open_record')),
              items: [
                for (final l in _links)
                  DropdownMenuItem(value: l.$1, child: Text(l.$2)),
              ],
              onChanged: (v) => setState(() => _route = v ?? ''),
            ),
            const SizedBox(height: 12),
            TextField(onChanged: (_) => _clearError(), 
              controller: _notes,
              decoration: InputDecoration(labelText: tr('home_note_optional')),
            ),
          ],
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _save,
          child: Text(
            widget.initial == null ? tr('rem_save') : tr('rem_save_changes'),
          ),
        ),
      ],
    );
  }
}
