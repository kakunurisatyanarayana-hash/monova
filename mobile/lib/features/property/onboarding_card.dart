import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/cloud_sync.dart';
import '../../core/hostel_publish.dart';
import '../../core/i18n.dart';
import '../../core/property_store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// A checklist for a new owner: property, rooms, tenants, direct complaints, and sign-in.
/// It hides itself once every step is done.
class OnboardingCard extends StatefulWidget {
  const OnboardingCard({
    super.key,
    required this.book,
    required this.onAddProperty,
  });

  final PropertyBook book;
  final VoidCallback onAddProperty;

  @override
  State<OnboardingCard> createState() => _OnboardingCardState();
}

class _OnboardingCardState extends State<OnboardingCard> {
  bool _hostelOn = false;

  @override
  void initState() {
    super.initState();
    _checkHostel();
  }

  Future<void> _checkHostel() async {
    if (widget.book.properties.isEmpty) return;
    final code = await HostelPublish.codeFor(widget.book.properties.first.id);
    if (mounted) setState(() => _hostelOn = code != null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final book = widget.book;
    final firstId = book.properties.isEmpty ? null : book.properties.first.id;
    final steps = <_Step>[
      _Step(
        tr('prop_add_property'),
        firstId != null,
        widget.onAddProperty,
        tr('propui_step_property_hint'),
      ),
      _Step(
        tr('propui_step_rooms_label'),
        book.rooms.isNotEmpty,
        firstId == null ? null : () => context.push('/property/$firstId'),
        tr('propui_step_rooms_hint'),
      ),
      _Step(
        tr('propui_step_tenants_label'),
        book.persons.any((p) => !p.isOwner),
        firstId == null ? null : () => context.push('/property/$firstId'),
        tr('propui_step_tenants_hint'),
      ),
      _Step(
        tr('propui_step_form_label'),
        _hostelOn,
        firstId == null ? null : () => context.push('/property/$firstId/hub'),
        tr('propui_step_form_hint'),
      ),
      _Step(
        tr('propui_step_signin_label'),
        OwnerAccount.user?.emailVerified ?? false,
        () => context.push('/owner-account'),
        tr('propui_step_signin_hint'),
      ),
    ];
    final done = steps.where((s) => s.done).length;
    if (done == steps.length) return const SizedBox.shrink();
    return MonovaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            trf('propui_onb_title', {'done': done, 'total': steps.length}),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          for (final s in steps)
            InkWell(
              onTap: s.done ? null : s.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      s.done
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: s.done ? c.income : c.muted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.label,
                            style: TextStyle(
                              color: s.done ? c.muted : c.ink,
                              decoration: s.done
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          if (!s.done)
                            Text(
                              s.detail,
                              style: TextStyle(color: c.muted, fontSize: 12),
                            ),
                        ],
                      ),
                    ),
                    if (!s.done && s.onTap != null)
                      Icon(Icons.chevron_right_rounded, color: c.muted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Step {
  const _Step(this.label, this.done, this.onTap, this.detail);

  final String label;
  final bool done;
  final VoidCallback? onTap;
  final String detail;
}
