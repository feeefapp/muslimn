import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import 'adaptive.dart';

import 'theme.dart';

/// A page on the kit's [ui.NavigationPage] with Muslimn's backdrop: a soft wash of the primary
/// colour at the top that fades into the page, so no screen is a flat sheet. A page with a picture
/// of its own (Today) passes [background] and the wash steps aside.
class MuslimnPage extends StatelessWidget {
  const MuslimnPage({
    required this.title,
    this.titleDisplay,
    this.subtitle,
    this.leading = const [],
    this.trailing,
    this.bottom,
    this.backTitle,
    this.hideBar = false,
    this.zoomSource,
    this.contentPadding,
    this.contentLabel,
    this.background,
    this.child,
    super.key,
  });

  final String title;
  final ui.TitleDisplay? titleDisplay;
  final Widget? subtitle;
  final List<Widget> leading;
  final Widget? trailing;
  final Widget? bottom;
  final String? backTitle;
  final bool hideBar;
  final String? zoomSource;
  final double? contentPadding;
  final String? contentLabel;
  final Widget? background;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return ui.NavigationPage(
      title: title,
      titleDisplay: titleDisplay,
      subtitle: subtitle,
      leading: leading,
      trailing: trailing,
      bottom: bottom,
      backTitle: backTitle,
      hideBar: hideBar,
      zoomSource: zoomSource,
      contentPadding: contentPadding,
      contentLabel: contentLabel,
      background: background ?? const MuslimnGlow(),
      child: child == null ? null : ReadableColumn(child: child!),
    );
  }
}

/// The wash behind a page: the primary colour strongest at the top edge and in the upper
/// trailing corner, gone before the page's middle.
class MuslimnGlow extends StatelessWidget {
  const MuslimnGlow({this.height = 440, super.key});

  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = c.isDark;
    Color tint(double a) => c.primary.withValues(alpha: a);
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  tint(dark ? 0.26 : 0.16),
                  tint(dark ? 0.08 : 0.05),
                  tint(0),
                ],
                stops: const [0, 0.5, 1],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const AlignmentDirectional(0.85, -1.05),
                radius: 0.95,
                colors: [tint(dark ? 0.30 : 0.20), tint(0)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
