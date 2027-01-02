import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/workspace.dart';
import '../../core/business/business_profile.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

String businessKindLabel(BusinessKind kind) => switch (kind) {
  BusinessKind.personal => tr('bp_personal'),
  BusinessKind.propertyOwner => tr('bp_property'),
  BusinessKind.hotel => tr('bp_hotel'),
  BusinessKind.restaurant => tr('bp_restaurant'),
  BusinessKind.shop => tr('bp_shop'),
  BusinessKind.organisation => tr('bp_org'),
};

/// Settings row that shows and changes the business type. Changing it only changes what is shown first.
class BusinessTypeRow extends StatefulWidget {
  const BusinessTypeRow({super.key});

  @override
  State<BusinessTypeRow> createState() => _BusinessTypeRowState();
}

class _BusinessTypeRowState extends State<BusinessTypeRow> {
  BusinessKind? _kind;

  @override
  void initState() {
    super.initState();
    BusinessProfileStore.load().then((k) {
      if (mounted) setState(() => _kind = k);
    });
  }

  Future<void> _pick() async {
    final picked = await FormSheet.show<BusinessKind>(
      context,
      title: tr('bp_pick_title'),
      child: BusinessChooser(current: _kind ?? BusinessKind.personal),
    );
    if (picked == null) return;
    await BusinessProfileStore.save(picked);
    if (!mounted) return;
    ProviderScope.containerOf(context, listen: false).invalidate(homeKindProvider);
    setState(() => _kind = picked);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr('bp_saved'))));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return MonovaCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(Icons.storefront_outlined, color: c.muted),
        title: Text(tr('bp_title')),
        subtitle: Text(_kind == null ? '' : businessKindLabel(_kind!)),
        trailing: Icon(Icons.chevron_right_rounded, color: c.muted),
        onTap: _pick,
      ),
    );
  }
}

class BusinessChooser extends StatelessWidget {
  const BusinessChooser({super.key, required this.current});

  final BusinessKind current;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(tr('bp_pick_sub'), style: TextStyle(color: c.muted)),
        ),
        for (final kind in BusinessKind.values)
          ListTile(
            title: Text(businessKindLabel(kind)),
            trailing: kind == current ? Icon(Icons.check_rounded, color: c.income) : null,
            onTap: () => Navigator.of(context).pop(kind),
          ),
      ],
    );
  }
}
