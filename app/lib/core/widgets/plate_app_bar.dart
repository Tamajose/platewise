import 'package:material_ui/material_ui.dart';

import '../theme/plate_theme.dart';

/// The top bar: a slightly lifted band with a line under it, so it reads as a
/// bar and not as part of the page, and room at both ends so the logo, back
/// arrow and the language and theme buttons do not touch the window's edge.
class PlateAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PlateAppBar({
    super.key,
    this.title,
    this.leading,
    this.actions = const [],
  });

  final Widget? title;

  /// A button before the title, such as a custom back button. Without one the
  /// bar shows the usual back arrow whenever there is a page to go back to.
  final Widget? leading;
  final List<Widget> actions;

  static const double height = 64;

  @override
  Size get preferredSize => const Size.fromHeight(height + 1);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final wide = MediaQuery.sizeOf(context).width >= 720;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: wide ? 28 : 6),
        child: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          toolbarHeight: height,
          titleSpacing: wide ? 8 : 12,
          leading: leading,
          title: title,
          actions: [
            ...actions,
            SizedBox(width: wide ? 4 : 2),
          ],
        ),
      ),
    );
  }
}
