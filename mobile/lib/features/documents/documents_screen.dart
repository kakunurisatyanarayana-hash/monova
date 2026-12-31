import 'package:material_ui/material_ui.dart';

import '../../core/attachments.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'attachments_panel.dart';
import '../../core/i18n.dart';

/// Documents that are not tied to one purchase: an insurance paper, an invoice, a bill, a certificate.
class DocumentsScreen extends StatelessWidget {
  const DocumentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('doc_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Text(
              tr('doc_intro'),
              style: TextStyle(color: c.muted, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
          AttachmentsPanel(ownerId: noOwner, kind: 'document', emptyText: tr('doc_empty')),
        ],
      ),
    );
  }
}
