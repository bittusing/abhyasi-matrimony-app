import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';

const _ink = Color(0xFF26303F);
const _soft = Color(0xFF55627A);
const _peach = Color(0xFFFDE3D0);

/// Spotlight: buy a pack of spotlights (Razorpay), then start one whenever you like for 24 hours.
/// Laid out like the reference app's spotlight page: orange sunburst with your photo, the offer, one button.
class SpotlightScreen extends StatefulWidget {
  const SpotlightScreen({super.key});

  @override
  State<SpotlightScreen> createState() => _SpotlightScreenState();
}

class _SpotlightScreenState extends State<SpotlightScreen> {
  final _api = MemberApi.instance;
  Map<String, dynamic>? _info;
  String? _error;
  String? _selected;
  bool _busy = false;
  Timer? _tick;

  late final Razorpay _razorpay = Razorpay()
    ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _paid)
    ..on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      if (!mounted) return;
      setState(() => _busy = false);
      jsToast(context, r.message ?? 'Payment was not completed');
    });

  List<Map<String, dynamic>> get _packs =>
      [...((_info?['packs'] as List?) ?? const []).whereType<Map>().map((p) => p.cast<String, dynamic>())];
  int get _left => (_info?['spotlightsLeft'] as num?)?.toInt() ?? 0;
  DateTime? get _until {
    final u = DateTime.tryParse('${_info?['spotlightUntil'] ?? ''}')?.toLocal();
    return u != null && u.isAfter(DateTime.now()) ? u : null;
  }

  @override
  void initState() {
    super.initState();
    _load();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _until != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final info = await _api.spotlightInfo();
      if (!mounted) return;
      setState(() {
        _info = info;
        _error = null;
        final ids = _packs.map((p) => '${p['_id']}').toList();
        if (_selected == null || !ids.contains(_selected)) _selected = ids.isEmpty ? null : ids.first;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _buy() async {
    final id = _selected;
    if (id == null || _busy) return;
    setState(() => _busy = true);
    try {
      final r = await _api.orderAddon(id);
      if (!mounted) return;
      final pack = (r['pack'] as Map?)?.cast<String, dynamic>() ?? const {};
      final m = context.read<MemberProvider>();
      _razorpay.open({
        'key': r['keyId'],
        'amount': r['amount'], // already in paise
        'currency': r['currency'] ?? 'INR',
        'name': 'Abhyasi Matrimony',
        'description': '${pack['title'] ?? 'Spotlight pack'}',
        'order_id': r['orderId'],
        'prefill': {if (m.name.isNotEmpty) 'name': m.name},
        'theme': {'color': '#C4223C'},
      });
    } on ApiException catch (e) {
      if (mounted) {
        jsToast(context, e.message);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _paid(PaymentSuccessResponse r) async {
    try {
      final v = await _api.verifyAddon(
          orderId: r.orderId ?? '', paymentId: r.paymentId ?? '', signature: r.signature ?? '');
      if (!mounted) return;
      jsToast(context, '${v['message'] ?? 'Spotlights added'}');
      await _load();
    } on ApiException catch (e) {
      if (mounted) jsToast(context, e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _activate() async {
    if (_busy) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Start your spotlight?', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: _ink)),
        content: Text(
            'For the next 24 hours your profile is shown first to your matches. '
            'You have $_left ${_left == 1 ? 'spotlight' : 'spotlights'}; this uses one.',
            style: Js.body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('NOT NOW', style: TextStyle(color: Js.muted))),
          TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('START', style: TextStyle(color: Js.red, fontWeight: FontWeight.w700))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _api.startSpotlight();
      if (!mounted) return;
      jsToast(context, 'Spotlight is on for 24 hours');
      await _load();
      if (mounted) context.read<MemberProvider>().refresh();
    } on ApiException catch (e) {
      if (mounted) jsToast(context, e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  void _back() => context.canPop() ? context.pop() : context.go('/');

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(children: [
        RefreshIndicator(
          color: Js.red,
          onRefresh: _load,
          child: ListView(padding: EdgeInsets.zero, children: [
            _header(top),
            if (_info == null)
              Padding(
                padding: const EdgeInsets.all(40),
                child: Center(
                  child: _error == null
                      ? const CircularProgressIndicator(color: Js.red)
                      : Column(children: [
                          Text(_error!, textAlign: TextAlign.center, style: Js.body),
                          TextButton(onPressed: _load, child: const Text('Try again', style: TextStyle(color: Js.red))),
                        ]),
                ),
              )
            else
              ..._content(),
            const SizedBox(height: 30),
          ]),
        ),
        Positioned(
          top: top + 4,
          left: 4,
          child: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back, color: Colors.white, size: 26),
            onPressed: _back,
          ),
        ),
      ]),
    );
  }

  Widget _header(double top) {
    final m = context.watch<MemberProvider>();
    final url = m.photoUrl(width: 320);
    final initials = m.name.trim().isEmpty
        ? ''
        : m.name.trim().split(RegExp(r'\s+')).take(2).map((w) => w[0].toUpperCase()).join();
    const photo = 94.0;
    return SizedBox(
      height: top + 380,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _SunburstPainter(centerY: top + 140))),
        // the photo with a white ring
        Positioned(
          top: top + 140 - photo / 2 - 5,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: photo + 10,
              height: photo + 10,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Colors.orange.withValues(alpha: 0.25), blurRadius: 16)],
              ),
              child: ClipOval(
                child: url == null
                    ? Container(
                        color: const Color(0xFFFFE2C7),
                        alignment: Alignment.center,
                        child: Text(initials,
                            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: Color(0xFFE0782E))),
                      )
                    : CachedNetworkImage(imageUrl: url, fit: BoxFit.cover),
              ),
            ),
          ),
        ),
        // sparkles around the photo
        Positioned(top: top + 70, left: 0, right: 0, child: const _Sparkle(size: 18, dx: -58)),
        Positioned(top: top + 102, left: 0, right: 0, child: const _Sparkle(size: 18, dx: 86)),
        Positioned(top: top + 182, left: 0, right: 0, child: const _Sparkle(size: 30, dx: -87)),
        Positioned(
          top: top + 255,
          left: 26,
          right: 26,
          child: const Column(children: [
            Text('Introducing Spotlight',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: _ink, letterSpacing: -0.2)),
            SizedBox(height: 10),
            Text('Be shown to 5x more matches for 24 hrs & appear on top of recommendations',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 16.5, color: _soft, height: 1.45)),
          ]),
        ),
      ]),
    );
  }

  List<Widget> _content() {
    final until = _until;
    final packs = _packs;
    final unverified = _info?['isVerified'] == false;
    return [
      if (unverified)
        _note(Icons.info_outline, 'Your profile is waiting for verification. A spotlight can start once it is verified.'),
      if (until != null) _runningCard(until),
      if (until == null && _left > 0) ...[
        _ownedCard(),
        _button('Activate Spotlight', _activate),
      ],
      if (packs.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 30, 24, 0),
          child: Text(
              _left > 0 || until != null ? '' : 'Spotlight is not available right now. Please check again later.',
              textAlign: TextAlign.center,
              style: Js.body.copyWith(color: _soft)),
        )
      else ...[
        Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 14),
          child: Text(_left > 0 || until != null ? 'GET MORE SPOTLIGHTS' : 'HERE’S WHAT YOU’LL GET',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, letterSpacing: 1, color: Color(0xFF6E7A8E))),
        ),
        for (final p in packs) _packCard(p, selectable: packs.length > 1),
        const SizedBox(height: 34),
        _button('Continue To Make Payment', _buy, outlined: _left > 0 && until == null),
      ],
    ];
  }

  Widget _packCard(Map<String, dynamic> p, {required bool selectable}) {
    final id = '${p['_id']}';
    final sel = !selectable || id == _selected;
    final qty = (p['quantity'] as num?)?.toInt() ?? 0;
    final price = NumberFormat.decimalPattern('en_IN').format((p['price'] as num?) ?? 0);
    final desc = '${p['description'] ?? ''}'.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: sel && selectable ? const Color(0xFFF4A261) : _peach, width: sel && selectable ? 2 : 1.6),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: selectable ? () => setState(() => _selected = id) : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
            child: Column(children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: '$qty ${qty == 1 ? 'spotlight' : 'spotlights'}',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: _ink)),
                  TextSpan(text: '  / ${p['currency'] == 'USD' ? '\$' : '₹'} $price', style: const TextStyle(fontSize: 18.5, color: _soft)),
                ]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                desc.isEmpty ? 'You can activate each spotlight when you want to highlight your profile for 24 hrs' : desc,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: _soft, height: 1.45),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _ownedCard() => Container(
        margin: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: BoxDecoration(color: const Color(0xFFFFF4EA), borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          const Icon(Icons.auto_awesome, color: Color(0xFFF08A24), size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('You have $_left ${_left == 1 ? 'spotlight' : 'spotlights'}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _ink)),
              const SizedBox(height: 3),
              const Text('Start one whenever you want to be seen more, for 24 hrs.',
                  style: TextStyle(fontSize: 14, color: _soft, height: 1.35)),
            ]),
          ),
        ]),
      );

  Widget _runningCard(DateTime until) {
    final left = until.difference(DateTime.now());
    String two(int n) => n.toString().padLeft(2, '0');
    final clock = '${two(left.inHours)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';
    final when = DateFormat('h:mm a, d MMM').format(until);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 6),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFFA24A), Color(0xFFF26B3A)]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(children: [
        const Text('Your spotlight is on', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
        const SizedBox(height: 6),
        Text(clock,
            style: const TextStyle(
                fontSize: 30, fontWeight: FontWeight.w700, color: Colors.white, fontFeatures: [FontFeature.tabularFigures()])),
        const SizedBox(height: 4),
        Text('until $when${_left > 0 ? ' · $_left more left' : ''}',
            style: const TextStyle(fontSize: 14, color: Colors.white)),
      ]),
    );
  }

  Widget _note(IconData icon, String text) => Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Js.greyBg, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: _soft),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, color: _soft, height: 1.35))),
        ]),
      );

  Widget _button(String label, VoidCallback onTap, {bool outlined = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          height: 48,
          child: outlined
              ? OutlinedButton(
                  onPressed: _busy ? null : onTap,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Js.red,
                    side: const BorderSide(color: Js.red, width: 1.4),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(label, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
                )
              : FilledButton(
                  onPressed: _busy ? null : onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: Js.red,
                    disabledBackgroundColor: Js.red.withValues(alpha: 0.6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _busy
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                      : Text(label, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
        ),
      );
}

/// Orange rays from behind the photo, fading to white at the bottom.
class _SunburstPainter extends CustomPainter {
  final double centerY;
  _SunburstPainter({required this.centerY});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, 0.35, 0.7, 1],
          colors: [Color(0xFFFF9A3D), Color(0xFFFFBF84), Color(0xFFFFE9D6), Colors.white],
        ).createShader(rect),
    );
    final c = Offset(size.width / 2, centerY);
    final r = size.longestSide * 1.5;
    const rays = 18;
    final ray = Paint()..color = Colors.white.withValues(alpha: 0.16);
    for (var i = 0; i < rays; i++) {
      final a = (i / rays) * 2 * math.pi - math.pi / 2;
      const w = math.pi / rays * 0.55;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * math.cos(a - w), c.dy + r * math.sin(a - w))
        ..lineTo(c.dx + r * math.cos(a + w), c.dy + r * math.sin(a + w))
        ..close();
      canvas.drawPath(path, ray);
    }
    // soft white wash over the lower part so the text reads well
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, 0.55, 0.95],
          colors: [Color(0x00FFFFFF), Color(0x66FFFFFF), Colors.white],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _SunburstPainter old) => old.centerY != centerY;
}

/// A four-pointed white sparkle, [dx] from the centre line.
class _Sparkle extends StatelessWidget {
  final double size;
  final double dx;
  const _Sparkle({required this.size, required this.dx});

  @override
  Widget build(BuildContext context) => Center(
        child: Transform.translate(
          offset: Offset(dx, 0),
          child: CustomPaint(size: Size.square(size), painter: _SparklePainter()),
        ),
      );
}

class _SparklePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2;
    final k = r * 0.22;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + k, c.dy - k, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + k, c.dy + k, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - k, c.dy + k, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - k, c.dy - k, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white.withValues(alpha: 0.95));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
