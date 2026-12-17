import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../utils/screen_routes.dart';

/// Opening animation while the login is checked: the emblem beats and rises, the name is
/// written in from the left, the tagline fades in, then the app moves on.
/// The first frame matches Android's start screen (emblem on cream), so there is no jump.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  static const cream = Color(0xFFFFF7E0);
  static const gold = Color(0xFFE8B45A);

  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  late final AnimationController _float =
      AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  late final AnimationController _out =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  bool _left = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
    _intro.forward();
    _go();
  }

  @override
  void dispose() {
    _intro.dispose();
    _float.dispose();
    _out.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    while (auth.isCheckingAuth) {
      await Future.delayed(const Duration(milliseconds: 80));
    }
    // let the name finish writing in, but do not hold the app any longer than that
    if (_intro.value < 0.85) {
      await _intro.animateTo(0.85, duration: Duration(milliseconds: ((0.85 - _intro.value) * 1700).round()));
    }
    if (!mounted || _left) return;
    _left = true;
    await _out.forward();
    if (!mounted) return;
    context.go(auth.isAuthenticated ? routeForScreen(auth.user?.screenName) : '/welcome');
  }

  double _seg(double t, double a, double b, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: cream,
      body: AnimatedBuilder(
        animation: Listenable.merge([_intro, _float, _out]),
        builder: (context, _) {
          final t = _intro.value;
          final rise = _seg(t, 0.12, 0.55);
          final beat = math.sin(_seg(t, 0.0, 0.30, Curves.easeInOut) * math.pi) * 0.07;
          final glow = _seg(t, 0.0, 0.45);
          final write = _seg(t, 0.38, 0.80, Curves.easeInOutCubic);
          final tag = _seg(t, 0.70, 1.0);
          final emblemH = 150.0;
          final lift = 78.0 * rise;
          return Opacity(
            opacity: 1 - _out.value,
            child: Stack(fit: StackFit.expand, children: [
              // warm glow that grows from the centre
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.55 + 0.45 * glow,
                    colors: [cream, Color.lerp(cream, const Color(0xFFF6DCA6), glow)!],
                  ),
                ),
              ),
              CustomPaint(painter: _Sparkles(progress: _float.value, appear: glow)),
              Center(
                child: Transform.translate(
                  offset: Offset(0, -lift),
                  child: Stack(alignment: Alignment.center, children: [
                    // a soft ring that pulses out once behind the emblem
                    Opacity(
                      opacity: (1 - glow) * 0.55,
                      child: Container(
                        width: emblemH * (1.0 + glow * 0.9),
                        height: emblemH * (1.0 + glow * 0.9),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: gold, width: 2),
                        ),
                      ),
                    ),
                    Transform.scale(
                      scale: 1 + beat,
                      child: Image.asset('assets/images/brand/emblem.png', height: emblemH),
                    ),
                  ]),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: size.height / 2 + emblemH / 2 - lift + 22,
                child: Column(children: [
                  // the name, written in from the left
                  Opacity(
                    opacity: write > 0 ? 1 : 0,
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (r) => LinearGradient(
                        colors: const [Colors.white, Colors.white, Colors.transparent],
                        stops: [0, write, math.min(1, write + 0.12)],
                      ).createShader(r),
                      child: Transform.translate(
                        offset: Offset(0, 10 * (1 - write)),
                        child: Image.asset('assets/images/brand/wordmark.png', width: math.min(size.width * 0.78, 330)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Opacity(
                    opacity: tag,
                    child: Transform.translate(
                      offset: Offset(0, 8 * (1 - tag)),
                      child: Image.asset('assets/images/brand/tagline.png', width: math.min(size.width * 0.66, 280)),
                    ),
                  ),
                ]),
              ),
            ]),
          );
        },
      ),
    );
  }
}

/// Little gold hearts and dots drifting up, like diyas' sparks.
class _Sparkles extends CustomPainter {
  final double progress;
  final double appear;
  _Sparkles({required this.progress, required this.appear});

  static final _seeds = List.generate(18, (i) {
    final r = math.Random(i * 7919);
    return [r.nextDouble(), r.nextDouble(), 0.5 + r.nextDouble(), r.nextDouble() < 0.35 ? 1.0 : 0.0, 3 + r.nextDouble() * 5];
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (appear <= 0) return;
    for (final s in _seeds) {
      final y = (1.0 - ((s[1] + progress * s[2]) % 1.0)) * size.height;
      final x = s[0] * size.width + math.sin((progress * 2 + s[1]) * math.pi * 2) * 10;
      final fade = math.sin(((s[1] + progress * s[2]) % 1.0) * math.pi);
      final paint = Paint()..color = const Color(0xFFD9A441).withValues(alpha: 0.35 * fade * appear);
      final r = s[4];
      if (s[3] == 1.0) {
        final p = Path()
          ..moveTo(x, y + r * 0.9)
          ..cubicTo(x - r * 1.6, y - r * 0.2, x - r * 0.6, y - r * 1.3, x, y - r * 0.45)
          ..cubicTo(x + r * 0.6, y - r * 1.3, x + r * 1.6, y - r * 0.2, x, y + r * 0.9)
          ..close();
        canvas.drawPath(p, paint);
      } else {
        canvas.drawCircle(Offset(x, y), r * 0.45, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Sparkles old) => old.progress != progress || old.appear != appear;
}
