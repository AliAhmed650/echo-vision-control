import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../data/signs.dart';
import '../state.dart';

class Frame {
  final String n;
  final int u;
  const Frame(this.n, this.u);
}

List<Frame> framesOf(List<Unit> units) => [
      for (var i = 0; i < units.length; i++)
        for (final n in units[i].poses) Frame(n, i)
    ];

/// Drives the avatar's two arms between poses (smooth tween + hold).
class AvatarController extends ChangeNotifier {
  Offset a = kRestA, b = kRestB;
  String ha = 'flat', hb = 'flat';
  bool mouthOpen = false;
  int _tok = 0;
  bool _dead = false;

  @override
  void dispose() {
    _dead = true;
    _tok++;
    super.dispose();
  }

  void _n() {
    if (!_dead) notifyListeners();
  }

  void stop() => _tok++;

  Future<bool> _tween(Pose p, int ms, int t) async {
    final fa = a, fb = b;
    final ta = p.a ?? kRestA, tb = p.b ?? kRestB;
    ha = p.h;
    hb = p.b != null ? p.h : 'flat';
    final sw = Stopwatch()..start();
    while (true) {
      if (t != _tok || _dead) return false;
      var k = (sw.elapsedMilliseconds / ms).clamp(0.0, 1.0);
      if (k < .5) {
        k = 2 * k * k;
      } else {
        final q = -2 * k + 2;
        k = 1 - q * q / 2;
      }
      a = Offset.lerp(fa, ta, k)!;
      b = Offset.lerp(fb, tb, k)!;
      _n();
      if (k >= 1) return true;
      await Future.delayed(const Duration(milliseconds: 16));
    }
  }

  Future<bool> _wait(int ms, int t) async {
    await Future.delayed(Duration(milliseconds: ms));
    return t == _tok && !_dead;
  }

  Future<void> play(List<Frame> frames,
      {double speed = 1, bool loop = false, void Function(int unit)? onStep, VoidCallback? onEnd}) async {
    final t = ++_tok;
    do {
      for (final f in frames) {
        onStep?.call(f.u);
        mouthOpen = true;
        if (!await _tween(kPoses[f.n] ?? kPoses['rest']!, (520 / speed).round(), t)) return;
        if (!await _wait((150 / speed).round(), t)) return;
      }
      mouthOpen = false;
      if (loop && t == _tok) {
        if (!await _tween(kPoses['rest']!, 420, t)) return;
        if (!await _wait(300, t)) return;
      }
    } while (loop && t == _tok);
    if (t == _tok) {
      await _tween(kPoses['rest']!, (520 / speed).round(), t);
      if (t == _tok) {
        onStep?.call(-1);
        onEnd?.call();
      }
    }
  }
}

const _shA = Offset(130, 124), _shB = Offset(70, 124);
const _l1 = 46.0, _l2 = 46.0;

/// Two-bone inverse kinematics; returns (elbow, clamped hand).
(Offset, Offset) _ik(Offset s, Offset h) {
  var d = (h - s).distance;
  const mx = _l1 + _l2 - 1;
  if (d > mx) {
    h = s + (h - s) * (mx / d);
    d = mx;
  }
  final dd = math.max(d, 24.0);
  final base = math.atan2(h.dy - s.dy, h.dx - s.dx);
  final c = ((_l1 * _l1 + dd * dd - _l2 * _l2) / (2 * _l1 * dd)).clamp(-1.0, 1.0);
  final ang = math.acos(c);
  final e1 = s + Offset(_l1 * math.cos(base + ang), _l1 * math.sin(base + ang));
  final e2 = s + Offset(_l1 * math.cos(base - ang), _l1 * math.sin(base - ang));
  return (e1.dy > e2.dy ? e1 : e2, h);
}

class AvatarPainter extends CustomPainter {
  final AvatarController c;
  final AvatarConfig cfg;
  AvatarPainter(this.c, this.cfg) : super(repaint: c);

  Color get skin => Color(cfg.skin);
  Color get hair => Color(cfg.hair);
  Color get outfit => Color(cfg.outfit);

  @override
  void paint(Canvas canvas, Size size) {
    final upper = cfg.view == 'upper';
    final vb = upper ? const Rect.fromLTWH(14, 14, 172, 196) : const Rect.fromLTWH(0, 0, 200, 260);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / vb.width);
    canvas.translate(-vb.left, -vb.top);

    final fill = Paint()..style = PaintingStyle.fill;
    canvas.drawRect(const Rect.fromLTWH(-20, -20, 240, 300), fill..color = Color(cfg.bg));

    // torso + neck
    final torso = Path()
      ..moveTo(30, 262)
      ..cubicTo(30, 170, 54, 122, 100, 122)
      ..cubicTo(146, 122, 170, 170, 170, 262)
      ..close();
    canvas.drawPath(torso, fill..color = outfit);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(91, 94, 18, 32), const Radius.circular(6)), fill..color = skin);

    // hair behind head
    if (cfg.style == 'long') {
      final p = Path()
        ..moveTo(70, 60)
        ..cubicTo(64, 90, 66, 112, 70, 118)
        ..lineTo(132, 118)
        ..cubicTo(136, 112, 136, 90, 130, 60)
        ..close();
      canvas.drawPath(p, fill..color = hair);
    } else if (cfg.style == 'hijab') {
      final p = Path()
        ..moveTo(64, 72)
        ..cubicTo(58, 30, 88, 22, 100, 22)
        ..cubicTo(114, 22, 142, 30, 136, 72)
        ..cubicTo(136, 98, 156, 112, 162, 134)
        ..lineTo(38, 134)
        ..cubicTo(44, 112, 64, 98, 64, 72)
        ..close();
      canvas.drawPath(p, fill..color = hair);
    }

    // head
    final hij = cfg.style == 'hijab';
    canvas.drawOval(Rect.fromCenter(center: const Offset(100, 66), width: hij ? 48 : 54, height: hij ? 58 : 62), fill..color = skin);
    if (cfg.style == 'short' || cfg.style == 'long') {
      final p = Path()
        ..moveTo(73, 62)
        ..cubicTo(71, 34, 88, 30, 100, 30)
        ..cubicTo(113, 30, 129, 36, 127, 62)
        ..cubicTo(118, 50, 82, 50, 73, 62)
        ..close();
      canvas.drawPath(p, fill..color = hair);
    }
    fill.color = const Color(0xFF1B1B1B);
    canvas.drawCircle(const Offset(90, 64), 2.8, fill);
    canvas.drawCircle(const Offset(110, 64), 2.8, fill);
    final mouth = Path()
      ..moveTo(92, 79)
      ..quadraticBezierTo(100, c.mouthOpen ? 88 : 85, 108, 79);
    canvas.drawPath(mouth, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF7A3B30));

    // arms
    final armPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Color.lerp(outfit, Colors.black, .18)!;
    final (eA, hA) = _ik(_shA, c.a);
    final (eB, hB) = _ik(_shB, c.b);
    canvas.drawPath(Path()..moveTo(_shB.dx, _shB.dy)..lineTo(eB.dx, eB.dy)..lineTo(hB.dx, hB.dy), armPaint);
    canvas.drawPath(Path()..moveTo(_shA.dx, _shA.dy)..lineTo(eA.dx, eA.dy)..lineTo(hA.dx, hA.dy), armPaint);
    _hand(canvas, hB, c.hb);
    _hand(canvas, hA, c.ha);
    canvas.restore();
  }

  void _hand(Canvas canvas, Offset p, String shape) {
    canvas.save();
    canvas.translate(p.dx, p.dy);
    final f = Paint()..color = skin;
    final line = Paint()
      ..color = skin
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final edge = Paint()
      ..color = const Color(0x40000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    if (cfg.glow) {
      canvas.drawCircle(Offset.zero, 13, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xCC5C9CFF));
    }
    switch (shape) {
      case 'open':
        canvas.drawCircle(Offset.zero, 7, f);
        canvas.drawCircle(Offset.zero, 7, edge);
        line.strokeWidth = 3.4;
        for (final deg in [-50, -25, 0, 25, 50]) {
          final r = deg * math.pi / 180;
          canvas.drawLine(const Offset(0, -4), Offset(math.sin(r) * 13, -math.cos(r) * 13), line);
        }
      case 'point':
        canvas.drawCircle(Offset.zero, 6.5, f);
        canvas.drawCircle(Offset.zero, 6.5, edge);
        line.strokeWidth = 4;
        canvas.drawLine(const Offset(0, -4), const Offset(0, -17), line);
      case 'fist':
        final r = RRect.fromRectAndRadius(const Rect.fromLTWH(-7, -7, 14, 14), const Radius.circular(5));
        canvas.drawRRect(r, f);
        canvas.drawRRect(r, edge);
      default:
        final r = Rect.fromCenter(center: Offset.zero, width: 12, height: 18);
        canvas.drawOval(r, f);
        canvas.drawOval(r, edge);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AvatarPainter old) => true;
}

class AvatarView extends StatelessWidget {
  final AvatarController controller;
  final AvatarConfig cfg;
  final double radius;
  const AvatarView(this.controller, this.cfg, {super.key, this.radius = 14});
  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: cfg.view == 'upper' ? 172 / 196 : 200 / 260,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: CustomPaint(size: Size.infinite, painter: AvatarPainter(controller, cfg)),
        ),
      );
}
