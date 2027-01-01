import 'package:material_ui/material_ui.dart';

import '../../core/duplicate_review.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class DuplicateReviewScreen extends StatefulWidget {
  const DuplicateReviewScreen({super.key, this.scan = reviewLocalRecords});
  final Future<List<ReviewSection>> Function() scan;
  @override
  State<DuplicateReviewScreen> createState() => _DuplicateReviewScreenState();
}

class _DuplicateReviewScreenState extends State<DuplicateReviewScreen> {
  late Future<List<ReviewSection>> report = widget.scan();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: MonovaPageTitle(tr('review_duplicates')),
      actions: [
        IconButton(
          tooltip: tr('auto_retry'),
          icon: const Icon(Icons.refresh),
          onPressed: () => setState(() => report = widget.scan()),
        ),
      ],
    ),
    body: FutureBuilder<List<ReviewSection>>(
      future: report,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorState(
            error: snapshot.error!,
            onRetry: () => setState(() => report = widget.scan()),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const LoadingBox();
        }
        final sections = snapshot.requireData;
        final compact =
            MediaQuery.sizeOf(context).width <
            MediaQuery.textScalerOf(context).scale(420);
        final count = sections.fold<int>(0, (n, s) => n + s.groups.length);
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(tr('review_scope')),
                const SizedBox(height: 16),
                Text(
                  '${tr('review_matches')} · $count',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                for (final s in sections)
                  Card(
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                      enabled: s.groups.isNotEmpty,
                      leading: compact
                          ? null
                          : Icon(
                              s.failed
                                  ? Icons.error_outline
                                  : s.groups.isEmpty
                                  ? Icons.check_circle_outline
                                  : Icons.content_copy,
                            ),
                      title: Text(
                        tr(s.title),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        s.failed
                            ? tr('ux_load_failed')
                            : '${tr('review_checked')} ${s.checked} · ${tr('review_matches')} ${s.groups.length}',
                      ),
                      showTrailingIcon: s.groups.isNotEmpty,
                      trailing: s.failed
                          ? Icon(
                              Icons.error_outline,
                              color: Theme.of(context).colorScheme.error,
                            )
                          : null,
                      children: [
                        for (final group in s.groups.values)
                          ListTile(
                            title: Text(group.toSet().join('\n')),
                            subtitle: Text('× ${group.length}'),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
