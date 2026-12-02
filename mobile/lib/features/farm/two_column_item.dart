import 'package:flutter/widgets.dart';

/// One section of a form. On a phone it fills the row. On a wide screen two sections sit side by side,
/// so the form uses the width instead of one narrow column.
class TwoColumnItem extends StatelessWidget {
  const TwoColumnItem({super.key, required this.child});

  final Widget child;

  /// Below this width there is only one column.
  static const breakpoint = 640.0;

  /// Space between the two columns. Must match the Wrap spacing that holds the items.
  static const gap = 12.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= breakpoint;
        final width = wide ? (constraints.maxWidth - gap) / 2 : constraints.maxWidth;
        return SizedBox(width: width, child: child);
      },
    );
  }
}
