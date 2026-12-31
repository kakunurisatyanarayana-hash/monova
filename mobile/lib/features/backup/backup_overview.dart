import 'package:material_ui/material_ui.dart';

import '../../core/automatic_backup.dart';
import '../../core/backup_schedule.dart';
import '../../core/drive_backup.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

String backupFolderName(String uri) {
  if (uri.isEmpty) return '';
  final path = Uri.parse(uri).pathSegments;
  return path.isEmpty
      ? tr('auto_folder')
      : Uri.decodeComponent(path.last).replaceFirst('primary:', '');
}

String backupTime(BuildContext context, DateTime at) =>
    '${dayLabel(at.toLocal())} · ${TimeOfDay.fromDateTime(at.toLocal()).format(context)}';

String backupHoursLabel(int hours) => hours == 1
    ? tr('ux_backup_hourly')
    : trf('ux_backup_every_hours', {'hours': '$hours'});

Future<String?> requestRecoveryPassword(
  BuildContext context, {
  bool restoring = false,
}) => FormSheet.show<String>(
  context,
  title: tr('backup_passphrase'),
  child: _RecoveryPassword(restoring: restoring),
);

Future<Map<String, dynamic>?> chooseDriveBackup(
  BuildContext context,
  List<Map<String, dynamic>> files,
) => FormSheet.show<Map<String, dynamic>>(
  context,
  title: tr('backup_step2'),
  child: Builder(
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (files.isEmpty) Text(tr('auto_never')),
        for (final file in files)
          ListTile(
            leading: const Icon(Icons.cloud_download_outlined),
            title: Text('${file['name']}'),
            onTap: () => Navigator.pop(sheetContext, file),
          ),
      ],
    ),
  ),
);

class _RecoveryPassword extends StatefulWidget {
  const _RecoveryPassword({this.restoring = false});
  final bool restoring;
  @override
  State<_RecoveryPassword> createState() => _RecoveryPasswordState();
}

class _RecoveryPasswordState extends State<_RecoveryPassword> {
  final _text = TextEditingController();
  bool _show = false;
  String? _error;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    if (_text.text.length < 8) {
      setState(() => _error = tr('backup_pass_short'));
      return;
    }
    Navigator.pop(context, _text.text);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        tr(widget.restoring ? 'auto_restore_password' : 'auto_password_once'),
        style: TextStyle(color: context.monova.muted),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _text,
        autofocus: true,
        obscureText: !_show,
        enableSuggestions: false,
        autocorrect: false,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          labelText: tr('backup_pass_label'),
          suffixIcon: IconButton(
            onPressed: () => setState(() => _show = !_show),
            icon: Icon(
              _show ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            ),
          ),
        ),
      ),
      if (_error != null)
        Text(_error!, style: TextStyle(color: context.monova.expense)),
      const SizedBox(height: 20),
      FilledButton(onPressed: _save, child: Text(tr('setup_continue'))),
    ],
  );
}

class BackupOverview extends StatefulWidget {
  const BackupOverview({
    super.key,
    required this.onExport,
    required this.onRestoreFile,
    required this.onRestoreText,
  });
  final Future<void> Function() onExport, onRestoreFile;
  final Future<void> Function(String) onRestoreText;
  @override
  State<BackupOverview> createState() => _BackupOverviewState();
}

class _BackupOverviewState extends State<BackupOverview>
    with WidgetsBindingObserver {
  BackupSchedule? _schedule;
  List<Map<String, dynamic>> _history = [];
  bool _busy = false;
  bool _loadFailed = false;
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
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    try {
      final s = await AutomaticBackup.load();
      final history = await AutomaticBackup.history();
      if (mounted) {
        setState(() {
          _schedule = s;
          _history = history;
          _loadFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _action(
    Future<void> Function() action, {
    String failureKey = 'backup_create_failed',
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(tr(failureKey))));
    } finally {
      await _load();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setup() async {
    if (_busy) return;
    try {
      final hasPassword = await AutomaticBackup.hasPassword();
      if (!mounted) return;
      final result = await FormSheet.show<BackupSchedule>(
        context,
        title: tr('auto_setup'),
        child: _BackupSetup(
          initial: _schedule ?? const BackupSchedule(),
          hasPassword: hasPassword,
        ),
      );
      if (result != null) {
        await _action(() async {
          await AutomaticBackup.configure(result);
          await AutomaticBackup.run(force: true);
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('auto_access_error'))));
      }
    }
  }

  Future<void> _run() async {
    if (!(_schedule?.enabled ?? false)) {
      await widget.onExport();
      return;
    }
    await _action(() => AutomaticBackup.run(force: true));
  }

  Future<void> _restoreDrive() => _action(() async {
    await DriveBackup.connect();
    final files = await DriveBackup.list();
    if (!mounted) return;
    final picked = await chooseDriveBackup(context, files);
    if (picked != null) {
      await widget.onRestoreText(await DriveBackup.download('${picked['id']}'));
    }
  }, failureKey: 'backup_restore_failed');
  Widget _destination(String name, DateTime? at, String error) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          error.isNotEmpty
              ? Icons.error_outline
              : at == null
              ? Icons.schedule
              : Icons.check_circle_outline,
          size: 18,
          color: error.isNotEmpty
              ? context.monova.expense
              : context.monova.accentStart,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(
                at == null
                    ? tr('auto_never')
                    : trf('auto_last', {'date': backupTime(context, at)}),
                style: TextStyle(color: context.monova.muted, fontSize: 12),
              ),
              if (error.isNotEmpty)
                Text(
                  tr('auto_failed'),
                  style: TextStyle(color: context.monova.expense),
                ),
            ],
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final s = _schedule;
    if (_loadFailed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('auto_access_error')),
          TextButton(onPressed: _load, child: Text(tr('auto_retry'))),
          OutlinedButton(
            onPressed: widget.onRestoreFile,
            child: Text(tr('safe_import')),
          ),
          if (DriveBackup.configured)
            TextButton.icon(
              onPressed: _busy ? null : _restoreDrive,
              icon: const Icon(Icons.cloud_download_outlined),
              label: Text('${tr('auto_reinstall')} · Google Drive'),
            ),
          if (AutomaticBackup.localSupported || DriveBackup.configured)
            TextButton(
              onPressed: _busy ? null : _setup,
              child: Text(tr('auto_setup')),
            ),
        ],
      );
    }
    if (s == null) return const LinearProgressIndicator();
    final hasTargets = s.localFolder.isNotEmpty || s.drive;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonovaCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: context.monova.accentStart.withValues(
                      alpha: 0.12,
                    ),
                    child: Icon(
                      Icons.cloud_done_outlined,
                      color: context.monova.accentStart,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('auto_title'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          s.enabled
                              ? _scheduleLabel(context, s)
                              : tr('auto_paused'),
                          style: TextStyle(
                            color: context.monova.muted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasTargets)
                    IconButton(
                      tooltip: tr('safe_optional'),
                      onPressed: _busy ? null : _setup,
                      icon: const Icon(Icons.tune_rounded),
                    ),
                  IconButton(
                    tooltip: tr('auto_retry'),
                    onPressed: _busy ? null : _load,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              if (s.localFolder.isNotEmpty)
                _destination(
                  backupFolderName(s.localFolder),
                  s.localAt,
                  s.localError,
                ),
              if (s.drive)
                _destination('Google Drive', s.driveAt, s.driveError),
              if (s.localError.isNotEmpty || s.driveError.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  tr(
                    s.localError == 'data' || s.driveError == 'data'
                        ? 'backup_create_failed'
                        : 'auto_access_error',
                  ),
                  style: TextStyle(color: context.monova.muted),
                ),
                if (s.localError == 'folder')
                  TextButton.icon(
                    onPressed: _busy ? null : _setup,
                    icon: const Icon(Icons.folder_open_outlined),
                    label: Text(tr('auto_choose_folder')),
                  ),
                if (s.driveError == 'drive' && DriveBackup.configured)
                  TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _action(() async {
                            await DriveBackup.connect();
                            await AutomaticBackup.run(force: true);
                          }),
                    icon: const Icon(Icons.sync),
                    label: Text(tr('auto_reconnect')),
                  ),
                if (s.localError == 'unlock' || s.driveError == 'unlock')
                  TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _action(() async {
                            final password = await requestRecoveryPassword(
                              context,
                              restoring: true,
                            );
                            if (password == null) return;
                            await AutomaticBackup.rememberPassword(password);
                            await AutomaticBackup.run(force: true);
                          }),
                    icon: const Icon(Icons.lock_open_outlined),
                    label: Text(tr('lock_unlock')),
                  ),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _busy ? null : _run,
                icon: const Icon(Icons.backup_outlined),
                label: Text(tr('auto_now')),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy ? null : widget.onRestoreFile,
                icon: const Icon(Icons.restore_rounded),
                label: Text(tr('safe_import')),
              ),
              if (AutomaticBackup.localSupported || DriveBackup.configured) ...[
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _busy ? null : _setup,
                  child: Text(tr('auto_setup')),
                ),
              ],
              if (s.enabled)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _action(
                          () => AutomaticBackup.configure(
                            BackupSchedule.fromJson({
                              ...s.toJson(),
                              'enabled': false,
                            }),
                          ),
                        ),
                  child: Text(tr('auto_pause')),
                ),
              if (_busy) const LinearProgressIndicator(),
            ],
          ),
        ),
        if (DriveBackup.configured)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextButton.icon(
              onPressed: _busy ? null : _restoreDrive,
              icon: const Icon(Icons.cloud_download_outlined),
              label: Text('${tr('auto_reinstall')} · Google Drive'),
            ),
          ),
        const SizedBox(height: 12),
        ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 8),
          title: Text(tr('auto_history')),
          children: [
            if (_history.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  tr('auto_never'),
                  style: TextStyle(color: context.monova.muted),
                ),
              ),
            for (final row in _history)
              ListTile(
                leading: Icon(
                  row['local'] == 'failed' || row['drive'] == 'failed'
                      ? Icons.error_outline
                      : Icons.check_circle_outline,
                ),
                title: Text(
                  backupTime(context, DateTime.parse('${row['at']}')),
                ),
                subtitle: Text(
                  row['kind'] == 'file'
                      ? tr(
                          row['confirmed'] == true
                              ? 'auto_complete'
                              : 'auto_export_requested',
                        )
                      : [
                          if (row['local'] != 'skipped')
                            '${tr('auto_folder')}: ${tr(row['local'] == 'ok' ? 'auto_complete' : 'auto_failed')}',
                          if (row['drive'] != 'skipped')
                            'Google Drive: ${tr(row['drive'] == 'ok' ? 'auto_complete' : 'auto_failed')}',
                        ].join(' · '),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

String _scheduleLabel(BuildContext context, BackupSchedule s) {
  final time = TimeOfDay(hour: s.atHour, minute: s.atMinute).format(context);
  return switch (s.mode) {
    'hours' => backupHoursLabel(s.hours),
    'weekly' =>
      '${tr('auto_weekly')} · ${tr('cal_wd_${s.onWeekday % 7}')} · $time',
    'monthly' => '${tr('auto_monthly')} · ${s.onMonthDay} · $time',
    _ => '${tr('auto_daily')} · $time',
  };
}

class _BackupSetup extends StatefulWidget {
  const _BackupSetup({required this.initial, required this.hasPassword});
  final BackupSchedule initial;
  final bool hasPassword;
  @override
  State<_BackupSetup> createState() => _BackupSetupState();
}

class _BackupSetupState extends State<_BackupSetup> {
  late String _folder = widget.initial.localFolder;
  late bool _drive = widget.initial.drive;
  late String _mode = widget.initial.mode == 'interval'
      ? (widget.initial.days == 7 ? 'weekly' : 'daily')
      : widget.initial.mode;
  late int _hours = widget.initial.hours;
  late TimeOfDay _time = TimeOfDay(
    hour: widget.initial.atHour,
    minute: widget.initial.atMinute,
  );
  late int _weekday = widget.initial.onWeekday,
      _monthDay = widget.initial.onMonthDay;
  final _password = TextEditingController();
  int _step = 0;
  bool _busy = false, _showPassword = false;
  String? _error;
  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _connect(bool local) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (local) {
        final folder = await AutomaticBackup.chooseFolder();
        if (folder != null && mounted) setState(() => _folder = folder);
      } else {
        await DriveBackup.connect();
        if (mounted) setState(() => _drive = true);
      }
    } catch (_) {
      if (mounted) setState(() => _error = tr('auto_access_error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _next() async {
    if (_step == 0 && _folder.isEmpty && !_drive) {
      setState(() => _error = tr('auto_destinations'));
      return;
    }
    if (_step < 1 || (_step == 1 && !widget.hasPassword)) {
      setState(() {
        _step++;
        _error = null;
      });
      return;
    }
    if (!widget.hasPassword && _password.text.length < 8) {
      setState(() => _error = tr('backup_pass_short'));
      return;
    }
    setState(() => _busy = true);
    try {
      if (!widget.hasPassword) {
        await AutomaticBackup.rememberPassword(_password.text);
      }
      final result = BackupSchedule(
        enabled: true,
        localFolder: _folder,
        drive: _drive,
        mode: _mode,
        hours: _hours,
        atHour: _time.hour,
        atMinute: _time.minute,
        onWeekday: _weekday,
        onMonthDay: _monthDay,
        localAt: widget.initial.localFolder == _folder
            ? widget.initial.localAt
            : null,
        driveAt: widget.initial.drive == _drive ? widget.initial.driveAt : null,
      );
      if (mounted) Navigator.pop(context, result);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = tr('backup_create_failed');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '${_step + 1} / ${widget.hasPassword ? 2 : 3}',
        style: TextStyle(color: context.monova.muted, fontSize: 12),
      ),
      const SizedBox(height: 8),
      Text(
        tr(
          _step == 0
              ? 'auto_destinations'
              : _step == 1
              ? 'auto_schedule'
              : 'backup_passphrase',
        ),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 20),
      if (_step == 0) ...[
        if (AutomaticBackup.localSupported)
          MonovaCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(tr('auto_folder')),
                  subtitle: Text(
                    _folder.isEmpty
                        ? 'Documents / MONOVA Backups'
                        : backupFolderName(_folder),
                  ),
                  trailing: _folder.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () => setState(() => _folder = ''),
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
                Text(
                  tr('auto_shared_folder'),
                  style: TextStyle(color: context.monova.muted, fontSize: 12),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _busy ? null : () => _connect(true),
                  child: Text(tr('auto_choose_folder')),
                ),
              ],
            ),
          ),
        if (DriveBackup.configured) ...[
          const SizedBox(height: 12),
          MonovaCard(
            padding: const EdgeInsets.all(12),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cloud_outlined),
              title: const Text('Google Drive'),
              subtitle: TextButton.icon(
                onPressed: _busy ? null : () => _connect(false),
                icon: Icon(_drive ? Icons.sync : Icons.login),
                label: Text(tr(_drive ? 'auto_reconnect' : 'sign_in')),
              ),
              trailing: _drive
                  ? Checkbox(
                      value: true,
                      onChanged: _busy
                          ? null
                          : (_) => setState(() => _drive = false),
                    )
                  : null,
            ),
          ),
        ],
      ],
      if (_step == 1) ...[
        DropdownButtonFormField<String>(
          isExpanded: true,
          itemHeight: null,
          initialValue: _mode,
          decoration: InputDecoration(labelText: tr('auto_schedule')),
          items: [
            for (final entry in [
              ('hours', 'ux_backup_hours_mode'),
              ('daily', 'auto_daily'),
              ('weekly', 'auto_weekly'),
              ('monthly', 'auto_monthly'),
            ])
              DropdownMenuItem(value: entry.$1, child: Text(tr(entry.$2))),
          ],
          onChanged: (v) => setState(() => _mode = v ?? 'daily'),
        ),
        if (_mode == 'hours') ...[
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            isExpanded: true,
            itemHeight: null,
            key: const ValueKey('backup-hours'),
            initialValue: _hours,
            decoration: InputDecoration(labelText: tr('ux_backup_hours_label')),
            items: [
              for (var hours = 1; hours <= 24; hours++)
                DropdownMenuItem(
                  value: hours,
                  child: Text(backupHoursLabel(hours)),
                ),
            ],
            onChanged: (hours) => setState(() => _hours = hours ?? 6),
          ),
        ],
        if (_mode == 'weekly') ...[
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            isExpanded: true,
            itemHeight: null,
            initialValue: _weekday,
            decoration: InputDecoration(labelText: tr('auto_weekday')),
            items: [
              for (var i = 1; i <= 7; i++)
                DropdownMenuItem(value: i, child: Text(tr('cal_wd_${i % 7}'))),
            ],
            onChanged: (v) => setState(() => _weekday = v ?? 1),
          ),
        ],
        if (_mode == 'monthly') ...[
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            isExpanded: true,
            itemHeight: null,
            initialValue: _monthDay,
            decoration: InputDecoration(labelText: tr('auto_monthday')),
            items: [
              for (var i = 1; i <= 31; i++)
                DropdownMenuItem(value: i, child: Text('$i')),
            ],
            onChanged: (v) => setState(() => _monthDay = v ?? 1),
          ),
        ],
        if (_mode != 'hours') ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () async {
              final time = await showTimePicker(
                context: context,
                initialTime: _time,
              );
              if (time != null && mounted) setState(() => _time = time);
            },
            icon: const Icon(Icons.schedule),
            label: Text('${tr('auto_time')} · ${_time.format(context)}'),
          ),
        ],
      ],
      if (_step == 2) ...[
        Text(
          tr('auto_password_once'),
          style: TextStyle(color: context.monova.muted),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _password,
          obscureText: !_showPassword,
          autofocus: true,
          enableSuggestions: false,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: tr('backup_pass_label'),
            suffixIcon: IconButton(
              onPressed: () => setState(() => _showPassword = !_showPassword),
              icon: Icon(
                _showPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            ),
          ),
        ),
      ],
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(_error!, style: TextStyle(color: context.monova.expense)),
        ),
      const SizedBox(height: 24),
      Row(
        children: [
          if (_step > 0)
            TextButton(
              onPressed: _busy ? null : () => setState(() => _step--),
              child: Text(MaterialLocalizations.of(context).backButtonTooltip),
            ),
          const Spacer(),
          FilledButton(
            onPressed: _busy ? null : _next,
            child: Text(
              tr(
                _step == 2 || (_step == 1 && widget.hasPassword)
                    ? 'auto_enable'
                    : 'setup_continue',
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
