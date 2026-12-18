import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../services/api_client.dart';
import '../../theme/js.dart';
import '../member_shell.dart';

const _ink = Color(0xFF26303F);
const _soft = Color(0xFF55627A);

/// Privacy Settings, laid out like Jeevansathi's: the mobile number for everybody, then "Advanced Settings"
/// (profile visibility, album privacy, last seen) that come with a paid membership. Each choice saves at once.
class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> {
  final _api = ApiClient();
  Map<String, String>? _settings;
  bool _advanced = false;
  String _phone = '';
  String? _error;
  String? _saving;

  static const _contact = [
    ('all', 'Visible to all'),
    ('interest', 'Only to interest sent/accepted'),
    ('none', "Don't show to anyone"),
  ];
  static const _visibility = [
    ('all', 'Visible to all (default)'),
    ('incognito', 'Incognito mode'),
    ('criteria', 'Only to matches that fit My criteria'),
  ];
  static const _album = [
    ('all', 'Visible to all (default)'),
    ('paid', 'Only to paid matches'),
    ('interest', 'Only to interest sent/accepted'),
  ];
  static const _lastSeen = [
    ('all', 'Visible to all (default)'),
    ('accepted', 'Visible to accepted matches'),
    ('none', 'Hide From All'),
  ];
  static const _photo = [
    ('all', 'Visible to all (default)'),
    ('interest', 'Only to interest sent/accepted'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final j = await _api.get<Map<String, dynamic>>('profile/privacy');
      if (!mounted) return;
      setState(() {
        _settings = {for (final e in ((j['settings'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'};
        _advanced = j['advancedUnlocked'] == true;
        _phone = '${j['phone'] ?? ''}';
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  bool _isAdvanced(String key) => key == 'profileVisibility' || key == 'albumPrivacy' || key == 'lastSeenPrivacy';

  Future<void> _choose(String key, String value) async {
    final s = _settings;
    if (s == null || s[key] == value || _saving != null) return;
    if (_isAdvanced(key) && !_advanced && value != 'all') return _upgrade();
    final old = s[key];
    setState(() {
      s[key] = value;
      _saving = key;
    });
    try {
      if (key == 'photoPrivacy') {
        await _api.post('profile/photoPrivacy', body: {'photoPrivacy': value});
      } else {
        await _api.patch('profile/privacy', body: {key: value});
      }
      if (mounted) jsToast(context, 'Saved');
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => s[key] = old ?? 'all');
        final d = e.details;
        if (e.statusCode == 403 && d is Map && d['upgradeRequired'] == true) {
          _upgrade();
        } else {
          jsToast(context, e.message);
        }
      }
    }
    if (mounted) setState(() => _saving = null);
  }

  Future<void> _upgrade() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Advanced privacy', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: _ink)),
        content: const Text('Incognito mode, album privacy and last seen settings come with a paid membership.',
            style: Js.body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('NOT NOW', style: TextStyle(color: Js.muted))),
          TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('SEE PLANS', style: TextStyle(color: Js.red, fontWeight: FontWeight.w700))),
        ],
      ),
    );
    if (go == true && mounted) {
      context.go('/?tab=3');
      MemberShell.tab.value = 3;
    }
  }

  Widget _section(String title, String key, List<(String, String)> options, {Widget? trailing, String? note}) {
    final value = _settings?[key] ?? 'all';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text.rich(TextSpan(children: [
            TextSpan(text: title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _ink)),
            if (key == 'contactPrivacy' && _phone.isNotEmpty)
              TextSpan(text: ' ($_phone)', style: const TextStyle(fontSize: 16, color: _soft)),
          ]))),
          if (_saving == key)
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Js.red))
          else if (trailing != null)
            trailing,
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final o in options) JsChip(o.$2, selected: value == o.$1, onTap: () => _choose(key, o.$1)),
        ]),
        if (note != null) ...[
          const SizedBox(height: 12),
          Text(note, style: const TextStyle(fontSize: 13.5, color: _soft, fontStyle: FontStyle.italic, height: 1.35)),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lock = _advanced ? null : const Icon(Icons.lock_outline, color: _soft, size: 22);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: _error != null
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_error!, style: Js.body, textAlign: TextAlign.center),
                TextButton(onPressed: _load, child: const Text('Try again', style: Js.link)),
              ]),
            )
          : _settings == null
              ? const Center(child: CircularProgressIndicator(color: Js.red))
              : ListView(padding: const EdgeInsets.only(bottom: 30), children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
                    child: Text('Privacy Settings',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: _ink)),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, 22),
                    child: Text('These settings help you control and manage your privacy',
                        style: TextStyle(fontSize: 15, color: _soft, height: 1.35)),
                  ),
                  _section('Mobile No.', 'contactPrivacy', _contact),
                  _section('Profile Photo', 'photoPrivacy', _photo,
                      note: 'Hides all your photos from members you have no interest with.'),
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.only(top: 26),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFF1F3F6), Colors.white],
                        stops: [0, 0.18],
                      ),
                      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
                        child: Text('Advanced Settings',
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: _ink)),
                      ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(20, 0, 20, 24),
                        child: Text('Unlock exclusive controls for added privacy, with a paid membership',
                            style: TextStyle(fontSize: 15, color: _soft, height: 1.35)),
                      ),
                      _section('Profile Visibility', 'profileVisibility', _visibility,
                          trailing: lock,
                          note: 'When Incognito mode is enabled, your profile will not be shown to other users, '
                              'and you will stop receiving interests from them. You can still browse profiles '
                              'secretly and send interests or chat, and recipients will be able to respond.'),
                      _section('Album Privacy', 'albumPrivacy', _album, trailing: lock),
                      _section('Last Seen Status', 'lastSeenPrivacy', _lastSeen, trailing: lock),
                    ]),
                  ),
                ]),
    );
  }
}

/// Hide/Delete Profile, like Jeevansathi's: hide for 7, 15 or 30 days, or go on to delete for good.
class HideDeleteProfileScreen extends StatefulWidget {
  const HideDeleteProfileScreen({super.key});

  @override
  State<HideDeleteProfileScreen> createState() => _HideDeleteProfileScreenState();
}

class _HideDeleteProfileScreenState extends State<HideDeleteProfileScreen> {
  final _api = ApiClient();
  bool _loaded = false;
  bool _busy = false;
  int _days = 7;
  DateTime? _hiddenUntil;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final j = await _api.get<Map<String, dynamic>>('profile/privacy');
      if (!mounted) return;
      setState(() {
        _hiddenUntil = DateTime.tryParse('${j['hiddenUntil'] ?? ''}')?.toLocal();
        _loaded = true;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loaded = true);
      jsToast(context, e.message);
    }
  }

  Future<void> _hide(bool hide) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final j = hide
          ? await _api.post<Map<String, dynamic>>('profile/hide', body: {'days': _days})
          : await _api.post<Map<String, dynamic>>('profile/unhide', body: {});
      if (!mounted) return;
      setState(() => _hiddenUntil = DateTime.tryParse('${j['hiddenUntil'] ?? ''}')?.toLocal());
      jsToast(context, '${j['message'] ?? (hide ? 'Your profile is hidden' : 'Your profile is visible again')}');
    } on ApiException catch (e) {
      if (mounted) jsToast(context, e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _radio(int days) => InkWell(
        onTap: () => setState(() => _days = days),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Icon(_days == days ? Icons.radio_button_checked : Icons.radio_button_off,
                color: _days == days ? Js.red : const Color(0xFF9AA3B2), size: 22),
            const SizedBox(width: 12),
            Text('$days days', style: const TextStyle(fontSize: 15.5, color: _ink)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final until = _hiddenUntil != null && _hiddenUntil!.isAfter(DateTime.now()) ? _hiddenUntil : null;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator(color: Js.red))
          : ListView(padding: const EdgeInsets.symmetric(horizontal: 20), children: [
              const Text('Hide/Delete Profile',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: _ink)),
              const SizedBox(height: 28),
              const Text('Hide Profile', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _ink)),
              const SizedBox(height: 6),
              const Text(
                  "You can view profiles but won't be able to send interests or messages, "
                  'and your profile will not be shown to others',
                  style: TextStyle(fontSize: 15, color: _soft, height: 1.4)),
              const SizedBox(height: 14),
              if (until != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Js.redSoft, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    const Icon(Icons.visibility_off_outlined, color: Js.red),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('Your profile is hidden until ${DateFormat('d MMMM yyyy').format(until)}',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                JsButton('Unhide Now', busy: _busy, onPressed: () => _hide(false)),
              ] else ...[
                const Text('Select Duration',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: _ink)),
                const SizedBox(height: 6),
                for (final d in const [7, 15, 30]) _radio(d),
                const SizedBox(height: 14),
                JsButton('Hide My Profile', busy: _busy, onPressed: () => _hide(true)),
              ],
              const SizedBox(height: 24),
              const Divider(color: Js.line, height: 1),
              const SizedBox(height: 26),
              InkWell(
                onTap: () => context.push('/delete-profile'),
                child: const Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Delete Profile', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _ink)),
                      SizedBox(height: 6),
                      Text('This will permanently delete your profile along with all matches and chat/call history',
                          style: TextStyle(fontSize: 15, color: _soft, height: 1.4)),
                    ]),
                  ),
                  SizedBox(width: 12),
                  Icon(Icons.chevron_right, color: _soft),
                ]),
              ),
            ]),
    );
  }
}
