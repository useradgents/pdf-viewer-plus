import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

/// Duration of one pinch gesture (66 frames of the original 60 fps design).
const Duration kPinchHintDuration = Duration(milliseconds: 1100);

const double _kFrames = 66;
const double _kCanvasSize = 480;
const Color _kBackground = Color(0xFF9E9E9E);
const Color _kForeground = Color(0xFFFFFFFF);
const Cubic _kEase = Cubic(0.167, 0.167, 0.833, 0.833);

/// Paints the pinch-out hint: a hand whose thumb and index spread apart while
/// two touch points slide away from each other along a dotted track.
///
/// Drawn on a 480×480 design canvas scaled to fit, with all timings expressed
/// in frames of the original 60 fps animation.
class PinchHintPainter extends CustomPainter {
  /// Creates a painter driven by [progress] (0 → 1 over one gesture).
  PinchHintPainter(this.progress) : super(repaint: progress);

  /// Progress of the gesture, from 0 to 1.
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = progress.value * _kFrames;
    final side = math.min(size.width, size.height);

    canvas
      ..save()
      ..translate((size.width - side) / 2, (size.height - side) / 2)
      ..scale(side / _kCanvasSize)
      ..drawRect(
        const Rect.fromLTWH(0, 0, _kCanvasSize, _kCanvasSize),
        Paint()..color = _kBackground,
      );

    // Touch points and dotted track, tilted along the pinch axis.
    canvas
      ..save()
      ..translate(170, 211)
      ..rotate(_radians(19))
      ..translate(-70, -200);
    _paintTouchPoint(canvas, frame, y: _tween(frame, 0, 20, 281, 306));
    _paintTouchPoint(
      canvas,
      frame,
      y: _tween(frame, 0, 20, 127, 96),
      flipped: true,
    );
    _paintTrack(canvas, frame);
    canvas.restore();

    _paintHand(canvas, frame);
    canvas.restore();
  }

  /// A touch point: a solid disc, a ripple growing out of it and an arrow
  /// sliding away from it. [flipped] mirrors it to point the other way.
  void _paintTouchPoint(
    Canvas canvas,
    double frame, {
    required double y,
    bool flipped = false,
  }) {
    canvas
      ..save()
      ..translate(70, y)
      ..scale(1, flipped ? -1 : 1)
      ..translate(-70, -90);

    // Arrow, whose tail is revealed as it travels.
    canvas
      ..save()
      ..translate(
        70,
        _tween(
          frame,
          0,
          50,
          50.5,
          126.5,
          const Cubic(0.059, 0.525, 0.674, 0.962),
        ),
      )
      ..scale(-1, 1)
      ..clipRect(Rect.fromLTRB(-70, _tween(frame, 0, 20, -8.5, -60.5), 70, 90))
      ..drawPath(
        _kArrowPath,
        Paint()
          ..color = _kForeground.withValues(alpha: _tween(frame, 50, 60, 1, 0)),
      )
      ..restore();

    const center = Offset(70, 65);
    final rippleScale = _tween(
      frame,
      0,
      60,
      0.64,
      1.1,
      const Cubic(0.088, 0.825, 0.764, 1),
    );
    canvas
      ..drawCircle(
        center,
        52 * rippleScale,
        Paint()
          ..color = _kForeground.withValues(
            alpha: _tween(frame, 30, 60, 0.3, 0),
          ),
      )
      ..drawCircle(
        center,
        36,
        Paint()
          ..color = Color.lerp(
            _kForeground,
            _kBackground,
            _tween(frame, 50, 60, 0, 1),
          )!,
      )
      ..restore();
  }

  /// The dotted track between the touch points, unveiled from its middle.
  void _paintTrack(Canvas canvas, double frame) {
    final paint = Paint()
      ..color = _kForeground.withValues(alpha: _tween(frame, 50, 60, 1, 0));
    canvas
      ..save()
      ..translate(66, 104)
      ..clipRect(
        Rect.fromLTRB(
          -19.5,
          _tween(frame, 0, 20, 93.5, 39),
          27.5,
          _tween(frame, 0, 20, 108.5, 163),
        ),
      );
    for (var i = 0; i < 12; i++) {
      canvas.drawCircle(Offset(4, 4 + 16.0 * i), 4, paint);
    }
    canvas.restore();
  }

  /// The hand, morphing from open to pinched (frames 0–20) and back (55–65).
  void _paintHand(Canvas canvas, double frame) {
    final pinch = frame <= 55
        ? _tween(frame, 0, 20, 0, 1)
        : _tween(frame, 55, 65, 1, 0);
    Offset lerp(List<Offset> open, List<Offset> pinched, int i) =>
        Offset.lerp(open[i], pinched[i], pinch)!;
    final count = _kHandOpenVertices.length;
    final path = _bezierPath(
      [
        for (var i = 0; i < count; i++)
          lerp(_kHandOpenVertices, _kHandPinchedVertices, i),
      ],
      [for (var i = 0; i < count; i++) lerp(_kHandOpenIn, _kHandPinchedIn, i)],
      [
        for (var i = 0; i < count; i++)
          lerp(_kHandOpenOut, _kHandPinchedOut, i),
      ],
    );

    // Soft white drop shadow, 4 units below the hand.
    _drawHandPath(
      canvas,
      path,
      origin: const Offset(259, 278),
      color: _kForeground.withValues(alpha: 0.28),
      blurSigma: Shadow.convertRadiusToSigma(8),
    );
    _drawHandPath(
      canvas,
      path,
      origin: const Offset(259, 274),
      color: _kForeground,
    );
  }

  void _drawHandPath(
    Canvas canvas,
    Path path, {
    required Offset origin,
    required Color color,
    double? blurSigma,
  }) {
    final blur = blurSigma == null
        ? null
        : MaskFilter.blur(BlurStyle.normal, blurSigma);
    canvas
      ..save()
      ..translate(origin.dx, origin.dy)
      ..rotate(_radians(-11))
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..maskFilter = blur,
      )
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..maskFilter = blur
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(PinchHintPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Eases [begin] → [end] between frames [from] and [to], holding the end
/// values outside that range.
double _tween(
  double frame,
  double from,
  double to,
  double begin,
  double end, [
  Curve curve = _kEase,
]) {
  final t = ((frame - from) / (to - from)).clamp(0.0, 1.0);
  return lerpDouble(begin, end, curve.transform(t))!;
}

double _radians(double degrees) => degrees * math.pi / 180;

/// Builds a closed cubic Bézier path from vertices and their in/out tangents
/// (relative to each vertex).
Path _bezierPath(
  List<Offset> vertices,
  List<Offset> inTangents,
  List<Offset> outTangents,
) {
  final path = Path()..moveTo(vertices[0].dx, vertices[0].dy);
  for (var i = 0; i < vertices.length; i++) {
    final next = (i + 1) % vertices.length;
    final c1 = vertices[i] + outTangents[i];
    final c2 = vertices[next] + inTangents[next];
    path.cubicTo(
      c1.dx,
      c1.dy,
      c2.dx,
      c2.dy,
      vertices[next].dx,
      vertices[next].dy,
    );
  }
  return path..close();
}

final Path _kArrowPath = _bezierPath(
  const [
    Offset(-5.11, -40),
    Offset(-5.109, 16.746),
    Offset(-15.975, 16.746),
    Offset(-17.546, 20.031),
    Offset(-2.2, 38.953),
    Offset(2.2, 38.953),
    Offset(17.546, 20.031),
    Offset(15.975, 16.746),
    Offset(5.117, 16.746),
    Offset(5.117, -40),
  ],
  const [
    Offset.zero,
    Offset.zero,
    Offset.zero,
    Offset(-1.069, -1.318),
    Offset.zero,
    Offset(-1.132, 1.396),
    Offset.zero,
    Offset(1.7, 0),
    Offset.zero,
    Offset.zero,
  ],
  const [
    Offset.zero,
    Offset.zero,
    Offset(-1.7, 0),
    Offset.zero,
    Offset(1.132, 1.396),
    Offset.zero,
    Offset(1.069, -1.318),
    Offset.zero,
    Offset.zero,
    Offset.zero,
  ],
);

const _kHandOpenVertices = <Offset>[
  Offset(111.7, -22.37),
  Offset(129.48, 1.46),
  Offset(88.87, 128.07),
  Offset(87.15, 133.74),
  Offset(87.15, 154.75),
  Offset(79.15, 162.75),
  Offset(-33.01, 162.75),
  Offset(-41.01, 154.75),
  Offset(-41.01, 138.11),
  Offset(-43.83, 131.06),
  Offset(-88.98, 89.52),
  Offset(-115.6, -21.73),
  Offset(-112.17, -39.4),
  Offset(-99.62, -41.04),
  Offset(-73.74, 1.29),
  Offset(-66, 11.02),
  Offset(-58.37, 7.5),
  Offset(-67.76, -115.95),
  Offset(-62.36, -128.01),
  Offset(-50.05, -132.86),
  Offset(-37.87, -127.71),
  Offset(-32.77, -115.52),
  Offset(-27.01, -77.86),
  Offset(-8.93, -62.12),
  Offset(14.19, -65.78),
  Offset(37.42, -49.04),
  Offset(54.08, -44.4),
  Offset(69.6, -46.85),
  Offset(86.94, -31.26),
  Offset(99.61, -22.5),
];
const _kHandOpenIn = <Offset>[
  Offset(-5.89, -1.15),
  Offset(-1, -10.27),
  Offset(23.05, -36.3),
  Offset(0, -2.02),
  Offset(0, 0),
  Offset(4.42, 0),
  Offset(0, 0),
  Offset(0, 4.42),
  Offset(0, 0),
  Offset(1.81, 1.9),
  Offset(16.13, 24.31),
  Offset(0, 0),
  Offset(-4.74, 3.4),
  Offset(-3.93, -0.76),
  Offset(-7.44, -15.24),
  Offset(-2.63, -1.4),
  Offset(-0.17, 4.41),
  Offset(0, 0),
  Offset(-3.31, 3.16),
  Offset(-4.58, -0.06),
  Offset(-3.23, -3.24),
  Offset(-1.43, -4.17),
  Offset(0, 0),
  Offset(-5.64, -1.29),
  Offset(-10.2, 0.06),
  Offset(-5.38, -7.41),
  Offset(-5.84, 2.63),
  Offset(-4.94, -0.96),
  Offset(-4.6, -8.79),
  Offset(-6.34, 0.62),
];
const _kHandOpenOut = <Offset>[
  Offset(11.78, 2.29),
  Offset(0.11, 20.39),
  Offset(-1.12, 1.68),
  Offset(0, 0),
  Offset(0, 4.42),
  Offset(0, 0),
  Offset(-4.42, 0),
  Offset(0, 0),
  Offset(0, -2.62),
  Offset(-15.57, -15.32),
  Offset(-18.74, -28.26),
  Offset(-2.4, -8.62),
  Offset(4.15, -2.98),
  Offset(17.54, 4.19),
  Offset(2.72, 5.57),
  Offset(3.89, 2.07),
  Offset(0, 0),
  Offset(0.15, -4.57),
  Offset(3.31, -3.16),
  Offset(4.58, 0.06),
  Offset(3.23, 3.24),
  Offset(0, 0),
  Offset(2.66, 9.75),
  Offset(5.62, 1.28),
  Offset(10.2, -0.06),
  Offset(4.29, 5.92),
  Offset(5.32, -2.4),
  Offset(7.85, 1.53),
  Offset(2.19, 4.18),
  Offset(3.54, -0.34),
];
const _kHandPinchedVertices = <Offset>[
  Offset(111.7, -22.37),
  Offset(129.48, 1.46),
  Offset(88.87, 128.07),
  Offset(87.15, 133.75),
  Offset(87.15, 154.75),
  Offset(79.15, 162.75),
  Offset(-33.01, 162.75),
  Offset(-41.01, 154.75),
  Offset(-41.01, 138.11),
  Offset(-43.83, 131.06),
  Offset(-88.98, 89.52),
  Offset(-128.25, -3.82),
  Offset(-124.82, -21.48),
  Offset(-112.27, -23.12),
  Offset(-77.01, 12.88),
  Offset(-65.74, 16.93),
  Offset(-58.37, 7.5),
  Offset(-53.8, -145.83),
  Offset(-48.4, -157.9),
  Offset(-36.1, -162.74),
  Offset(-23.91, -157.6),
  Offset(-18.81, -145.4),
  Offset(-14.7, -77),
  Offset(-4.69, -65.62),
  Offset(14.19, -65.78),
  Offset(37.42, -49.04),
  Offset(54.08, -44.4),
  Offset(69.6, -46.85),
  Offset(86.94, -31.26),
  Offset(99.61, -22.5),
];
const _kHandPinchedIn = <Offset>[
  Offset(-5.89, -1.15),
  Offset(-1, -10.27),
  Offset(23.05, -36.3),
  Offset(0, -2.02),
  Offset(0, 0),
  Offset(4.42, 0),
  Offset(0, 0),
  Offset(0, 4.42),
  Offset(0, 0),
  Offset(1.81, 1.9),
  Offset(16.13, 24.31),
  Offset(0, 0),
  Offset(-4.74, 3.4),
  Offset(-3.93, -0.76),
  Offset(-9.58, -14),
  Offset(-4.24, 1.22),
  Offset(-0.17, 4.41),
  Offset(0, 0),
  Offset(-3.31, 3.16),
  Offset(-4.58, -0.06),
  Offset(-3.23, -3.24),
  Offset(-0.04, -4.58),
  Offset(0, 0),
  Offset(-4.71, -1.83),
  Offset(-10.2, 0.06),
  Offset(-5.38, -7.41),
  Offset(-5.84, 2.63),
  Offset(-4.94, -0.96),
  Offset(-4.6, -8.79),
  Offset(-6.34, 0.62),
];
const _kHandPinchedOut = <Offset>[
  Offset(11.78, 2.29),
  Offset(0.11, 20.39),
  Offset(-1.12, 1.68),
  Offset(0, 0),
  Offset(0, 4.42),
  Offset(0, 0),
  Offset(-4.42, 0),
  Offset(0, 0),
  Offset(0, -2.62),
  Offset(-15.57, -15.32),
  Offset(-18.74, -28.26),
  Offset(-2.4, -8.62),
  Offset(4.15, -2.98),
  Offset(17.54, 4.19),
  Offset(2.49, 3.64),
  Offset(4.24, -1.22),
  Offset(0, 0),
  Offset(0.15, -4.57),
  Offset(3.31, -3.16),
  Offset(4.58, 0.06),
  Offset(3.23, 3.24),
  Offset(0, 0),
  Offset(0.29, 4.41),
  Offset(5.87, 2.28),
  Offset(10.2, -0.06),
  Offset(4.29, 5.92),
  Offset(5.32, -2.4),
  Offset(7.85, 1.53),
  Offset(2.19, 4.18),
  Offset(3.54, -0.34),
];
