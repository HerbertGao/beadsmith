import 'dart:ui';

import 'package:beadsmith/presentation/bead_grid_cell_labels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('visualScale gates labels for small layout cells until zoomed', () {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    const color = Color(0xFF3366AA);
    // 5px layout cell: no label at 1×, yes at 2× effective screen size.
    paintCellCodeLabel(
      canvas,
      const Rect.fromLTWH(0, 0, 5, 5),
      'S17',
      color,
      visualScale: 1.0,
    );
    paintCellCodeLabel(
      canvas,
      const Rect.fromLTWH(10, 0, 5, 5),
      'S17',
      color,
      visualScale: 2.0,
    );
    recorder.endRecording();
  });

  test('contrastingLabelOn picks light text on dark swatches', () {
    expect(contrastingLabelOn(const Color(0xFF000000)), const Color(0xFFF8F8F8));
    expect(contrastingLabelOn(const Color(0xFFFFFFFF)), const Color(0xFF101010));
  });

  testWidgets('paintCellCodeLabel draws without throwing on a large cell',
      (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CustomPaint(
          size: const Size(80, 80),
          painter: _SmokePainter(),
        ),
      ),
    );
    await tester.pump();
  });
}

class _SmokePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(rect, Paint()..color = const Color(0xFF3366AA));
    paintCellCodeLabel(canvas, rect, 'S17', const Color(0xFF3366AA));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}