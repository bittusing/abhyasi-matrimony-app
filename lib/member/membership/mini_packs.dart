import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
import '../widgets/js_form.dart' show JsAppBar;

/// What each pack type adds, and the balance it fills.
class _Kind {
  final String one, many, balance, about;
  final IconData icon;
  final Color color, soft;
  const _Kind(this.one, this.many, this.balance, this.about, this.icon, this.color, this.soft);
}

const _kinds = {
  'kundli': _Kind('Kundli Milan', 'Kundli Milan', 'kundliMatches',
      'Check compatibility with profiles and see the full guna report', Icons.stars_rounded, Js.purple, Js.purpleSoft),
  'spotlight': _Kind('Spotlight', 'Spotlight', 'spotlights', 'Be shown to 5x more matches for 24 hrs',
      Icons.auto_awesome, Js.orange, Js.orangeSoft),
  'superInterest': _Kind('Super Interest', 'Super Interests', 'superInterests',
      'Stand out to matches and get a faster response', Icons.favorite_rounded, Color(0xFFE5486B), Js.redSoft),
};

/// "Other mini packs": small packs bought on their own (Razorpay), used after what the plan gives.
/// [only] shows one type (e.g. from the Kundli Milan page); [onBought] runs after a pack is added.
class MiniPacks extends StatefulWidget {
  const MiniPacks({super.key, this.only, this.onBought, this.title = 'Other mini packs'});
  final String? only;
  final VoidCallback? onBought;
  final String title;

  @override
  State<MiniPacks> createState() => _MiniPacksState();
}

class _MiniPacksState extends State<MiniPacks> {
  final _api = MemberApi.instance;
  List<Map<String, dynamic>> _packs = const [];
  Map<String, dynamic> _balances = const {};
  bool _loaded = false;
  String? _buying;

  late final Razorpay _razorpay = Razorpay()
    ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _paid)
    ..on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      if (!mounted) return;
      setState(() => _buying = null);
      jsToast(context, r.message ?? 'Payment was not completed');
    });

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await _api.addonPacks();
      if (!mounted) return;
      setState(() {
        _packs = [
          for (final p in (r['packs'] as List?) ?? const [])
            if (p is Map && _kinds.containsKey(p['type']) && (widget.only == null || p['type'] == widget.only))
              p.cast<String, dynamic>()
        ];
        _balances = (r['balances'] as Map?)?.cast<String, dynamic>() ?? const {};
        _loaded = true;
      });
    } on ApiException {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _buy(Map<String, dynamic> p) async {
    if (_buying != null) return;
    setState(() => _buying = '${p['_id']}');
    try {
      final r = await _api.orderAddon('${p['_id']}');
      if (!mounted) return;
      final m = context.read<MemberProvider>();
      _razorpay.open({
        'key': r['keyId'],
        'amount': r['amount'], // already in paise
        'currency': r['currency'] ?? 'INR',
        'name': 'Abhyasi Matrimony',
        'description': '${p['title']}',
        'order_id': r['orderId'],
        'prefill': {if (m.name.isNotEmpty) 'name': m.name},
        'theme': {'color': '#C4223C'},
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _buying = null);
      jsToast(context, e.message);
    }
  }

  Future<void> _paid(PaymentSuccessResponse r) async {
    try {
      final v =
          await _api.verifyAddon(orderId: r.orderId ?? '', paymentId: r.paymentId ?? '', signature: r.signature ?? '');
      if (!mounted) return;
      jsToast(context, '${v['message'] ?? 'Pack added'}');
      await _load();
      widget.onBought?.call();
      if (mounted) context.read<MemberProvider>().refreshPlan().ignore();
    } on ApiException catch (e) {
      if (mounted) jsToast(context, e.message);
    }
    if (mounted) setState(() => _buying = null);
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _packs.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (widget.title.isNotEmpty) ...[
        Text(widget.title, style: Js.h1.copyWith(fontSize: 24)),
        const SizedBox(height: 18),
      ],
      for (final p in _packs) _row(p),
    ]);
  }

  Widget _row(Map<String, dynamic> p) {
    final kind = _kinds[p['type']]!;
    final qty = (p['quantity'] as num?)?.toInt() ?? 0;
    final price = NumberFormat.decimalPattern(p['currency'] == 'USD' ? 'en_US' : 'en_IN').format((p['price'] as num?) ?? 0);
    final left = (_balances[kind.balance] as num?)?.toInt() ?? 0;
    final desc = '${p['description'] ?? ''}'.trim();
    final busy = _buying == '${p['_id']}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.white,
        elevation: 1.5,
        shadowColor: const Color(0x33000000),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: _buying == null ? () => _buy(p) : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 16, 18),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: kind.soft, shape: BoxShape.circle),
                child: Icon(kind.icon, color: kind.color, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$qty ${qty == 1 ? kind.one : kind.many}',
                      style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Js.ink)),
                  const SizedBox(height: 6),
                  Text(desc.isNotEmpty ? desc : kind.about,
                      style: const TextStyle(fontSize: 14, color: Js.text, height: 1.3)),
                  if (left > 0) ...[
                    const SizedBox(height: 6),
                    Text('You have $left left',
                        style: TextStyle(fontSize: 12.5, color: kind.color, fontWeight: FontWeight.w600)),
                  ],
                ]),
              ),
              const SizedBox(width: 10),
              busy
                  ? const SizedBox(
                      width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Js.red))
                  : Text('${_symbol(p['currency'])}$price', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Js.ink)),
            ]),
          ),
        ),
      ),
    );
  }
}

String _symbol(dynamic currency) => '$currency' == 'USD' ? '\$' : '₹';

/// A page with only the packs of one type, opened when something has run out (e.g. Kundli Milan).
class MiniPacksScreen extends StatelessWidget {
  const MiniPacksScreen({super.key, this.only});
  final String? only;

  @override
  Widget build(BuildContext context) {
    final kind = _kinds[only];
    return Scaffold(
      backgroundColor: Js.greyBg,
      appBar: JsAppBar(title: kind == null ? 'Mini packs' : '${kind.many} packs'),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        MiniPacks(only: only, title: '', onBought: () => Navigator.of(context).maybePop(true)),
      ]),
    );
  }
}
