import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Platform-adaptive segmented control, generic over the value type so the two
/// call sites (generate-mode `GeneratorKind`, crop orientation `bool`) share one
/// code path. iOS renders a `CupertinoSlidingSegmentedControl`; every other
/// platform keeps Material's `SegmentedButton` (unchanged look). Platform is
/// read from `Theme.of(context).platform` so widget tests can override it — never
/// `dart:io Platform` (that's the host OS and isn't test-controllable).
///
/// Values flow identically on both branches: [onChanged] fires with the picked
/// value. Cupertino's `onValueChanged` is nullable (T?), so it falls back to the
/// current [value] to keep the write well-defined.
Widget platformSegment<T extends Object>({
  required BuildContext context,
  required T value,
  required List<(T, String)> options,
  required ValueChanged<T> onChanged,
}) {
  final scheme = Theme.of(context).colorScheme;
  final isDark = scheme.brightness == Brightness.dark;
  if (Theme.of(context).platform == TargetPlatform.iOS) {
    // Unselected track vs sliding thumb must diverge strongly in dark mode
    // (previously both sat near page background).
    final track = isDark
        ? scheme.surfaceContainerHigh
        : scheme.primary.withValues(alpha: 0.12);
    final thumb =
        isDark ? scheme.primaryContainer : scheme.surfaceContainerHighest;
    return CupertinoSlidingSegmentedControl<T>(
      groupValue: value,
      backgroundColor: track,
      thumbColor: thumb,
      children: {
        for (final (v, label) in options)
          v: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              label,
              style: TextStyle(
                color: v == value
                    ? scheme.onPrimaryContainer
                    : scheme.onSurface,
                fontWeight: v == value ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
      },
      onValueChanged: (v) => onChanged(v ?? value),
    );
  }
  return SegmentedButton<T>(
    segments: [
      for (final (v, label) in options)
        ButtonSegment(value: v, label: Text(label)),
    ],
    selected: {value},
    onSelectionChanged: (s) => onChanged(s.first),
  );
}
