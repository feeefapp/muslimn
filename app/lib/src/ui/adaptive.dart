import 'package:flutter/widgets.dart';

/// How much room the window gives the app. Phones are [compact]; a Mac or Windows window, a tablet or
/// a foldable moves up as it widens. Layout decisions read this, never the platform.
enum WindowForm {
  /// Under 840 logical pixels: one column, the floating tab bar.
  compact,

  /// 840 to 1199: a sidebar beside one readable column.
  medium,

  /// 1200 and wider: sidebar, and screens that have a second pane use it.
  expanded;

  static const mediumFrom = 840.0;
  static const expandedFrom = 1200.0;

  static WindowForm of(double width) => width >= expandedFrom
      ? expanded
      : width >= mediumFrom
      ? medium
      : compact;

  bool get wide => this != compact;
}

extension WindowFormContext on BuildContext {
  /// The form for the window this context is in. Rebuilds when the window is resized.
  WindowForm get form => WindowForm.of(MediaQuery.sizeOf(this).width);
}

/// Keeps text and lists at a readable width in a wide window and centres them; in [WindowForm.compact]
/// it does nothing.
class ReadableColumn extends StatelessWidget {
  const ReadableColumn({required this.child, this.maxWidth = 720, super.key});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    if (!context.form.wide) return child;
    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
