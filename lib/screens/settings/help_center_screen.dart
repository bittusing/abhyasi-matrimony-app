import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/js.dart';
import '../../services/settings_service.dart';
import '../../services/version_service.dart';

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
              'You can get in touch with us for any query or help needed',
              style: TextStyle(fontSize: 14.5, color: Js.text, height: 1.35),
            ),
            const SizedBox(height: 10),
            _row(
              title: 'Frequently Asked Questions',
              subtitle: 'Get answers to common queries about memberships, privacy settings & more',
              onTap: () => _showFaqs(context),
            ),
            _row(
              title: 'Email Support',
              subtitle: 'Write to us at ${SettingsService.settings.value.supportEmail}',
              onTap: () async {
                final uri = SettingsService.settings.value.emailUri;
                if (await canLaunchUrl(uri)) await launchUrl(uri);
              },
            ),
            _row(
              title: 'Call Support',
              subtitle: 'Talk to our team at ${SettingsService.settings.value.supportPhone}',
              onTap: () async {
                final uri = SettingsService.settings.value.phoneUri;
                if (await canLaunchUrl(uri)) await launchUrl(uri);
              },
            ),
            _row(
              title: 'Feedback',
              subtitle: 'Tell us what you liked or what we can improve',
              onTap: () => context.push('/feedback'),
            ),
            _row(
              titleSpan: TextSpan(children: [
                const TextSpan(text: 'About Us'),
                if (VersionService.appVersion.value.isNotEmpty)
                  TextSpan(
                      text: ' (Version ${VersionService.appVersion.value})',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: Js.muted)),
              ]),
              subtitleWidget: const Row(children: [
                Text('Made with ', style: TextStyle(fontSize: 13.5, color: Js.text)),
                Icon(Icons.favorite, size: 15, color: Js.red),
                Text(' in India', style: TextStyle(fontSize: 13.5, color: Js.text)),
              ]),
              onTap: () => context.push('/terms'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row({
    String? title,
    InlineSpan? titleSpan,
    String? subtitle,
    Widget? subtitleWidget,
    required VoidCallback onTap,
  }) {
    const titleStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Js.ink);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Js.line))),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(titleSpan ?? TextSpan(text: title), style: titleStyle),
                  const SizedBox(height: 3),
                  subtitleWidget ??
                      Text(subtitle ?? '', style: const TextStyle(fontSize: 13.5, color: Js.text, height: 1.3)),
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
