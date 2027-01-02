import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/backup_restore.dart';
import '../../core/business/business_profile.dart';
import '../settings/business_type_row.dart';
import '../../core/data_revision.dart';
import '../../core/i18n.dart';
import '../../core/record_book.dart';
import '../../core/widgets.dart';
import '../../core/workspace.dart';
import '../desk/live_host.dart';

String bookLabel(RecordBook book) => tr(switch (book) {
  RecordBook.original => 'book_original',
  RecordBook.business => 'book_business',
  RecordBook.personal => 'ws_personal',
});

class BookPicker extends ConsumerWidget {
  const BookPicker({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = RecordBook.current;
    return TextButton.icon(
      icon: const Icon(Icons.menu_book_outlined, size: 18),
      label: Text('${bookLabel(current)}  ▾'),
      onPressed: () async {
        final selected = await FormSheet.show<RecordBook>(
          context,
          title: tr('book_pick'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('book_help')),
              for (final book in RecordBook.values)
                ListTile(
                  leading: Icon(switch (book) {
                    RecordBook.original => Icons.history,
                    RecordBook.personal => Icons.person_outline,
                    RecordBook.business => Icons.storefront_outlined,
                  }),
                  title: Text(bookLabel(book)),
                  trailing: book == current ? const Icon(Icons.check) : null,
                  onTap: () =>
                      Navigator.of(context, rootNavigator: true).pop(book),
                ),
              Text(
                tr('book_local'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        );
        if (!context.mounted || selected == null || selected == current) return;
        try {
          if (BackupRestore.busy.value) throw StateError('restore');
          if (selected == RecordBook.business &&
              !await selected.run(BusinessProfileStore.isChosen)) {
            if (!context.mounted) return;
            final kind = await FormSheet.show<BusinessKind>(
              context,
              title: tr('bp_pick_title'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final option in BusinessKind.values)
                    if (option != BusinessKind.personal)
                      ListTile(
                        title: Text(businessKindLabel(option)),
                        onTap: () => Navigator.of(
                          context,
                          rootNavigator: true,
                        ).pop(option),
                      ),
                ],
              ),
            );
            if (kind == null || !context.mounted) return;
            await selected.run(() => BusinessProfileStore.save(kind));
          }
          if (!context.mounted || BackupRestore.busy.value) return;
          await selected.activate();
          TeamSession.instance.leave();
          markDataChanged();
          if (!context.mounted) return;
          ref.invalidate(workspaceKeyProvider);
          ref.invalidate(workspaceProvider);
          ref.invalidate(homeKindProvider);
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(tr('trade_retry'))));
          }
        }
      },
    );
  }
}
