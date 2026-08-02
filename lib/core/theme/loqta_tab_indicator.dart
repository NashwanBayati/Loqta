import 'package:flutter/material.dart';
import 'loqta_colors.dart';

class LoqtaTabIndicator extends Decoration {
  final bool isPrimary; // true: orange, false: blue
  final double radius;
  final double thickness;

  const LoqtaTabIndicator({
    this.isPrimary = true,
    this.radius = 8,
    this.thickness = 4,
  });

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) {
    return _LoqtaTabPainter(isPrimary, radius, thickness);
  }
}

class _LoqtaTabPainter extends BoxPainter {
  final bool isPrimary;
  final double radius;
  final double thickness;

  _LoqtaTabPainter(this.isPrimary, this.radius, this.thickness);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration config) {
    final Paint paint = Paint();
    paint.color = isPrimary ? LoqtaColors.orange : LoqtaColors.blue;
    paint.style = PaintingStyle.fill;
    final double width = config.size?.width ?? 0;
    final double left = offset.dx;
    final double top = offset.dy + (config.size?.height ?? 0) - thickness;
    final Rect rect = Rect.fromLTWH(left, top, width, thickness);
    final RRect rRect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawRRect(rRect, paint);
  }
}
