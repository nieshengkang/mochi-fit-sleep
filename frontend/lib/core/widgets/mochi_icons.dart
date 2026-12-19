import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Hand-crafted 32x32 duotone line-art icons matching the visual delivery spec.
enum MochiIconName {
  home,
  step,
  moon,
  sun,
  morning,
  tee,
  hanger,
  book,
  saved,
  shield,
  terms,
  dayNight,
  timer,
  alarm,
  stars,
  back,
  play,
  pause,
  stopSquare,
  check,
}

class MochiIcon extends StatelessWidget {
  const MochiIcon(
    this.name, {
    super.key,
    this.size = 24,
    this.inkColor,
    this.paperColor,
    this.honeyColor,
    this.irisColor,
    this.mintColor,
    this.skyColor,
    this.hangerStarColor,
    this.semanticLabel,
  });

  final MochiIconName name;
  final double size;
  final Color? inkColor;
  final Color? paperColor;
  final Color? honeyColor;
  final Color? irisColor;
  final Color? mintColor;
  final Color? skyColor;
  final Color? hangerStarColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = inkColor ?? (isDark ? const Color(0xFFE1E7FF) : const Color(0xFF302C32));
    final paper = paperColor ?? (isDark ? const Color(0xFF303955) : const Color(0xFFFFFDF8));
    final honey = honeyColor ?? (isDark ? const Color(0xFFFFCB62) : const Color(0xFFFFBD53));
    final iris = irisColor ?? (isDark ? const Color(0xFFCAB7FF) : const Color(0xFFC8B7FA));
    final mint = mintColor ?? (isDark ? const Color(0xFF31856D) : const Color(0xFF87D9BE));
    final sky = skyColor ?? (isDark ? const Color(0xFF40729D) : const Color(0xFFA9D1F6));
    final hStar = hangerStarColor ?? (isDark ? const Color(0xFFFFB64D) : const Color(0xFFDF850D));

    final widget = CustomPaint(
      size: Size.square(size),
      painter: _MochiIconPainter(
        name: name,
        ink: ink,
        paper: paper,
        honey: honey,
        iris: iris,
        mint: mint,
        sky: sky,
        hangerStar: hStar,
        strokeWidth: size >= 32 ? 1.85 : (size >= 23 ? 2.05 : 2.25),
      ),
    );
    if (semanticLabel != null) {
      return Semantics(label: semanticLabel, child: widget);
    }
    return ExcludeSemantics(child: widget);
  }
}

class _MochiIconPainter extends CustomPainter {
  const _MochiIconPainter({
    required this.name,
    required this.ink,
    required this.paper,
    required this.honey,
    required this.iris,
    required this.mint,
    required this.sky,
    required this.hangerStar,
    required this.strokeWidth,
  });

  final MochiIconName name;
  final Color ink;
  final Color paper;
  final Color honey;
  final Color iris;
  final Color mint;
  final Color sky;
  final Color hangerStar;
  final double strokeWidth;

  Paint _strokePaint([Color? color, double? width]) {
    return Paint()
      ..color = color ?? ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = width ?? strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
  }

  Paint _fillPaint(Color color) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.fill;
  }

  void _drawStar(Canvas canvas, double cx, double cy, double r, Color color) {
    final path = Path()
      ..moveTo(0, -1)
      ..cubicTo(0.13, -0.32, 0.27, -0.19, 1, 0)
      ..cubicTo(0.26, 0.17, 0.13, 0.29, 0, 1)
      ..cubicTo(-0.14, 0.31, -0.28, 0.17, -1, 0)
      ..cubicTo(-0.31, -0.17, -0.13, -0.3, 0, -1)
      ..close();
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(r, r);
    canvas.drawPath(path, _fillPaint(color));
    canvas.restore();
  }

  void _drawFilledStroked(Canvas canvas, Path path, Color fill, {double? w}) {
    if (fill.a > 0) {
      canvas.drawPath(path, _fillPaint(fill));
    }
    canvas.drawPath(path, _strokePaint(ink, w));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = name == MochiIconName.check
        ? size.width / 16.0
        : (name == MochiIconName.back ||
                name == MochiIconName.play ||
                name == MochiIconName.pause ||
                name == MochiIconName.stopSquare)
            ? size.width / 24.0
            : size.width / 32.0;

    canvas.save();
    canvas.scale(scale, scale);

    switch (name) {
      case MochiIconName.back:
        final p = Path()
          ..moveTo(15, 18)
          ..lineTo(9, 12)
          ..lineTo(15, 6);
        canvas.drawPath(p, _strokePaint(ink, 2.4));
        break;
      case MochiIconName.check:
        final p = Path()
          ..moveTo(3.5, 8.5)
          ..lineTo(6.5, 11.5)
          ..lineTo(12.5, 4.5);
        canvas.drawPath(p, _strokePaint(ink, 2.6));
        break;
      case MochiIconName.play:
        final p = Path()
          ..moveTo(7.5, 5.2)
          ..cubicTo(7.5, 4.3, 8.5, 3.8, 9.2, 4.3)
          ..lineTo(19.2, 11.1)
          ..cubicTo(19.9, 11.6, 19.9, 12.5, 19.2, 13.0)
          ..lineTo(9.2, 19.8)
          ..cubicTo(8.5, 20.3, 7.5, 19.8, 7.5, 18.9)
          ..close();
        canvas.drawPath(p, _fillPaint(ink));
        break;
      case MochiIconName.pause:
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(6.5, 5, 4, 14), const Radius.circular(1.6)),
          _fillPaint(ink),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(13.5, 5, 4, 14), const Radius.circular(1.6)),
          _fillPaint(ink),
        );
        break;
      case MochiIconName.stopSquare:
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(6, 6, 12, 12), const Radius.circular(2.5)),
          _fillPaint(ink),
        );
        break;
      case MochiIconName.home:
        final wall = Path()
          ..moveTo(5.4, 13.2)
          ..lineTo(5.4, 25.2)
          ..cubicTo(5.4, 26.7, 6.3, 27.6, 8.0, 27.6)
          ..lineTo(24.0, 27.6)
          ..cubicTo(25.7, 27.6, 26.6, 26.7, 26.6, 25.2)
          ..lineTo(26.6, 13.2)
          ..lineTo(16.0, 5.5)
          ..close();
        _drawFilledStroked(canvas, wall, paper);
        final door = Path()
          ..moveTo(12, 27.6)
          ..lineTo(12, 21.6)
          ..arcToPoint(const Offset(20, 21.6), radius: const Radius.circular(4), clockwise: true)
          ..lineTo(20, 27.6)
          ..close();
        _drawFilledStroked(canvas, door, honey);
        final roof = Path()
          ..moveTo(2.4, 12.9)
          ..lineTo(13.7, 4.0)
          ..quadraticBezierTo(16.0, 2.2, 18.3, 4.0)
          ..lineTo(29.6, 12.9)
          ..lineTo(27.1, 16.1)
          ..lineTo(16.0, 7.5)
          ..lineTo(4.9, 16.1)
          ..close();
        _drawFilledStroked(canvas, roof, honey);
        break;
      case MochiIconName.step:
        final body = Path()
          ..moveTo(5.3, 10.1)
          ..quadraticBezierTo(5.7, 8.3, 7.5, 9.3)
          ..cubicTo(10.3, 11.4, 13.2, 11.4, 14.8, 8.3)
          ..lineTo(15.6, 6.7)
          ..quadraticBezierTo(16.3, 5.1, 17.7, 6.8)
          ..lineTo(22.0, 11.9)
          ..cubicTo(23.6, 13.6, 25.4, 14.1, 27.6, 14.8)
          ..quadraticBezierTo(30.3, 15.7, 30.3, 19.2)
          ..lineTo(27.6, 21.2)
          ..lineTo(4.3, 24.9)
          ..close();
        _drawFilledStroked(canvas, body, paper);
        final patch = Path()
          ..moveTo(6.1, 10.9)
          ..cubicTo(8.1, 12.5, 9.3, 12.9, 10.6, 13.1)
          ..lineTo(14.2, 18.2)
          ..lineTo(17.8, 20.3)
          ..lineTo(5.2, 23.0)
          ..close();
        if (honey.a > 0) canvas.drawPath(patch, _fillPaint(honey));
        final laces = Path()
          ..moveTo(19.2, 9.2)
          ..lineTo(16.2, 11.7)
          ..moveTo(22.3, 12.6)
          ..lineTo(19.4, 15.1)
          ..moveTo(1.6, 15.2)
          ..lineTo(8.3, 14.3)
          ..moveTo(2.0, 19.0)
          ..lineTo(6.3, 18.4);
        canvas.drawPath(laces, _strokePaint());
        final sole = Path()
          ..moveTo(4.0, 23.0)
          ..quadraticBezierTo(7.1, 22.8, 12.1, 21.3)
          ..cubicTo(18.0, 19.7, 23.3, 19.7, 30.1, 18.3)
          ..cubicTo(30.7, 21.4, 29.6, 23.6, 25.6, 24.2)
          ..lineTo(6.1, 27.3)
          ..quadraticBezierTo(3.0, 28.0, 3.1, 25.0)
          ..quadraticBezierTo(3.1, 23.5, 4.0, 23.0)
          ..close();
        _drawFilledStroked(canvas, sole, honey);
        break;
      case MochiIconName.moon:
        final crescent = Path()
          ..moveTo(24.9, 21.5)
          ..cubicTo(15.0, 23.7, 8.1, 14.3, 13.2, 4.0)
          ..cubicTo(6.0, 5.0, 1.8, 12.9, 4.0, 19.5)
          ..cubicTo(7.4, 29.6, 20.4, 30.8, 24.9, 21.5)
          ..close();
        _drawFilledStroked(canvas, crescent, honey);
        final starPath = Path()
          ..moveTo(22.5, 3.4)
          ..cubicTo(23.2, 8.1, 24.3, 9.4, 28.7, 10.2)
          ..cubicTo(24.3, 11.0, 23.2, 12.3, 22.5, 17.0)
          ..cubicTo(21.8, 12.3, 20.7, 11.0, 16.3, 10.2)
          ..cubicTo(20.7, 9.4, 21.8, 8.1, 22.5, 3.4)
          ..close();
        _drawFilledStroked(canvas, starPath, iris, w: 1.7);
        break;
      case MochiIconName.sun:
        canvas.drawCircle(const Offset(16, 16), 7.8, _fillPaint(honey));
        canvas.drawCircle(const Offset(16, 16), 7.8, _strokePaint());
        final rays = Path()
          ..moveTo(16, 2)..lineTo(16, 4.5)
          ..moveTo(16, 27.5)..lineTo(16, 30)
          ..moveTo(2, 16)..lineTo(4.5, 16)
          ..moveTo(27.5, 16)..lineTo(30, 16)
          ..moveTo(6, 6)..lineTo(7.9, 7.9)
          ..moveTo(24.1, 24.1)..lineTo(26, 26)
          ..moveTo(26, 6)..lineTo(24.1, 7.9)
          ..moveTo(7.9, 24.1)..lineTo(6, 26);
        canvas.drawPath(rays, _strokePaint());
        break;
      case MochiIconName.dayNight:
        final rays = Path()
          ..moveTo(16, 2)..lineTo(16, 5)
          ..moveTo(16, 27)..lineTo(16, 30)
          ..moveTo(2, 16)..lineTo(5, 16)
          ..moveTo(27, 16)..lineTo(30, 16)
          ..moveTo(6, 6)..lineTo(8.2, 8.2)
          ..moveTo(23.8, 23.8)..lineTo(26, 26)
          ..moveTo(6, 26)..lineTo(8.2, 23.8)
          ..moveTo(23.8, 8.2)..lineTo(26, 6);
        canvas.drawPath(rays, _strokePaint());
        canvas.drawCircle(const Offset(16, 16), 9, _fillPaint(honey));
        canvas.drawCircle(const Offset(16, 16), 9, _strokePaint());
        final halfMoon = Path()
          ..moveTo(16.6, 7)
          ..arcToPoint(const Offset(16.6, 25), radius: const Radius.circular(9), clockwise: true)
          ..cubicTo(11.4, 21.8, 11.4, 10.2, 16.6, 7)
          ..close();
        _drawFilledStroked(canvas, halfMoon, iris, w: 1.7);
        _drawStar(canvas, 18.9, 15.7, 3.9, paper);
        break;
      case MochiIconName.morning:
        final card = RRect.fromRectAndRadius(
          const Rect.fromLTRB(4.2, 6.3, 27.7, 27.6),
          const Radius.circular(4.1),
        );
        canvas.drawRRect(card, _fillPaint(paper));
        final header = RRect.fromRectAndCorners(
          const Rect.fromLTRB(5.3, 7.4, 26.6, 11.9),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        );
        canvas.drawRRect(header, _fillPaint(mint));
        canvas.drawRRect(card, _strokePaint());
        canvas.drawPath(
          Path()
            ..moveTo(10, 3.6)..lineTo(10, 8.9)
            ..moveTo(22, 3.6)..lineTo(22, 8.9)
            ..moveTo(4.6, 12.3)..lineTo(27.3, 12.3),
          _strokePaint(),
        );
        final sunArc = Path()
          ..moveTo(11, 22.5)
          ..arcToPoint(const Offset(21, 22.5), radius: const Radius.circular(5), clockwise: true);
        _drawFilledStroked(canvas, sunArc, honey);
        canvas.drawPath(
          Path()
            ..moveTo(8.4, 22.8)..lineTo(23.6, 22.8)
            ..moveTo(16, 15.1)..lineTo(16, 15.45)
            ..moveTo(9.6, 17.2)..lineTo(10, 17.6)
            ..moveTo(22.4, 17.2)..lineTo(22, 17.6),
          _strokePaint(ink, 1.65),
        );
        break;
      case MochiIconName.tee:
        final shirt = Path()
          ..moveTo(11.2, 5.1)
          ..quadraticBezierTo(15.9, 6.2, 20.8, 5.1)
          ..lineTo(25.5, 7.2)
          ..quadraticBezierTo(26.7, 7.7, 27.4, 9.0)
          ..lineTo(29.9, 14.1)
          ..quadraticBezierTo(30.4, 15.2, 29.3, 15.7)
          ..lineTo(23.9, 17.8)
          ..lineTo(24.1, 25.9)
          ..quadraticBezierTo(24.1, 27.4, 22.5, 27.5)
          ..lineTo(9.6, 27.5)
          ..quadraticBezierTo(8.0, 27.5, 8.0, 25.9)
          ..lineTo(8.2, 17.8)
          ..lineTo(2.8, 15.7)
          ..quadraticBezierTo(1.7, 15.2, 2.2, 14.1)
          ..lineTo(4.8, 9.0)
          ..quadraticBezierTo(5.5, 7.7, 6.7, 7.2)
          ..close();
        _drawFilledStroked(canvas, shirt, iris);
        final collar = Path()
          ..moveTo(11, 5.2)
          ..cubicTo(11.4, 11.8, 20.7, 11.8, 21, 5.2)
          ..cubicTo(17.9, 6.0, 14.2, 6.0, 11, 5.2)
          ..close();
        _drawFilledStroked(canvas, collar, paper);
        canvas.drawPath(
          Path()..moveTo(8.2, 17.8)..lineTo(8.2, 14.7)..moveTo(23.9, 17.8)..lineTo(23.9, 14.7),
          _strokePaint(),
        );
        final badge = Path()
          ..moveTo(17, 14.1)
          ..arcToPoint(const Offset(20.4, 19.7), radius: const Radius.circular(4.1), largeArc: true, clockwise: false)
          ..cubicTo(17.3, 20.0, 15.5, 16.7, 17, 14.1)
          ..close();
        _drawFilledStroked(canvas, badge, honey, w: 1.35);
        break;
      case MochiIconName.hanger:
        final hook = Path()
          ..moveTo(12.6, 8.3)
          ..arcToPoint(const Offset(18.2, 10.9), radius: const Radius.circular(3.45), largeArc: true, clockwise: true)
          ..cubicTo(17.1, 11.9, 16.0, 12.0, 16.0, 14.8)
          ..lineTo(3.7, 22.1)
          ..quadraticBezierTo(0.9, 24.1, 4.4, 24.6)
          ..lineTo(27.4, 24.6)
          ..quadraticBezierTo(30.9, 24.4, 28.3, 22.1)
          ..lineTo(16.0, 14.8);
        canvas.drawPath(hook, _strokePaint());
        _drawStar(canvas, 24.8, 8, 4.5, hangerStar);
        break;
      case MochiIconName.book:
        final cover = RRect.fromRectAndRadius(
          const Rect.fromLTRB(6.5, 3.9, 26.3, 27.9),
          const Radius.circular(3.6),
        );
        canvas.drawRRect(cover, _fillPaint(paper));
        final spine = RRect.fromRectAndCorners(
          const Rect.fromLTRB(7.6, 5.0, 13.3, 26.8),
          topLeft: const Radius.circular(2.5),
          bottomLeft: const Radius.circular(2.7),
        );
        canvas.drawRRect(spine, _fillPaint(honey));
        canvas.drawRRect(cover, _strokePaint());
        final ribbon = Path()
          ..moveTo(18, 4)..lineTo(18, 13.5)..lineTo(20.7, 11.6)..lineTo(23.4, 13.5)..lineTo(23.4, 4)..close();
        _drawFilledStroked(canvas, ribbon, honey);
        canvas.drawPath(
          Path()
            ..moveTo(3.2, 10)..lineTo(9.2, 10)
            ..moveTo(3.2, 16)..lineTo(9.2, 16)
            ..moveTo(3.2, 22)..lineTo(9.2, 22)
            ..moveTo(15.8, 18.1)..lineTo(21.9, 18.1)
            ..moveTo(15.8, 22.1)..lineTo(19.5, 22.1),
          _strokePaint(),
        );
        break;
      case MochiIconName.saved:
        final mark = Path()
          ..moveTo(6.5, 8.3)
          ..quadraticBezierTo(6.5, 4.1, 10.8, 4.1)
          ..lineTo(21.2, 4.1)
          ..quadraticBezierTo(25.5, 4.1, 25.5, 8.3)
          ..lineTo(25.5, 26.7)
          ..quadraticBezierTo(25.5, 28.8, 23.6, 27.6)
          ..lineTo(16.0, 22.7)
          ..lineTo(8.4, 27.6)
          ..quadraticBezierTo(6.5, 28.8, 6.5, 26.7)
          ..close();
        _drawFilledStroked(canvas, mark, mint);
        canvas.drawPath(
          Path()..moveTo(11.2, 13.6)..lineTo(14.4, 17.1)..lineTo(20.9, 10.6),
          _strokePaint(ink, 2.45),
        );
        break;
      case MochiIconName.shield:
        final body = Path()
          ..moveTo(16, 2.9)
          ..quadraticBezierTo(11, 6.1, 4.5, 7.4)
          ..cubicTo(4.1, 19.1, 7.8, 24.9, 16, 28.9)
          ..cubicTo(24.2, 24.9, 27.9, 19.1, 27.5, 7.4)
          ..quadraticBezierTo(21, 6.1, 16, 2.9)
          ..close();
        canvas.drawPath(body, _fillPaint(paper));
        final rightHalf = Path()
          ..moveTo(16, 4.2)
          ..lineTo(16, 27.6)
          ..cubicTo(23.5, 23.8, 26.5, 18.4, 26.5, 8.3)
          ..quadraticBezierTo(20, 6.9, 16, 4.2)
          ..close();
        canvas.drawPath(rightHalf, _fillPaint(iris));
        canvas.drawPath(body, _strokePaint());
        final shackle = Path()
          ..moveTo(13.4, 14.6)..lineTo(13.4, 12.7)
          ..arcToPoint(const Offset(18.6, 12.7), radius: const Radius.circular(2.6), clockwise: true)
          ..lineTo(18.6, 14.6);
        canvas.drawPath(shackle, _strokePaint());
        final lock = RRect.fromRectAndRadius(const Rect.fromLTRB(12.5, 14.7, 19.5, 21.3), const Radius.circular(1.3));
        canvas.drawRRect(lock, _fillPaint(iris));
        canvas.drawRRect(lock, _strokePaint(ink, 1.75));
        break;
      case MochiIconName.terms:
        final doc = RRect.fromRectAndRadius(const Rect.fromLTRB(5, 3.7, 22.6, 28.2), const Radius.circular(3.1));
        canvas.drawRRect(doc, _fillPaint(paper));
        canvas.drawRRect(doc, _strokePaint());
        canvas.drawPath(
          Path()
            ..moveTo(9.6, 9.7)..lineTo(18, 9.7)
            ..moveTo(9.6, 14.7)..lineTo(15.1, 14.7)
            ..moveTo(9.6, 23)..lineTo(11.6, 23),
          _strokePaint(),
        );
        final pen = Path()
          ..moveTo(15.1, 23.3)..lineTo(16.2, 18.3)..lineTo(25.3, 8.8)
          ..quadraticBezierTo(26.5, 7.6, 27.8, 8.8)
          ..lineTo(28.9, 9.9)
          ..quadraticBezierTo(30.1, 11.1, 28.8, 12.4)
          ..lineTo(19.8, 21.7)
          ..close();
        _drawFilledStroked(canvas, pen, honey);
        canvas.drawPath(Path()..moveTo(23.7, 10.6)..lineTo(26.9, 13.7), _strokePaint(ink, 1.7));
        break;
      case MochiIconName.timer:
        canvas.drawCircle(const Offset(16, 17.5), 11.5, _fillPaint(paper));
        canvas.drawCircle(const Offset(16, 17.5), 11.5, _strokePaint());
        canvas.drawPath(Path()..moveTo(16, 10.6)..lineTo(16, 17.8)..lineTo(21.3, 20.9), _strokePaint());
        canvas.drawCircle(const Offset(16, 17.6), 2, _fillPaint(honey));
        break;
      case MochiIconName.alarm:
        canvas.drawCircle(const Offset(16, 17.5), 11.5, _fillPaint(paper));
        canvas.drawCircle(const Offset(16, 17.5), 11.5, _strokePaint());
        canvas.drawPath(
          Path()
            ..moveTo(16, 10.6)..lineTo(16, 17.8)..lineTo(21.3, 20.9)
            ..moveTo(3, 7.3)..lineTo(7.8, 3)
            ..moveTo(24.2, 3)..lineTo(29, 7.3)
            ..moveTo(8, 26)..lineTo(6.3, 28.6)
            ..moveTo(24, 26)..lineTo(25.7, 28.6),
          _strokePaint(),
        );
        canvas.drawCircle(const Offset(16, 17.6), 2, _fillPaint(honey));
        break;
      case MochiIconName.stars:
        _drawStar(canvas, 13.3, 17.4, 11.5, honey);
        _drawStar(canvas, 24.7, 7.6, 5.5, ink);
        canvas.drawCircle(const Offset(25.5, 24), 1.85, _fillPaint(ink));
        break;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MochiIconPainter oldDelegate) {
    return oldDelegate.name != name ||
        oldDelegate.ink != ink ||
        oldDelegate.paper != paper ||
        oldDelegate.honey != honey ||
        oldDelegate.iris != iris ||
        oldDelegate.mint != mint ||
        oldDelegate.sky != sky ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Clipped Mochi head portrait for morning feelings and the 我的 bottom tabbar.
enum MochiFaceMood { good, fine, poor }

class MochiFacePortrait extends StatelessWidget {
  const MochiFacePortrait(
    this.mood, {
    super.key,
    this.width = 48,
    this.dimmed = false,
  });

  final MochiFaceMood mood;
  final double width;
  final bool dimmed;

  String get _asset {
    switch (mood) {
      case MochiFaceMood.good:
        return 'assets/images/ip_mood_happy.webp';
      case MochiFaceMood.fine:
        return 'assets/images/ip_master.webp';
      case MochiFaceMood.poor:
        return 'assets/images/ip_sleep_drowsy.webp';
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = width * (386 / 476);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget content = SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipPath(
            clipper: _MochiHeadClipper(mood),
            child: Image.asset(
              _asset,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              excludeFromSemantics: true,
              errorBuilder: (context, error, stackTrace) => Icon(
                Icons.pets_rounded,
                size: width * 0.65,
                color: const Color(0xFFFFB34B),
              ),
            ),
          ),
          CustomPaint(
            painter: _MochiFaceOverlayPainter(
              mood: mood,
              zzzColor: isDark ? const Color(0xFFCABAFF) : const Color(0xFF7163A2),
              showDecorations: width >= 34,
            ),
          ),
        ],
      ),
    );

    if (dimmed) {
      content = Opacity(
        opacity: isDark ? 0.9 : 0.62,
        child: isDark
            ? content
            : ColorFiltered(
                colorFilter: const ColorFilter.matrix(<double>[
                  0.35, 0.55, 0.10, 0, 0,
                  0.35, 0.55, 0.10, 0, 0,
                  0.35, 0.55, 0.10, 0, 0,
                  0,    0,    0,    1, 0,
                ]),
                child: content,
              ),
      );
    }

    return ExcludeSemantics(child: content);
  }
}

class _MochiHeadClipper extends CustomClipper<Path> {
  const _MochiHeadClipper(this.mood);

  final MochiFaceMood mood;

  @override
  Path getClip(Size size) {
    final sx = size.width / 476.0;
    final sy = size.height / 386.0;
    final path = Path();
    if (mood == MochiFaceMood.good) {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, 286 * sy)
        ..lineTo(387 * sx, 312 * sy)
        ..quadraticBezierTo(362 * sx, 357 * sy, 333 * sx, 365 * sy)
        ..quadraticBezierTo(295 * sx, 369 * sy, 276 * sx, 318 * sy)
        ..quadraticBezierTo(240 * sx, 326 * sy, 200 * sx, 316 * sy)
        ..quadraticBezierTo(185 * sx, 370 * sy, 145 * sx, 362 * sy)
        ..quadraticBezierTo(109 * sx, 352 * sy, 100 * sx, 310 * sy)
        ..lineTo(0, 272 * sy)
        ..close();
    } else if (mood == MochiFaceMood.poor) {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, 304 * sy)
        ..lineTo(354 * sx, 333 * sy)
        ..quadraticBezierTo(280 * sx, 345 * sy, 235 * sx, 347 * sy)
        ..quadraticBezierTo(169 * sx, 350 * sy, 133 * sx, 355 * sy)
        ..lineTo(0, 299 * sy)
        ..close();
    } else {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, 326 * sy)
        ..lineTo(352 * sx, 351 * sy)
        ..quadraticBezierTo(304 * sx, 353 * sy, 261 * sx, 346 * sy)
        ..lineTo(223 * sx, 346 * sy)
        ..quadraticBezierTo(167 * sx, 358 * sy, 117 * sx, 348 * sy)
        ..lineTo(0, 308 * sy)
        ..close();
    }
    return path;
  }

  @override
  bool shouldReclip(covariant _MochiHeadClipper oldClipper) => oldClipper.mood != mood;
}

class _MochiFaceOverlayPainter extends CustomPainter {
  const _MochiFaceOverlayPainter({
    required this.mood,
    required this.zzzColor,
    required this.showDecorations,
  });

  final MochiFaceMood mood;
  final Color zzzColor;
  final bool showDecorations;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 476.0;
    final sy = size.height / 386.0;
    final eyePaint = Paint()
      ..color = const Color(0xFFFFB34B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (showDecorations ? 14 : 20) * sx
      ..strokeCap = StrokeCap.round;

    final eyes = Path();
    if (mood == MochiFaceMood.good) {
      eyes
        ..moveTo(149 * sx, 245 * sy)
        ..quadraticBezierTo(176 * sx, 231 * sy, 201 * sx, 253 * sy)
        ..moveTo(273 * sx, 255 * sy)
        ..quadraticBezierTo(303 * sx, 231 * sy, 332 * sx, 251 * sy);
    } else if (mood == MochiFaceMood.poor) {
      eyes
        ..moveTo(160 * sx, 292 * sy)
        ..quadraticBezierTo(184 * sx, 309 * sy, 214 * sx, 294 * sy)
        ..moveTo(282 * sx, 285 * sy)
        ..quadraticBezierTo(316 * sx, 297 * sy, 340 * sx, 266 * sy);
    } else {
      eyes
        ..moveTo(151 * sx, 265 * sy)
        ..quadraticBezierTo(176 * sx, 299 * sy, 207 * sx, 278 * sy)
        ..moveTo(283 * sx, 280 * sy)
        ..quadraticBezierTo(320 * sx, 301 * sy, 337 * sx, 261 * sy);
    }
    canvas.drawPath(eyes, eyePaint);

    if (!showDecorations) return;

    if (mood == MochiFaceMood.good) {
      _drawStar(canvas, 49 * sx, 94 * sy, 52 * math.min(sx, sy), const Color(0xFFFFBB37));
      _drawStar(canvas, 423 * sx, 44 * sy, 32 * math.min(sx, sy), const Color(0xFFFFCC56));
    } else if (mood == MochiFaceMood.poor) {
      final zPath = Path()
        ..moveTo(32 * sx, 68 * sy)
        ..lineTo(92 * sx, 68 * sy)
        ..lineTo(30 * sx, 130 * sy)
        ..lineTo(93 * sx, 130 * sy);
      canvas.drawPath(
        zPath,
        Paint()
          ..color = zzzColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 17 * sx
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawStar(Canvas canvas, double cx, double cy, double r, Color color) {
    final p = Path()
      ..moveTo(0, -1)
      ..cubicTo(0.13, -0.32, 0.27, -0.19, 1, 0)
      ..cubicTo(0.26, 0.17, 0.13, 0.29, 0, 1)
      ..cubicTo(-0.14, 0.31, -0.28, 0.17, -1, 0)
      ..cubicTo(-0.31, -0.17, -0.13, -0.3, 0, -1)
      ..close();
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(r, r);
    canvas.drawPath(p, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MochiFaceOverlayPainter oldDelegate) {
    return oldDelegate.mood != mood ||
        oldDelegate.zzzColor != zzzColor ||
        oldDelegate.showDecorations != showDecorations;
  }
}
