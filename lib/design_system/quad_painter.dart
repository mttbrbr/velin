import 'package:flutter/material.dart';

class QuadPainter extends CustomPainter {
  const QuadPainter({required this.points, required this.color});
  final List<Offset> points;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (points.length != 4) return;
    final path = Path()
      ..moveTo(points[0].dx * size.width, points[0].dy * size.height);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx * size.width, point.dy * size.height);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black54
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(QuadPainter oldDelegate) =>
      points != oldDelegate.points || color != oldDelegate.color;
}
