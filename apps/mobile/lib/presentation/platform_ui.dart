import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

bool beadIsIOS(BuildContext context) =>
    Theme.of(context).platform == TargetPlatform.iOS;

/// App bar that reads as native navigation on iOS (Cupertino bar, centered title)
/// and Material elsewhere. Drop-in [PreferredSizeWidget] for [Scaffold.appBar].
class BeadAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BeadAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
  });

  final Widget title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (beadIsIOS(context)) {
      Widget? trailing;
      if (actions != null && actions!.isNotEmpty) {
        trailing = Row(
          mainAxisSize: MainAxisSize.min,
          children: actions!,
        );
      }
      return CupertinoNavigationBar(
        leading: leading,
        automaticallyImplyLeading: automaticallyImplyLeading,
        middle: DefaultTextStyle.merge(
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
          ),
          child: title,
        ),
        trailing: trailing,
        border: null,
        backgroundColor: scheme.surface.withValues(alpha: 0.92),
      );
    }
    return AppBar(
      title: title,
      actions: actions,
      leading: leading,
      automaticallyImplyLeading: automaticallyImplyLeading,
      centerTitle: false,
      scrolledUnderElevation: 2,
    );
  }
}

/// Bottom sheet: Material drag-handle sheet on Android/desktop; rounded
/// Cupertino-style modal on iOS (no Material drag handle).
Future<T?> showBeadModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  if (beadIsIOS(context)) {
    final scheme = Theme.of(context).colorScheme;
    return showCupertinoModalPopup<T>(
      context: context,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        // ListTile and other Material ink widgets need a Material ancestor.
        child: Material(
          color: scheme.surface,
          child: builder(ctx),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    builder: builder,
  );
}

/// Full-screen transparent image preview — fade route on iOS, Material dialog elsewhere.
void showBeadImagePreview(BuildContext context, Widget child) {
  if (beadIsIOS(context)) {
    Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black54,
        pageBuilder: (ctx, _, _) => GestureDetector(
          onTap: () => Navigator.pop(ctx),
          behavior: HitTestBehavior.opaque,
          child: Center(child: child),
        ),
      ),
    );
    return;
  }
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: GestureDetector(
        onTap: () => Navigator.pop(ctx),
        child: child,
      ),
    ),
  );
}

/// Toolbar icon + label (crop tools): Cupertino gray text buttons on iOS.
class BeadToolbarAction extends StatelessWidget {
  const BeadToolbarAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (beadIsIOS(context)) {
      return CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        onPressed: onPressed,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 26, color: scheme.primary),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(foregroundColor: scheme.primary),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}