import 'package:material_ui/material_ui.dart';

import 'api_client.dart';
import 'theme.dart';
import 'i18n.dart';

/// A surface card with the MONOVA border and radius. Use for every grouped block so spacing stays consistent.
class MonovaCard extends StatelessWidget {
  const MonovaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final content = Padding(padding: padding, child: child);
    final radius = BorderRadius.circular(20);
    final fill = gradient;
    // Android can drop the entire shader paint, including its base color.
    // Use a solid accent for balance cards on that renderer.
    final solid =
        Theme.of(context).platform == TargetPlatform.android && fill == c.hero;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill == null ? c.cardFill : fill.colors.first,
        gradient: solid ? null : fill,
        borderRadius: radius,
        border: Border.all(color: fill == null ? c.border : Colors.transparent),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: onTap == null
              ? content
              : InkWell(
                  borderRadius: radius,
                  onTap: onTap,
                  hoverColor: c.accentStart.withValues(alpha: 0.08),
                  focusColor: c.accentStart.withValues(alpha: 0.12),
                  child: content,
                ),
        ),
      ),
    );
  }
}

/// A grid where every tile has exactly the same width and height. The column count follows the width,
/// and a short last row keeps empty slots so no tile grows to fill the gap.
class EqualTileGrid extends StatelessWidget {
  const EqualTileGrid({
    super.key,
    required this.children,
    this.minTileWidth = 150,
    this.tileHeight = 120,
    this.gap = 12,
  });

  final List<Widget> children;
  final double minTileWidth;
  /// Leave null when translated content determines each tile height.
  final double? tileHeight;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        var cols = ((available + gap) / (minTileWidth + gap)).floor();
        if (cols < 1) cols = 1;
        final rows = <Widget>[];
        for (var start = 0; start < children.length; start += cols) {
          final end = start + cols < children.length
              ? start + cols
              : children.length;
          rows.add(
            Padding(
              padding: EdgeInsets.only(bottom: gap),
              child: Row(
                children: [
                  for (var i = 0; i < cols; i++) ...[
                    if (i > 0) SizedBox(width: gap),
                    Expanded(
                      child: SizedBox(
                        height: tileHeight == null ? null :
                            tileHeight! *
                            MediaQuery.textScalerOf(context).scale(14) /
                            14,
                        child: i < end - start
                            ? children[start + i]
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              action!,
              style: TextStyle(
                color: context.monova.accentStart,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Center(
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                gradient: c.aurora,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: c.onAccent, size: 34),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: TextStyle(color: c.muted),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: Text(actionLabel!, textAlign: TextAlign.center)),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final message = tr('ux_load_help');
    return EmptyState(
      icon: Icons.cloud_off_rounded,
      title: tr('ux_load_failed'),
      message: message,
      actionLabel: tr('auto_retry'),
      onAction: onRetry,
    );
  }
}

/// Shows a spinner, an error with retry, or the child, for an AsyncValue-like load.
class LoadingBox extends StatelessWidget {
  const LoadingBox({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(48),
    child: Center(child: CircularProgressIndicator()),
  );
}

/// A bottom sheet frame with a title, a drag handle and safe bottom padding. All forms use it.
class FormSheet extends StatelessWidget {
  const FormSheet({
    super.key,
    required this.title,
    required this.child,
    this.asDialog = false,
  });

  final String title;
  final Widget child;

  /// True when shown as a centred card on wide screens: rounded on all corners, no drag handle.
  final bool asDialog;

  /// Phones get a bottom sheet. Wide screens (web, desktop) get a card centred near the top of the window,
  /// which is where people expect a form to appear on a computer.
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required Widget child,
  }) {
    final size = MediaQuery.sizeOf(context);
    if (size.width >= 900) {
      return showDialog<T>(
        context: context,
        barrierDismissible: false,
        builder: (_) => Dialog(
          alignment: Alignment.topCenter,
          insetPadding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 560,
              maxHeight: size.height - 80,
            ),
            child: FormSheet(title: title, asDialog: true, child: child),
          ),
        ),
      );
    }
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FormSheet(title: title, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Container(
      decoration: BoxDecoration(
        color: c.raised,
        borderRadius: asDialog
            ? BorderRadius.circular(24)
            : const BorderRadius.vertical(top: Radius.circular(28)),
        border: asDialog ? Border.all(color: c.border) : null,
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom:
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom +
            20,
      ),
      child: Material(
        color: Colors.transparent,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!asDialog)
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              SizedBox(height: asDialog ? 4 : 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(context)
                        .closeButtonTooltip,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _UnsavedGuard(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

final _actionsInFlight = Expando<bool>();

/// Runs one save at a time for a form, and shows its result in the chosen language.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  if (_actionsInFlight[context] == true) return false;
  _actionsInFlight[context] = true;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(success ?? tr('ux_saved'))));
    }
    return true;
  } on ApiException catch (e) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
    return false;
  } catch (_) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(tr('auth_generic_error'))));
    }
    return false;
  } finally {
    _actionsInFlight[context] = false;
  }
}

/// Coloured amount text. Income is green, expenses rose, neutral is ink.
class AmountText extends StatelessWidget {
  const AmountText(
    this.text, {
    super.key,
    this.tone = AmountTone.neutral,
    this.size = 16,
  });

  final String text;
  final AmountTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final color = switch (tone) {
      AmountTone.income => c.income,
      AmountTone.expense => c.expense,
      AmountTone.warning => c.warning,
      AmountTone.neutral => c.ink,
    };
    return Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

enum AmountTone { neutral, income, expense, warning }

/// Thin progress bar in the accent gradient, coloured by status when given.
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, this.color});

  final double value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final fraction = (value / 100).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LinearProgressIndicator(
        value: fraction,
        minHeight: 8,
        backgroundColor: c.border,
        color: color ?? c.accentStart,
      ),
    );
  }
}

/// Watches the text typed in a form. Closing the form while text has changed asks first: Stay, or Discard.
/// Changes made only with dropdowns, switches or date pickers are not counted.
class _UnsavedGuard extends StatefulWidget {
  const _UnsavedGuard({required this.child});

  final Widget child;

  @override
  State<_UnsavedGuard> createState() => _UnsavedGuardState();
}

class _UnsavedGuardState extends State<_UnsavedGuard> {
  /// The text as it was when the form opened, taken after its first frame so prefilled values count as saved.
  List<String>? _initial;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initial = _typedText();
    });
  }

  /// Every text field's text under this guard, in screen order.
  List<String> _typedText() {
    final out = <String>[];
    void visit(Element e) {
      final w = e.widget;
      if (w is EditableText) out.add(w.controller.text);
      e.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
    return out;
  }

  bool get _hasUnsavedChanges {
    final initial = _initial;
    if (initial == null) return false;
    final now = _typedText();
    if (now.length != initial.length) return true;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != initial[i]) return true;
    }
    return false;
  }

  Future<void> _close() async {
    if (!_hasUnsavedChanges) {
      Navigator.of(context).pop();
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('unsaved_title')),
        content: Text(tr('unsaved_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('unsaved_stay')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('unsaved_discard')),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: widget.child,
    );
  }
}

/// Asks before a delete or a bulk change. Returns true only when the user confirms.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Shows a message as a dialog. Used where a snackbar would be hidden behind an open form sheet (for example, contacts access).
Future<void> showContactsProblem(BuildContext context, String message) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('fin_tools_contacts')),
      content: Text(message),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr('grp_ok')),
        ),
      ],
    ),
  );
}

/// The error line under a form. It always keeps its height, so the buttons below do not jump when a message
/// appears or goes away. Pass null when there is no error.
class FormErrorLine extends StatelessWidget {
  const FormErrorLine(this.message, {super.key, this.gap = 10});

  final String? message;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    // Two lines tall, so a one- or two-line message does not push the buttons below it down.
    return Padding(
      padding: EdgeInsets.only(top: gap),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Align(
          alignment: Alignment.topLeft,
          child: Text(
            message ?? ' ',
            style: TextStyle(color: c.expense, height: 1.4),
          ),
        ),
      ),
    );
  }
}

/// Reserve space for the primary action so it cannot cover a row or its menu.
class PageActionBar extends StatelessWidget {
  const PageActionBar({
    super.key,
    this.backgroundColor,
    this.foregroundColor,
    required this.onPressed,
    required this.icon,
    required this.label,
  });

  final Color? backgroundColor;
  final Color? foregroundColor;
  final VoidCallback? onPressed;
  final Widget icon;
  final Widget label;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: backgroundColor,
                foregroundColor: foregroundColor,
              ),
              onPressed: onPressed,
              icon: icon,
              label: label,
            ),
          ),
        ),
      ),
    );
  }
}
