import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/js.dart';
import '../../services/settings_service.dart';

/// Help & Support (reference: big bold title, rows with a title, grey description
/// and a chevron, "Made with love in India" at the bottom).
class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});

  static const _faqs = [
    ('How do I update my profile?', 'Go to Settings > Edit Profile to update your information.'),
    ('How do I change my password?', 'Go to Settings > Change Password to update your password.'),
    ('How do I upgrade my membership?', 'Go to the Membership tab to view and upgrade your plan.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: Js.ink),
          onPressed: () {
            if (Navigator.canPop(context)) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            const Text('Help & Support', style: Js.h1),
            const SizedBox(height: 6),
            const Text(
              'Get help with your account and find answers to common questions.',
              style: TextStyle(fontSize: 15, color: Js.text, height: 1.35),
            ),
            const SizedBox(height: 14),
            _row(
              icon: Icons.help_outline,
              color: Js.purple,
              soft: Js.purpleSoft,
              title: 'Frequently Asked Questions',
              subtitle: 'Get answers to common queries about your profile, password & membership',
              onTap: () => _showFaqs(context),
            ),
            _row(
              icon: Icons.email_outlined,
              color: Js.red,
              soft: Js.redSoft,
              title: 'Email',
              subtitle: SettingsService.settings.value.supportEmail,
              onTap: () async {
                final uri = SettingsService.settings.value.emailUri;
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri);
                }
              },
            ),
            _row(
              icon: Icons.phone_outlined,
              color: Js.green,
              soft: const Color(0xFFE6F4EA),
              title: 'Phone',
              subtitle: '+91-9450312512',
              onTap: () async {
                final uri = Uri.parse('tel:+919450312512');
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri);
                }
              },
            ),
            _row(
              icon: Icons.rate_review_outlined,
              color: Js.orange,
              soft: Js.orangeSoft,
              title: 'Feedback',
              subtitle: 'Tell us what you liked or what we can improve',
              onTap: () => context.push('/feedback'),
            ),
            const SizedBox(height: 36),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Made with ', style: TextStyle(fontSize: 15, color: Js.muted)),
                Icon(Icons.favorite, size: 18, color: Js.red),
                Text(' in India', style: TextStyle(fontSize: 15, color: Js.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _row({
    required IconData icon,
    required Color color,
    required Color soft,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Js.line))),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Js.ink)),
                  const SizedBox(height: 3),
                  Text(subtitle, style: const TextStyle(fontSize: 14, color: Js.muted, height: 1.3)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: Color(0xFF5F6673)),
          ],
        ),
      ),
    );
  }

  void _showFaqs(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 20, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14),
                child: Text('Frequently Asked Questions', style: Js.h2),
              ),
              const SizedBox(height: 8),
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: Column(
                  children: [
                    for (final f in _faqs)
                      ExpansionTile(
                        iconColor: Js.red,
                        collapsedIconColor: Js.muted,
                        title: Text(f.$1,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Js.ink)),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        children: [Text(f.$2, style: Js.body)],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
