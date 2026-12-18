import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../member/widgets/js_form.dart';
import '../../services/settings_service.dart';
import '../../theme/js.dart';

/// "Policies": links to the Privacy Policy and Terms & Conditions (texts edited in the admin panel)
/// and the support contact.
class PolicyScreen extends StatelessWidget {
  const PolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String title, VoidCallback onTap) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
          leading: Icon(icon, color: Js.text, size: 24),
          title: Text(title, style: const TextStyle(fontSize: 16, color: Js.ink)),
          trailing: const Icon(Icons.chevron_right, color: Js.muted),
          onTap: onTap,
        );
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const JsAppBar(title: 'Policies'),
      body: ValueListenableBuilder<SiteSettings>(
        valueListenable: SettingsService.settings,
        builder: (context, s, _) => ListView(
          children: [
            row(Icons.privacy_tip_outlined, 'Privacy Policy', () => context.push('/privacy')),
            const Divider(height: 1, color: Js.line),
            row(Icons.description_outlined, 'Terms & Conditions', () => context.push('/terms')),
            const Divider(height: 1, color: Js.line),
            row(Icons.mail_outline, 'Write to us at ${s.supportEmail}',
                () => launchUrl(Uri.parse('mailto:${s.supportEmail}')).catchError((_) => false)),
          ],
        ),
      ),
    );
  }
}
