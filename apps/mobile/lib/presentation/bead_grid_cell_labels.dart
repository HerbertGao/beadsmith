import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart';

/// Minimum inner cell side (after gap) before attempting a per-cell code label.
const double kMinCellSideForCodeLabel = 10;

/// Smallest rendered font size; below this labels are omitted (unreadable).
const double kMinCellCodeFontSize = 6;

/// Picks black or white text for contrast on [background].
Color contrastingLabelOn(Color background) {
  // Relative luminance (sRGB), coarse threshold tuned for bead swatches.
  final r = background.red / 255.0;
  final g = background.green / 255.0;
  final b = background.blue / 255.0;
  final lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  return lum > 0.52 ? const Color(0xFF101010) : const Color(0xFFF8F8F8);
}

/// Draws [code] centered in [innerRect] when it fits; otherwise skips.
void paintCellCodeLabel(
  Canvas canvas,
  Rect innerRect,
  String code,
  Color beadColor, {
  bool monospace = true,
}) {
  final side = math.min(innerRect.width, innerRect.height);
  if (side < kMinCellSideForCodeLabel || code.isEmpty) return;

  final fg = contrastingLabelOn(beadColor);
  final pad = 1.0;
  final maxW = innerRect.width - pad * 2;
  final maxH = innerRect.height - pad * 2;
  if (maxW <= 0 || maxH <= 0) return;

  var fontSize = (side * 0.38).clamp(kMinCellCodeFontSize, 14.0);
  TextPainter layout(double size) {
    final tp = TextPainter(
      text: TextSpan(
        text: code,
        style: TextStyle(
          color: fg,
          fontSize: size,
          fontWeight: FontWeight.w700,
          height: 1.0,
          fontFamily: monospace ? 'monospace' : null,
          shadows: const [
            Shadow(offset: Offset(0.4, 0.4), blurRadius: 0.5, color: Color(0x88000000)),
            Shadow(offset: Offset(-0.4, -0.4), blurRadius: 0.5, color: Color(0x66FFFFFF)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxW);
    return tp;
  }

  var tp = layout(fontSize);
  if (tp.width > maxW || tp.height > maxH) {
    final shrink = math.min(maxW / math.max(tp.width, 1), maxH / math.max(tp.height, 1));
    fontSize = (fontSize * shrink).clamp(kMinCellCodeFontSize, 14.0);
    tp.dispose();
    tp = layout(fontSize);
    if (fontSize < kMinCellCodeFontSize ||
        tp.width > maxW ||
        tp.height > maxH) {
      tp.dispose();
      return;
    }
  }

  final offset = Offset(
    innerRect.left + (innerRect.width - tp.width) / 2,
    innerRect.top + (innerRect.height - tp.height) / 2,
  );
  tp.paint(canvas, offset);
  tp.dispose();
}