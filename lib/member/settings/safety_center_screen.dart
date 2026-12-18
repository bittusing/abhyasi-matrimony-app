import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../theme/js.dart';

/// Safety Center: tips, privacy, report/block and where to get help.
class SafetyCenterScreen extends StatelessWidget {
  const SafetyCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, Color color, String label, VoidCallback onTap) => Material(
          color: Colors.white,
          elevation: 2,
          shadowColor: Colors.black12,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(icon, color: color, size: 30),
                    Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Js.ink)),
                  ]),
            ),
          ),
        );
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: ListView(padding: const EdgeInsets.symmetric(horizontal: 18), children: [
        const Text('Safety Center', style: Js.h1),
        const SizedBox(height: 6),
        const Text(
            'We are committed to protecting you in your search for a life partner. Explore how we help you stay safe!',
            style: TextStyle(fontSize: 14.5, color: Js.text, height: 1.35)),
        const SizedBox(height: 22),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 1.9,
          children: [
            tile(Icons.lightbulb, Js.gold, 'Online/ Personal Tips', () => _tips(context)),
            tile(Icons.shield, const Color(0xFF2BA6A0), 'Privacy Settings', () => context.push('/privacy-settings')),
            tile(Icons.do_not_disturb_on, Js.orange, 'Report/Block Profile', () => _reportHelp(context)),
            tile(Icons.favorite, Js.red, 'Mental Wellbeing', () => _wellbeing(context)),
          ],
        ),
        const SizedBox(height: 28),
        const Text("We're here for you", style: Js.h2),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(color: Js.greyBg, shape: BoxShape.circle),
            child: const Icon(Icons.support_agent, color: Js.text),
          ),
          title: const Text('Help & Support',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: Js.ink)),
          subtitle: const Text('Contact our team if someone makes you uncomfortable', style: Js.small),
          onTap: () => context.push('/help'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(color: Js.greyBg, shape: BoxShape.circle),
            child: const Icon(Icons.local_police_outlined, color: Js.text),
          ),
          title: const Text('Other resources',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: Js.ink)),
          subtitle: const Text('Cyber crime helpline 1930 and cybercrime.gov.in', style: Js.small),
        ),
      ]),
    );
  }

  void _sheet(BuildContext context, String title, List<String> points) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Js.h2),
              const SizedBox(height: 14),
              for (final p in points)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(
                        padding: EdgeInsets.only(top: 3), child: Icon(Icons.check_circle, size: 18, color: Js.green)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(p, style: Js.body)),
                  ]),
                ),
            ]),
          ),
        ),
      );

  void _tips(BuildContext context) => _sheet(context, 'Stay safe online and in person', const [
        'Never send money or share bank, card or OTP details with anyone you meet here.',
        'Talk on the app first. Share your phone number only when you feel comfortable.',
        'Meet for the first time in a public place and tell your family where you are going.',
        'Verify details like job and family before taking things forward.',
        'Report anyone who asks for money, is abusive or pretends to be someone else.',
      ]);

  void _reportHelp(BuildContext context) => _sheet(context, 'Report or block a profile', const [
        'Open the profile and tap the ⋮ button at the top.',
        'Block hides you from each other and stops all messages.',
        'Tell our team through Help & Support about anything suspicious. Your report stays private.',
      ]);

  void _wellbeing(BuildContext context) => _sheet(context, 'Take care of yourself', const [
        'Finding a partner takes time. A declined interest is not a judgement of you.',
        'Take breaks when you feel tired of the search.',
        'Talk to family and friends you trust about how you feel.',
        'If you feel very low, call the Tele-MANAS helpline 14416 (free, 24x7).',
      ]);
}
