import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../member/widgets/js_form.dart';
import '../../theme/js.dart';
import '../../services/settings_service.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const JsAppBar(title: 'Privacy Policy'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Intro
            const Text(
              'Your privacy matters to us. This policy explains what we collect, how we use it, and the controls you have while using Abhyasi Matrimony.',
              style: _intro,
            ),
            const SizedBox(height: 24),

            // What information does Abhyasi Matrimony collect?
            Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'What information does Abhyasi Matrimony collect?',
                    style: _heading,
                  ),
                  const SizedBox(height: 16),
                  _buildInfoItem(
                    theme,
                    description:
                        'Abhyasi Matrimony, an advertising-led matchmaking platform, requests personal details so we can publish your profile and deliver tailored recommendations. By using the service you consent to the collection, processing, and sharing of this information in line with this policy.',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoItem(
                    theme,
                    title: 'Information you submit',
                    description:
                        'Profile data, preferences, photos, and communications you voluntarily provide.',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoItem(
                    theme,
                    title: 'Information not directly submitted by you',
                    description:
                        'App activity, device diagnostics, and technical identifiers captured automatically.',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoItem(
                    theme,
                    title: 'Information we receive from others',
                    description:
                        'Details shared by other members or third parties to keep our platform safe and compliant.',
                  ),
                ],
              ),
            ),

            // Information you provide to avail the service
            _buildBulletSection(
              theme,
              title: 'Information you provide to avail the service',
              bullets: const [
                'Personal details such as name, gender, date of birth, education, occupation, photos, marital status, and interests shared during registration.',
                'Payment information (debit/credit card or UPI) submitted directly or through our payment gateway while purchasing paid services.',
                'Testimonials, success stories, and photos voluntarily submitted for publication.',
                'Responses provided during surveys, contests, promotions, or community events.',
                'Details and recordings shared with our customer care team for quality assurance and support.',
                'Chats, messages, and user-generated content exchanged with other members on the platform.',
                'Reports of suspicious IDs; immediate legal action is taken if violations are confirmed.',
              ],
            ),

            // Information not directly submitted by you
            Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Information not directly submitted by you',
                    style: _heading,
                  ),
                  const SizedBox(height: 16),
                  _buildInfoItem(
                    theme,
                    title: 'User activity',
                    description:
                        'Timestamps, feature usage, searches, clicks, visited pages, and interactions with other users (including exchanged messages).',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoItem(
                    theme,
                    title: 'Device information',
                    description:
                        'IP address, device IDs, device specifications, app/browser settings, crash logs, operating system details, and identifiers associated with cookies or similar technologies.',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoItem(
                    theme,
                    title: 'SMS permission',
                    description:
                        'Required solely to authenticate transactions via OTP issued by payment gateways.',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'In addition, we may receive supporting details about you from external sources to comply with security, compliance, and fraud-prevention requirements.',
                    style: _body,
                  ),
                ],
              ),
            ),

            // How we use collected information
            _buildBulletSection(
              theme,
              title: 'How we use collected information',
              bullets: const [
                'Provide, personalize, and improve the core matchmaking services.',
                'Manage your account lifecycle and preferences.',
                'Deliver responsive customer support.',
                'Conduct research, reporting, and service quality analysis.',
                'Communicate about product updates, promotions, and relevant offers.',
                'Recommend compatible profiles and showcase your profile to other members.',
              ],
            ),

            // With whom we share your information
            Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'With whom we share your information',
                    style: _heading,
                  ),
                  const SizedBox(height: 16),
                  _buildInfoItem(
                    theme,
                    title: 'With other users',
                    description:
                        'Your published profile information is visible to fellow members. Always review and limit what you share publicly.',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoItem(
                    theme,
                    title: 'With service providers and partners',
                    description:
                        'Trusted third parties assist with development, hosting, storage, analytics, and payments. They operate under strict contractual and confidentiality obligations.',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoItem(
                    theme,
                    title: 'With law enforcement',
                    description:
                        'Personal data may be disclosed to comply with applicable laws, court orders, or to protect the rights and safety of our members and platform.',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'We do not sell or trade your personal data. Sharing occurs only as described above or when you are expressly informed and provide consent.',
                    style: _body,
                  ),
                ],
              ),
            ),

            // How to access or control your information
            Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'How to access or control your information',
                    style: _heading,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Manage your information directly from your account dashboard. EU members and other applicable jurisdictions may exercise the following rights:',
                    style: _body,
                  ),
                  const SizedBox(height: 16),
                  _buildInfoItem(
                    theme,
                    title: 'Reviewing your information',
                    description:
                        'Depending on your jurisdiction, you may have the right to access or port the personal data we hold.',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoItem(
                    theme,
                    title: 'Deletion',
                    description:
                        'You can delete your profile if you believe we no longer need your information. Certain records may be retained for legal or transactional reasons.',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoItem(
                    theme,
                    title: 'Information from other users',
                    description:
                        'Requests for another member\'s communications require that member\'s written consent before release.',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoItem(
                    theme,
                    title: 'Withdraw consent',
                    description:
                        'You may withdraw consent at any time. Doing so deletes your profile and limits our ability to provide further services.',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'To protect all members, we may request proof of identity before honoring privacy requests.',
                    style: _body,
                  ),
                ],
              ),
            ),

            // How we secure your information
            Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'How we secure your information',
                    style: _heading,
                  ),
                  const SizedBox(height: 16),
                  _buildBulletList(
                    theme,
                    bullets: const [
                      'Sensitive inputs, including payment card details, are encrypted during transmission and handled by PCI-compliant providers.',
                      'Access to personal data is restricted to employees who need it to perform their duties.',
                      'Industry-standard safeguards mitigate unauthorized access; however, no system is completely impenetrable given the nature of the internet.',
                    ],
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () async {
                      final uri = SettingsService.settings.value.emailUri;
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri);
                      }
                    },
                    child: RichText(
                      text: TextSpan(
                        style: _body,
                        children: [
                          const TextSpan(
                              text:
                                  'Have questions about security? Reach us at '),
                          TextSpan(
                            text: SettingsService.settings.value.supportEmail,
                            style: TextStyle(
                              color: Js.red,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                          TextSpan(text: '.'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // How long we keep your information
            _buildSection(
              theme,
              title: 'How long we keep your information',
              paragraphs: const [
                'We retain personal information only for as long as you maintain an account and as required by applicable laws. When you delete your profile, we delete or anonymize associated data unless retention is necessary to comply with legal obligations, prevent fraud, resolve disputes, enforce agreements, or support business operations.',
                'Aggregated insights may be used to improve our services, but they no longer identify you personally.',
              ],
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(
    ThemeData theme, {
    required String title,
    required List<String> paragraphs,
  }) {
    return Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: _heading,
          ),
          const SizedBox(height: 16),
          ...paragraphs.map((paragraph) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  paragraph,
                  style: _body,
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildBulletSection(
    ThemeData theme, {
    required String title,
    required List<String> bullets,
  }) {
    return Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: _heading,
          ),
          const SizedBox(height: 16),
          _buildBulletList(theme, bullets: bullets),
        ],
      ),
    );
  }

  Widget _buildBulletList(ThemeData theme, {required List<String> bullets}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: bullets
          .map((bullet) => Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '• ',
                      style: _bullet,
                    ),
                    Expanded(
                      child: Text(
                        bullet,
                        style: _body,
                      ),
                    ),
                  ],
                ),
              ))
          .toList(),
    );
  }

  Widget _buildInfoItem(
    ThemeData theme, {
    String? title,
    required String description,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null) ...[
          Text(
            title,
            style: _subheading,
          ),
          const SizedBox(height: 4),
        ],
        Text(
          description,
          style: _body,
        ),
      ],
    );
  }

  static const _heading = TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Js.ink, height: 1.3);
  static const _subheading = TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Js.ink, height: 1.35);
  static const _body = TextStyle(fontSize: 15.5, height: 1.5, color: Js.text);
  static const _bullet = TextStyle(fontSize: 15.5, height: 1.5, fontWeight: FontWeight.w700, color: Js.text);
  static const _intro = TextStyle(fontSize: 15.5, height: 1.5, color: Js.muted);
}
