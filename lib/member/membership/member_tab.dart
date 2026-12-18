import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import 'mini_packs.dart';
import '../../theme/js.dart';
import '../widgets/member_actions.dart';

IconData benefitIcon(String key) => switch (key) {
      'contactViews' => Icons.contact_page_outlined,
      'superInterests' => Icons.volunteer_activism_outlined,
      'spotlights' => Icons.auto_awesome_outlined,
      'chat' => Icons.forum_outlined,
      'profileVisitors' => Icons.person_search_outlined,
      'goldBadge' => Icons.workspace_premium_outlined,
      'contactSharing' => Icons.phone_forwarded_outlined,
      'topProfiles' => Icons.trending_up,
      _ => Icons.check_circle_outline,
    };

const _tints = [
  (Color(0xFFE6F0FD), Color(0xFF3B7DDD)),
  (Js.purpleSoft, Js.purple),
  (Js.redSoft, Js.red),
  (Color(0xFFFDE9F1), Color(0xFFD6487E)),
  (Js.orangeSoft, Js.orange),
  (Color(0xFFE6F6EC), Js.green),
];

/// The Member tab: my plan with what is left, spotlight, and the plans to buy.
class MemberTab extends StatefulWidget {
  const MemberTab({super.key});

  @override
  State<MemberTab> createState() => _MemberTabState();
}

class _MemberTabState extends State<MemberTab> {
  final _api = MemberApi.instance;
  List<Map<String, dynamic>> _plans = [];
  bool _loading = true;
  bool _showAll = false;
  String? _buying;
  late final Razorpay _razorpay = Razorpay()
    ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _paid)
    ..on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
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
      final r = await Future.wait([_api.plans(), context.read<MemberProvider>().refreshPlan()]);
      if (mounted) setState(() => _plans = r[0] as List<Map<String, dynamic>>);
    } on ApiException catch (e) {
      if (mounted) jsToast(context, e.message);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _buy(Map<String, dynamic> plan) async {
    final id = '${plan['_id']}';
    setState(() => _buying = id);
    try {
      final r = await _api.buyPlan(id);
      if (!mounted) return;
      if (r['activated'] == true) {
        jsToast(context, '${r['message'] ?? 'Your plan is active'}');
        await context.read<MemberProvider>().refresh();
        setState(() => _buying = null);
        return;
      }
      _razorpay.open({
        'key': r['keyId'],
        'amount': (r['amount'] as num?) ?? 0, // the server sends paise already
        'currency': r['currency'] ?? 'INR',
        'name': 'Abhyasi Matrimony',
        'description': 'Membership: ${plan['planName']}',
        'order_id': r['orderId'],
        'theme': {'color': '#BB0339'},
      });
    } on ApiException catch (e) {
      if (mounted) {
        jsToast(context, e.message);
        setState(() => _buying = null);
      }
    }
  }

  Future<void> _paid(PaymentSuccessResponse r) async {
    try {
      await _api.verifyPayment(r.orderId ?? '');
      if (!mounted) return;
      jsToast(context, 'Payment successful. Your plan is active.');
      await context.read<MemberProvider>().refresh();
    } on ApiException catch (e) {
      if (mounted) jsToast(context, e.message);
    }
    if (mounted) setState(() => _buying = null);
  }

  Future<void> _spotlight() async {
    final m = context.read<MemberProvider>();
    final b = m.plan?.benefit('spotlights');
    if (b == null || (b.remaining ?? 0) <= 0) {
      // Spotlights can also be bought on their own, or come from a pack bought earlier.
      context.push('/spotlight');
      return;
    }
    final yes = await MemberActions.confirmSpend(context,
        title: 'Start a Spotlight?',
        text: 'Your profile is shown first to your matches for the next 24 hours.',
        left: '${b.remaining} of ${b.total} spotlights left');
    if (yes != true || !mounted) return;
    try {
      await _api.startSpotlight();
      if (!mounted) return;
      jsToast(context, 'Spotlight is on for 24 hours');
      await m.refresh();
    } on ApiException catch (e) {
      if (mounted) jsToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = context.watch<MemberProvider>();
    final plan = m.plan;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: Js.red,
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.push('/help'),
              child:
                  const Text('Need help?', style: TextStyle(color: Js.red, fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
          if (!m.planLoaded || _loading)
            const Padding(padding: EdgeInsets.all(60), child: Center(child: CircularProgressIndicator(color: Js.red)))
          else ...[
            if (plan != null) _planCard(plan) else _freeCard(),
            if (plan?.has('spotlights') == true) _spotlightCard(m),
            Container(
              margin: const EdgeInsets.only(top: 22),
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
              decoration: const BoxDecoration(
                color: Color(0xFFF1F3F6),
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (_plans.isNotEmpty)
                  Text(
                      _plans.length == 1
                          ? (plan == null ? 'Your plan' : 'Renew your plan')
                          : (plan == null ? 'Choose your plan' : 'Extend or change your plan'),
                      style: Js.h1.copyWith(fontSize: 24)),
                const SizedBox(height: 14),
                for (final p in _plans) _planOption(p, current: plan?.planName == p['planName']),
                const SizedBox(height: 12),
                MiniPacks(onBought: () => context.read<MemberProvider>().refreshPlan().ignore()),
              ]),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _planCard(MyPlan plan) {
    final counts = plan.benefits.where((b) => b.type == 'count').toList();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
      decoration: Js.card(),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(style: Js.h1.copyWith(fontSize: 24), children: [
                const TextSpan(text: 'You are a\n'),
                TextSpan(text: plan.planName, style: const TextStyle(color: Js.red)),
                const TextSpan(text: ' member!'),
              ])),
              const SizedBox(height: 8),
              if (plan.expiry != null)
                Text('Plan is valid till ${DateFormat('d MMMM yyyy').format(plan.expiry!.toLocal())}',
                    style: Js.body.copyWith(fontSize: 14)),
            ]),
          ),
          SizedBox(
            width: 92,
            height: 92,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: (plan.daysLeft / plan.totalDays).clamp(0, 1).toDouble(),
                  strokeWidth: 7,
                  backgroundColor: Js.line,
                  color: plan.daysLeft <= 7 ? Js.orange : const Color(0xFF5CC77E),
                  strokeCap: StrokeCap.round,
                ),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${plan.daysLeft}', style: Js.h1.copyWith(fontSize: 26)),
                const Text('Days left', style: TextStyle(fontSize: 12, color: Js.text)),
              ]),
            ]),
          ),
        ]),
        const Divider(height: 30, color: Js.line),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 0.98,
          children: [
            for (final (i, b) in (_showAll ? plan.benefits : plan.benefits.take(6)).indexed)
              Column(children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(color: _tints[i % _tints.length].$1, shape: BoxShape.circle),
                  child: Icon(benefitIcon(b.key), color: _tints[i % _tints.length].$2, size: 25),
                ),
                const SizedBox(height: 8),
                Text(b.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 13.5, color: Js.text, height: 1.2)),
              ]),
          ],
        ),
        if (_showAll)
          for (final b in counts)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Js.greyBg, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(TextSpan(children: [
                  TextSpan(text: '${b.remaining ?? 0}', style: Js.h2.copyWith(color: Js.red)),
                  TextSpan(text: ' of ${b.total ?? 0} ${b.label} left', style: Js.h3),
                ])),
                const SizedBox(height: 4),
                Text(b.description, style: Js.small),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (b.total ?? 0) == 0 ? 0 : (b.remaining ?? 0) / b.total!,
                  color: Js.red,
                  backgroundColor: Js.line,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(4),
                ),
              ]),
            ),
        TextButton(
          onPressed: () => setState(() => _showAll = !_showAll),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(_showAll ? 'Show less' : 'View all benefits', style: Js.link.copyWith(fontSize: 15)),
            Icon(_showAll ? Icons.expand_less : Icons.expand_more, color: Js.red),
          ]),
        ),
      ]),
    );
  }

  Widget _freeCard() => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(20),
        decoration: Js.card(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(TextSpan(style: Js.h1.copyWith(fontSize: 24), children: const [
            TextSpan(text: 'Upgrade to '),
            TextSpan(text: 'Pro', style: TextStyle(color: Js.red)),
            TextSpan(text: ' and\nconnect faster'),
          ])),
          const SizedBox(height: 10),
          const Text('View contact numbers, chat with anyone, send Super Interests and see who visited your profile.',
              style: Js.body),
        ]),
      );

  Widget _spotlightCard(MemberProvider m) {
    final until = m.spotlightUntil;
    final active = until != null && until.isAfter(DateTime.now());
    final b = m.plan!.benefit('spotlights')!;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFFF4E6), Color(0xFFFFE6CC)]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        Container(
          width: 50,
          height: 50,
          decoration: const BoxDecoration(color: Js.orange, shape: BoxShape.circle),
          child: const Icon(Icons.auto_awesome, color: Colors.white),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(active ? 'Spotlight is on' : 'Spotlight', style: Js.h3),
            const SizedBox(height: 3),
            Text(
                active
                    ? 'You are shown first until ${DateFormat('d MMM, h:mm a').format(until.toLocal())}'
                    : 'Be shown first to your matches for 24 hrs · ${b.remaining ?? 0} left',
                style: Js.small.copyWith(color: Js.text)),
          ]),
        ),
        if (!active)
          FilledButton(
            onPressed: _spotlight,
            style: FilledButton.styleFrom(backgroundColor: Js.orange),
            child: const Text('Use'),
          ),
      ]),
    );
  }

  Widget _planOption(Map<String, dynamic> p, {required bool current}) {
    final amount = (p['membershipAmount'] as num?) ?? 0;
    final months = (p['duration'] as num?)?.toInt() ?? 0;
    final benefits = [
      for (final b in (p['benefits'] as List?) ?? const [])
        if (b is Map) PlanBenefit.fromJson(b.cast())
    ];
    final popular = p['isPopular'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: popular ? Js.red : Colors.transparent, width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (popular)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: const BoxDecoration(
              color: Js.red,
              borderRadius: BorderRadius.only(topLeft: Radius.circular(14), bottomRight: Radius.circular(12)),
            ),
            child: const Text('Most popular',
                style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${p['planName']}', style: Js.h2)),
              Text(amount == 0 ? 'Free' : '₹${NumberFormat('#,##,###').format(amount)}',
                  style: Js.h2.copyWith(color: Js.red)),
            ]),
            if (months > 0) Text('$months ${months == 1 ? 'month' : 'months'}', style: Js.small),
            const SizedBox(height: 10),
            for (final b in benefits)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(children: [
                  const Icon(Icons.check_circle, size: 17, color: Js.green),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(b.type == 'count' ? '${b.total} ${b.label}' : b.label,
                        style: const TextStyle(fontSize: 14.5, color: Js.text)),
                  ),
                ]),
              ),
            const SizedBox(height: 10),
            JsButton(
                current
                    ? 'Current plan · Renew'
                    : amount == 0
                        ? 'Activate for free'
                        : 'Continue to pay',
                outlined: current,
                busy: _buying == '${p['_id']}',
                onPressed: _buying == null ? () => _buy(p) : null),
          ]),
        ),
      ]),
    );
  }
}
