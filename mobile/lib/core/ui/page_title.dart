import 'package:material_ui/material_ui.dart';

/// Give headings room to wrap before fitting them to the toolbar.
/// A long press or hover also shows the full title at the user's text size.
class MonovaPageTitle extends StatelessWidget {
  const MonovaPageTitle(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: text,
      excludeFromSemantics: true,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final base = DefaultTextStyle.of(context).style.merge(style);
          return ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: kToolbarHeight - 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: bounds.maxWidth),
                child: DefaultTextStyle(
                  style: base.copyWith(height: 1.2),
                  child: Text(
                    text,
                    softWrap: true,
                    overflow: TextOverflow.visible,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A floating label can be constrained by a leading icon or a dropdown arrow.
class MonovaFieldLabel extends StatelessWidget {
  const MonovaFieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: text,
    excludeFromSemantics: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(text, maxLines: 1),
    ),
  );
}

/// Keep related fields together when both have room for their labels.
class MonovaFieldPair extends StatelessWidget {
  const MonovaFieldPair({super.key, required this.first, required this.second});
  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < MediaQuery.textScalerOf(context).scale(340)) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 12), second],
        );
      }
      return Row(
        children: [
          Expanded(child: first),
          const SizedBox(width: 12),
          Expanded(child: second),
        ],
      );
    },
  );
}
