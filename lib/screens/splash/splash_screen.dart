import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../navigation/deep_links.dart';
import '../../providers/auth_provider.dart';
import '../../utils/screen_routes.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/brand_backdrop.dart';

/// Opening animation while the login is checked, in the colours of the AM app icon.
/// "AM" appears in the middle, then A moves left and M moves right while the letters in between
/// appear one by one, until it reads "Abhyasi Matrimony" with the heart over the M.
/// The first frame is the deep maroon of Android's start screen, so there is no jump.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

const _deep = Color(0xFF5C0112);
const _name = 'Abhyasi Matrimony';
const _mAt = 8; // index of the M of Matrimony

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2700));
  late final AnimationController _out = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  bool _started = false;
  bool _left = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Reduced motion: show the finished name at once.
    if (MediaQuery.of(context).disableAnimations) {
      _c.value = 1;
    } else {
      _c.forward();
    }
    _go();
  }

  @override
  void dispose() {
    _c.dispose();
    _out.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    while (auth.isCheckingAuth || _c.isAnimating) {
      await Future.delayed(const Duration(milliseconds: 60));
      if (!mounted) return;
    }
    if (!mounted || _left) return;
    _left = true;
    await _out.forward();
    if (!mounted) return;
    context.go(auth.isAuthenticated ? DeepLinks.landing(routeForScreen(auth.user?.screenName)) : '/welcome');
  }

  static double _seg(double t, double a, double b, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final fontSize = math.min(40.0, size.width * 0.086);
    final style = TextStyle(
      fontFamily: 'Playfair',
      fontSize: fontSize,
      color: Colors.white,
      height: 1.1,
      fontVariations: const [FontVariation('wght', 600)],
    );
    final layout = _Layout(_name, style);
    final left0 = (size.width - layout.width) / 2;
    final centreY = size.height * 0.47;
    final top = centreY - layout.height / 2;

    // "AM" side by side in the middle at the start
    final wA = layout.widthOf(0), wM = layout.widthOf(_mAt);
    final gap = fontSize * 0.06;
    final pairLeft = (size.width - (wA + gap + wM)) / 2;
    final startA = pairLeft, startM = pairLeft + wA + gap;
    final endA = left0 + layout.x[0], endM = left0 + layout.x[_mAt];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.onWine,
      child: Scaffold(
        backgroundColor: _deep,
        body: AnimatedBuilder(
          animation: Listenable.merge([_c, _out]),
          builder: (context, _) {
            final t = _c.value;
            final intro = _seg(t, 0.0, 0.2);
            final move = _seg(t, 0.27, 0.70, Curves.easeInOutCubic);
            final tag = _seg(t, 0.72, 0.88);
            final scale = t < 0.27 ? 1.25 + 0.2 * intro : 1.45 - 0.45 * move;
            final aX = startA + (endA - startA) * move;
            final mX = startM + (endM - startM) * move;

            final letters = <Widget>[];
            for (var i = 0; i < _name.length; i++) {
              if (_name[i] == ' ') continue;
              final anchor = i < _mAt ? 0 : _mAt;
              final anchorX = anchor == 0 ? aX : mX;
              final x = i == anchor ? anchorX : anchorX + layout.x[i] - layout.x[anchor];
              double opacity, s = 1;
              if (i == anchor) {
                opacity = intro;
              } else {
                final double p;
                if (anchor == 0) {
                  // "bhyasi" fills the room the parting A and M open up: each letter shows as the M moves past it
                  final right = x + layout.widthOf(i);
                  p = Curves.easeOut.transform(((mX - right) / layout.widthOf(_mAt - 1)).clamp(0.0, 1.0));
                } else {
                  // "atrimony" comes out of the M as it moves, one letter after another
                  final k = i - anchor;
                  final start = 0.30 + (k - 1) * 0.035;
                  p = _seg(t, start, start + 0.09);
                }
                opacity = p;
                s = 0.6 + 0.4 * p;
              }
              if (opacity <= 0) continue;
              letters.add(Positioned(
                left: x,
                top: top,
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(scale: s, child: Text(_name[i], style: style)),
                ),
              ));
            }
            // the heart over the M, as in the icon
            final heart = fontSize * 0.5;
            letters.add(Positioned(
              left: mX + wM * 0.62 - heart / 2,
              top: top - heart * 0.62,
              child: Opacity(opacity: intro, child: Icon(Icons.favorite, color: Colors.white, size: heart)),
            ));

            return Opacity(
              opacity: 1 - _out.value,
              child: Stack(fit: StackFit.expand, children: [
                // the icon's colours fade in around the maroon of the start screen
                Opacity(opacity: intro, child: const _Backdrop()),
                Transform.scale(
                  scale: scale,
                  origin: Offset(0, centreY - size.height / 2),
                  child: Stack(clipBehavior: Clip.none, children: letters),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: centreY + layout.height / 2 + 18,
                  child: Opacity(
                    opacity: tag,
                    child: Transform.translate(
                      offset: Offset(0, 8 * (1 - tag)),
                      child: const Text(
                        'A MATRIMONY FOR HEARTFULNESS ABHYASIS',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xE6FFFFFF),
                          fontSize: 11.5,
                          letterSpacing: 2.2,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

/// Where each letter of the name sits when the name is complete (kerning included).
class _Layout {
  final List<double> x;
  final double width;
  final double height;

  _Layout._(this.x, this.width, this.height);

  factory _Layout(String text, TextStyle style) {
    final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
    final xs = [
      for (var i = 0; i <= text.length; i++) tp.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dx,
    ];
    xs[text.length] = tp.width;
    return _Layout._(xs, tp.width, tp.height);
  }

  double widthOf(int i) => x[i + 1] - x[i];
}

/// The app icon's look: deep wine with hot-pink satin swooshes.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) => const BrandBackdrop();
}
