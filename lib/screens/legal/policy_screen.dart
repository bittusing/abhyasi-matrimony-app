import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../member/widgets/js_form.dart';
import '../../theme/js.dart';

class PolicyScreen extends StatelessWidget {
  const PolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final policies = [
      {
        'title': 'Data privacy',
        'body':
            'All personally identifiable information is encrypted at rest. Phone numbers, documents, and chat transcripts stay hidden until both parties consent to share.',
      },
      {
        'title': 'Profile verification',
        'body':
            'We follow a three-layer KYC process (ID proof, selfie video, and human review). Suspicious profiles are auto-flagged and escalated to the trust & safety pod.',
      },
      {
        'title': 'Payment & refunds',
        'body':
            'Membership charges (₹499 / ₹799 / ₹999) unlock platform-wide access for their duration. Direct course or feature purchases stay active for one year, aligned with monetization rules shared earlier.',
      },
      {
        'title': 'Community standards',
        'body':
            'Respectful, harassment-free communication is mandatory. Report buttons are embedded across the product and route directly to moderators within 6 hours.',
      },
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const JsAppBar(title: 'Policies & Trust'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Policies & trust',
                style: TextStyle(
                  color: Js.red,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Transparent, human-centered safeguards.',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Js.ink, height: 1.25),
              ),
              const SizedBox(height: 8),
              const Text(
                'These summaries mirror the AbhyasiMatrimony policy flow. Swap this static content with markdown pulled from your CMS/API after integration.',
                style: _intro,
              ),
              const SizedBox(height: 26),
              ...policies.map((policy) => Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(policy['title'] as String, style: _heading),
                        const SizedBox(height: 8),
                        Text(policy['body'] as String, style: _body),
                      ],
                    ),
                  )),
              const Divider(height: 24, color: Js.line),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  style: _body.copyWith(color: Js.muted),
                  children: [
                    const TextSpan(
                      text: 'Need edits or legal copy approval? Drop a note to ',
                    ),
                    WidgetSpan(
                      child: GestureDetector(
                        onTap: () async {
                          final uri = Uri.parse('mailto:legal@connectingheart.co');
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri);
                          }
                        },
                        child: const Text(
                          'legal@connectingheart.co',
                          style: TextStyle(color: Js.red, fontWeight: FontWeight.w600, fontSize: 15.5, height: 1.5),
                        ),
                      ),
                    ),
                    const TextSpan(
                      text:
                          '. We keep UI static until we fetch policy sections from the backend CMS via the shared API hook.',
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

  static const _heading = TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Js.ink, height: 1.3);
  static const _body = TextStyle(fontSize: 15.5, height: 1.5, color: Js.text);
  static const _intro = TextStyle(fontSize: 15.5, height: 1.5, color: Js.muted);
}
