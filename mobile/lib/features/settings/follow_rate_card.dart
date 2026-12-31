import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n.dart';
import '../../core/social_links.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Settings rows that open MONOVA's Instagram profile and its Google Play listing.
/// Each row appears only once its link is configured in social_links.dart.
class FollowRateCard extends StatelessWidget {
  const FollowRateCard({super.key});

  Future<void> _open(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final rows = <Widget>[
      if (kInstagramUrl.isNotEmpty)
        ListTile(
          leading: Icon(Icons.camera_alt_outlined, color: c.accentStart),
          title: Text(tr('follow_insta_title')),
          subtitle: Text(tr('follow_insta_sub')),
          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
          onTap: () => _open(kInstagramUrl),
        ),
      if (kPlayStoreUrl.isNotEmpty)
        ListTile(
          leading: Icon(Icons.star_outline_rounded, color: c.accentStart),
          title: Text(tr('rate_app_title')),
          subtitle: Text(tr('rate_app_sub')),
          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
          onTap: () => _open(kPlayStoreUrl),
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return MonovaCard(
      padding: EdgeInsets.zero,
      child: Column(children: [for (var i = 0; i < rows.length; i++) ...[if (i > 0) const Divider(height: 1), rows[i]]]),
    );
  }
}
