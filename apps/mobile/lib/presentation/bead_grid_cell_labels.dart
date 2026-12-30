import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Minimum inner cell side (after gap) before attempting a per-cell code label.
const double kMinCellSideForCodeLabel = 10;

/// Smallest rendered font size; below this labels are omitted (unreadable).
const double kMinCellCodeFontSize = 6;

/// Picks black or white text for contrast on [background].
Color contrastingLabelOn(Color background) {
  // Relative luminance (sRGB), coarse threshold tuned for bead swatches.
  final r = background.r;
  final g = background.g;
  final b = background.b;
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
  /// Parent [Transform.scale] applied on top of layout cell size (pinch zoom).
  double visualScale = 1.0,
}) {
  final layoutSide = math.min(innerRect.width, innerRect.height);
  if (layoutSide * visualScale < kMinCellSideForCodeLabel || code.isEmpty) return;

  final fg = contrastingLabelOn(beadColor);
  final scale = visualScale > 0 ? visualScale : 1.0;
  // ~1 screen px inset; shrinks in layout coords when zoomed so fit checks see more room.
  final layoutPad = 1.0 / scale;
  final maxW = innerRect.width - layoutPad * 2;
  final maxH = innerRect.height - layoutPad * 2;
  if (maxW <= 0 || maxH <= 0) return;
  final visualSide = layoutSide * scale;
  // Typography targets on-screen px; canvas text is painted pre-Transform and scaled with cells.
  var visualFontSize = (visualSide * 0.38).clamp(kMinCellCodeFontSize, 14.0);
  double layoutFontSize(double visual) => visual / scale;

  TextPainter layout(double layoutSize) {
    final tp = TextPainter(
      text: TextSpan(
        text: code,
        style: TextStyle(
          color: fg,
          fontSize: layoutSize,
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
    )..layout();
    return tp;
  }

  var tp = layout(layoutFontSize(visualFontSize));
  if (tp.width > maxW || tp.height > maxH) {
    final shrink = math.min(maxW / math.max(tp.width, 1), maxH / math.max(tp.height, 1));
    visualFontSize = (visualFontSize * shrink).clamp(kMinCellCodeFontSize, 14.0);
    tp.dispose();
    tp = layout(layoutFontSize(visualFontSize));
    if (visualFontSize < kMinCellCodeFontSize ||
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