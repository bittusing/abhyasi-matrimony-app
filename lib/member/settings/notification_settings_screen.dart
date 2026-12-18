import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../theme/js.dart';

/// The member's notification settings, loaded once and shared by the three pages.
/// Saves each change at once; on an error the switch goes back and a toast says why.
class _Prefs extends ChangeNotifier {
  _Prefs._();
  static final instance = _Prefs._();

  final _api = ApiClient();
  Map<String, Map<String, dynamic>>? data;
  String? error;

  Future<void> load() async {
    try {
      final j = await _api.get<Map<String, dynamic>>('account/notifications');
      data = {
        for (final e in ((j['data'] as Map?) ?? const {}).entries)
          if (e.value is Map) '${e.key}': (e.value as Map).cast<String, dynamic>()
      };
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    notifyListeners();
  }

  Future<String?> set(String group, String key, dynamic value) async {
    final old = data?[group]?[key];
    data?[group]?[key] = value;
    notifyListeners();
    try {
      await _api.patch<Map<String, dynamic>>('account/notifications', body: {
        group: {key: value}
      });
      return null;
    } on ApiException catch (e) {
      data?[group]?[key] = old;
      notifyListeners();
      return e.message;
    }
  }
}

/// Notification Settings: App, Email and SMS, like the reference app.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  @override
  void initState() {
    super.initState();
    _Prefs.instance.load();
  }

  void _open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    Widget row(String label, Widget page) => InkWell(
          onTap: () => _open(page),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.symmetric(vertical: 17),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Js.line))),
            child: Row(children: [
              Expanded(
                  child:
                      Text(label, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: Js.ink))),
              const Icon(Icons.chevron_right, color: Color(0xFF6B7280), size: 20),
            ]),
          ),
        );
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: ListView(children: [
        const _Head('Notification Settings', 'Manage your notifications to receive updates that are important to you'),
        const SizedBox(height: 6),
        row('App Notifications', const _PrefsPage(group: 'app')),
        row('Email Notifications', const _PrefsPage(group: 'email')),
        row('SMS Notifications', const _PrefsPage(group: 'sms')),
      ]),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head(this.title, this.sub);
  final String title, sub;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Js.ink, height: 1.2)),
          const SizedBox(height: 6),
          Text(sub, style: const TextStyle(fontSize: 14.5, color: Js.text, height: 1.35)),
        ]),
      );
}

const _appRows = [
  (
    'dailyRecommendations',
    'Daily Recommendations',
    'Daily notification for new recommendations based on your preferences'
  ),
  ('justJoined', 'Just Joined', 'Daily notification for newly joined members who match your preferences'),
  ('pendingInterests', 'Pending Interests', 'Biweekly notification reminding you to respond to your pending interests'),
  (
    'expiringInterests',
    'Expiring Interests',
    'Weekly notification about interests which will be expiring within 7 days'
  ),
  ('profileVisitors', 'Profile Visitors', 'Daily notification about the prospects who have visited your profile'),
  (
    'similarProfiles',
    'Similar Profiles',
    'Weekly notification showing the profiles which are similar to the profiles you sent interests to'
  ),
  (
    'filteredInterests',
    'Filtered Interests',
    "Weekly notification containing the interests which have landed in your 'Filtered' folder"
  ),
  (
    'otherUpdates',
    'Other Important Updates',
    "Important updates regarding your account such as 'Interest Received', 'Acceptance Received', 'Message Received', etc"
  ),
];

const _emailRows = [
  ('membership', 'Membership Mails', 'Receive mails from Abhyasi Matrimony about membership options and offers'),
  ('newMatches', 'New Matches Mails', 'Receive mails where Abhyasi Matrimony recommends new profiles to you.'),
  (
    'contactAlert',
    'Contact Alert Mails',
    'Receive mails when someone on Abhyasi Matrimony "Expresses Interest" in your profile or reminds you about it.'
  ),
  (
    'photoRequest',
    'Photo Request Mails',
    'Receive mails when someone on Abhyasi Matrimony "Requests you to upload photo" in your profile.'
  ),
  (
    'kundliAlert',
    'Kundli Alert Mails',
    'Receive mails where Abhyasi Matrimony recommends a profile to you based on astrological compatibility.'
  ),
  (
    'service',
    'Service Mails',
    'Receive mails (other than Visitor Alert / Match Alert / Photo request) from Abhyasi Matrimony.'
  ),
  ('promotional', 'Promotional Mails', 'Receive mails from 3rd Party other than Abhyasi Matrimony.'),
];

const _smsRows = [
  (
    'membership',
    'Membership SMS',
    'Receive membership information and special offers from Abhyasi Matrimony for your profile.'
  ),
  ('transactional', 'Transactional SMS', 'Receive important notifications from Abhyasi Matrimony on your profile.'),
];

/// One of the three pages: switches, and for email the two alert choices.
class _PrefsPage extends StatefulWidget {
  const _PrefsPage({required this.group});
  final String group;

  @override
  State<_PrefsPage> createState() => _PrefsPageState();
}

class _PrefsPageState extends State<_PrefsPage> {
  final _prefs = _Prefs.instance;

  @override
  void initState() {
    super.initState();
    _prefs.addListener(_changed);
    if (_prefs.data == null) _prefs.load();
  }

  @override
  void dispose() {
    _prefs.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _set(String key, dynamic value) async {
    final error = await _prefs.set(widget.group, key, value);
    if (error != null && mounted) jsToast(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final (title, sub, rows) = switch (widget.group) {
      'app' => ('App Notifications', 'Choose which notifications you want to receive on app', _appRows),
      'email' => (
          'Email Notifications',
          'Choose which alerts you want to receive on your registered mail ID',
          _emailRows
        ),
      _ => ('SMS Notifications', 'Choose which alerts you want to receive on SMS', _smsRows),
    };
    final values = _prefs.data?[widget.group];
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: values == null
          ? (_prefs.error != null
              ? Center(
                  child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_prefs.error!, textAlign: TextAlign.center, style: Js.body),
                    const SizedBox(height: 12),
                    TextButton(onPressed: _prefs.load, child: const Text('Try again', style: TextStyle(color: Js.red))),
                  ]),
                ))
              : const Center(child: CircularProgressIndicator(color: Js.red)))
          : ListView(padding: const EdgeInsets.only(bottom: 30), children: [
              _Head(title, sub),
              if (widget.group == 'email') ...[
                _choice('Match Alert Mails', '(Recommendations)', 'matchAlert', values['matchAlert'],
                    const [('daily', 'Daily'), ('thrice', '3 times/week'), ('off', 'Unsubscribe')]),
                _choice('Visitor Alert Mails', '(Profile Visitors)', 'visitorAlert', values['visitorAlert'],
                    const [('daily', 'Daily'), ('noLogin', 'Days I do not login'), ('off', 'Unsubscribe')]),
                const SizedBox(height: 10),
              ],
              for (final (key, label, desc) in rows) _switchRow(key, label, desc, values[key] == true),
            ]),
    );
  }

  Widget _choice(String label, String note, String key, dynamic value, List<(String, String)> options) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Js.ink)),
            TextSpan(text: ' $note', style: const TextStyle(fontSize: 15, color: Js.muted)),
          ])),
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final (v, text) in options) JsChip(text, selected: value == v, onTap: () => _set(key, v)),
          ]),
        ]),
      );

  Widget _switchRow(String key, String label, String desc, bool on) => InkWell(
        onTap: () => _set(key, !on),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Js.line))),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Js.ink)),
                const SizedBox(height: 4),
                Text(desc, style: const TextStyle(fontSize: 13, color: Js.muted, height: 1.35)),
              ]),
            ),
            const SizedBox(width: 14),
            Switch(
              value: on,
              onChanged: (v) => _set(key, v),
              activeThumbColor: Js.red,
              activeTrackColor: const Color(0xFFF7B9C2),
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: const Color(0xFFD5D9DF),
              trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
            ),
          ]),
        ),
      );
}
