import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/api_config.dart';
import '../../models/member_card.dart';
import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../services/chat_socket.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
import '../widgets/member_actions.dart';
import '../widgets/member_header.dart';

class _Msg {
  String? id;
  final String? tempId;
  final bool mine;
  final String text;
  final DateTime time;
  bool read;
  bool delivered;
  bool failed = false;

  /// A message from the other member that the server knows, so it can be reported.
  bool get reportable => !mine && !event && id != null && !id!.startsWith('event-');

  /// An interest sent or accepted, shown as a small card among the messages.
  final bool event;
  _Msg(
      {this.id,
      this.tempId,
      required this.mine,
      required this.text,
      required this.time,
      this.read = false,
      this.delivered = false,
      this.event = false});
}

/// One conversation, live over the socket like on the website.
class ChatScreen extends StatefulWidget {
  final String otherId;
  final String name;
  const ChatScreen({super.key, required this.otherId, required this.name});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _socket = ChatSocket.instance;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <_Msg>[];
  StreamSubscription<ChatEvent>? _sub;
  String? _photo;
  String _name = '';
  bool _loading = true;
  bool _hasMore = false;
  int _page = 1;
  bool _theyType = false;
  Timer? _typingOff;
  Timer? _myTyping;
  String? _blocked;

  /// The viewer blocked this member; the composer gives way to a banner with Unblock.
  bool _iBlocked = false;

  /// This member blocked the viewer (or is no longer available); nothing can be sent.
  bool _cantMessage = false;
  MemberCard? _card;
  String _phone = '';
  String _line1 = '';
  String _line2 = '';

  @override
  void initState() {
    super.initState();
    _name = widget.name;
    _socket.connect().then((_) => _socket.watch(widget.otherId));
    _sub = _socket.events.listen(_onEvent);
    _load();
    _loadCard();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) _loadOlder();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _typingOff?.cancel();
    _myTyping?.cancel();
    _socket.typing(widget.otherId, false);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await MemberApi.instance.chatHistory(widget.otherId);
      final member = data['member'];
      if (member is Map) {
        _name = '${member['userName'] ?? _name}';
        final pid = member['photoId'];
        if (pid != null) _photo = ApiConfig.buildImageUrl(widget.otherId, '$pid', width: 160);
      }
      _iBlocked = data['isBlocked'] == true;
      // The other member is left out when they blocked the viewer; the eligibility check says so.
      if (!_iBlocked && member == null) {
        try {
          final r = await MemberApi.instance.canChat(widget.otherId);
          _cantMessage = r['canChat'] != true && '${r['reason']}' == 'unavailable';
        } catch (_) {}
      }
      if (!mounted) return;
      _add(data, older: false);
      _socket.markRead(widget.otherId);
      if (mounted) context.read<MemberProvider>().refreshCounts();
    } on ApiException catch (e) {
      _blocked = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  /// Name, age, last seen and the lines under it, like the profile card (no visit is recorded).
  Future<void> _loadCard() async {
    try {
      final d = await MemberApi.instance.profileDetail(widget.otherId, preview: true);
      final misc = (d['miscellaneous'] as Map?)?.cast<String, dynamic>() ?? const {};
      final critical = (d['critical'] as Map?)?.cast<String, dynamic>() ?? const {};
      final basic = (d['basic'] as Map?)?.cast<String, dynamic>() ?? const {};
      final career = (d['career'] as Map?)?.cast<String, dynamic>() ?? const {};
      String? v(dynamic x) => x == null || '$x'.trim().isEmpty || '$x' == 'NA' ? null : '$x'.trim();
      final height = v(basic['height'])?.split(' (').first;
      final contact = (misc['contact'] as Map?) ?? (d['contact'] as Map?) ?? const {};
      final parts = '${critical['dob'] ?? ''}'.split('/');
      if (!mounted) return;
      setState(() {
        _card = MemberCard.fromJson({
          ...misc,
          'clientID': widget.otherId,
          'dob': parts.length == 3 ? '${parts[2]}-${parts[1]}-${parts[0]}' : null,
          'gender': misc['gender'] == 'Female' ? 'F' : 'M',
        });
        _line1 = [height, v(career['occupation'])].whereType<String>().join(' • ');
        _line2 = [
          [v(basic['religion']), v(basic['cast'])].whereType<String>().join(' - '),
          v(career['income']),
        ].whereType<String>().where((x) => x.isNotEmpty).join(' • ');
        final open = misc['isUnlocked'] == true || misc['contactSharedWithMe'] == true;
        _phone = open ? '${contact['phoneNumber'] ?? ''}' : '';
      });
    } catch (_) {}
  }

  Future<void> _onMenu(String what) async {
    switch (what) {
      case 'profile':
        context.push('/profile/${widget.otherId}');
      case 'report':
        await _report();
      case 'block':
        if (_iBlocked) {
          await _unblock();
        } else if (await MemberActions.blockWithConfirm(context, widget.otherId, _name) && mounted) {
          context.pop();
        }
    }
  }

  /// Reports the member, or one of their messages; leaves the chat when they were blocked too.
  Future<void> _report({String? messageId}) async {
    final r = await MemberActions.report(context, widget.otherId, _name,
        where: 'chat', messageId: messageId, canBlock: !_iBlocked);
    if (r == ReportOutcome.blocked && mounted) context.pop();
  }

  Future<void> _unblock() async {
    if (await MemberActions.block(context, widget.otherId, _name, false) && mounted) {
      setState(() => _iBlocked = false);
    }
  }

  void _messageMenu(_Msg m) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
            leading: const Icon(Icons.flag_outlined, color: Js.ink),
            title: const Text('Report message', style: Js.h3),
            subtitle: const Text('Tell our team about an abusive or unsafe message', style: Js.small),
            onTap: () {
              Navigator.pop(sheet);
              _report(messageId: m.id);
            },
          ),
          const SizedBox(height: 10),
        ]),
      ),
    );
  }

  /// Shown in place of the message box when the two cannot write to each other.
  Widget _blockedBanner() => SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
          decoration: const BoxDecoration(color: Js.greyBg, border: Border(top: BorderSide(color: Js.line))),
          child: Row(children: [
            const Icon(Icons.block, size: 20, color: Js.muted),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                const Text("You can't message this member.", style: TextStyle(fontSize: 14.5, color: Js.ink)),
                if (_iBlocked) const Text('You have blocked them.', style: Js.small),
              ]),
            ),
            if (_iBlocked)
              TextButton(
                  onPressed: _unblock,
                  child: const Text('Unblock', style: TextStyle(color: Js.red, fontWeight: FontWeight.w700))),
          ]),
        ),
      );

  void _viewContact() => context.push('/profile/${widget.otherId}');

  Future<void> _whatsApp() async {
    final digits = _phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      jsToast(context, 'View their contact first to send a WhatsApp message');
      _viewContact();
      return;
    }
    final uri = Uri.parse('https://wa.me/${digits.length == 10 ? '91$digits' : digits}');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      jsToast(context, 'WhatsApp is not installed');
    }
  }

  bool _loadingOlder = false;
  Future<void> _loadOlder() async {
    if (!_hasMore || _loadingOlder) return;
    _loadingOlder = true;
    try {
      final data = await MemberApi.instance.chatHistory(widget.otherId, page: _page + 1);
      _page++;
      _add(data, older: true);
    } catch (_) {}
    _loadingOlder = false;
  }

  void _add(Map<String, dynamic> data, {required bool older}) {
    final me = context.read<MemberProvider>().id;
    final list = [
      for (final m in (data['messages'] as List?) ?? const [])
        if (m is Map)
          _Msg(
            id: '${m['_id']}',
            mine: '${m['sender_id']}' != widget.otherId && (me == null || '${m['sender_id']}' == me),
            text: '${m['message'] ?? ''}',
            time: DateTime.tryParse('${m['createdAt']}')?.toLocal() ?? DateTime.now(),
            read: m['isRead'] == true,
            delivered: true,
          ),
      if (!older)
        for (final e in (data['events'] as List?) ?? const [])
          if (e is Map)
            _Msg(
              mine: e['mine'] == true,
              event: true,
              delivered: true,
              id: 'event-${e['type']}',
              text: switch ('${e['type']}') {
                'superInterestSent' => e['mine'] == true ? 'You sent a Super Interest' : 'They sent a Super Interest',
                'interestAccepted' => e['mine'] == true ? 'You accepted their interest' : 'They accepted your interest',
                _ => e['mine'] == true ? 'You sent interest' : 'They sent interest',
              },
              time: DateTime.tryParse('${e['at']}')?.toLocal() ?? DateTime.now(),
            ),
    ]..sort((a, b) => b.time.compareTo(a.time));
    setState(() {
      _hasMore = data['hasMore'] == true;
      if (older) {
        _messages.addAll(list);
      } else {
        _messages
          ..clear()
          ..addAll(list);
      }
    });
  }

  void _onEvent(ChatEvent e) {
    final d = e.data;
    switch (e.name) {
      case 'receive_message':
        if ('${d['senderId'] ?? d['sender_id']}' != widget.otherId) return;
        setState(() {
          _theyType = false;
          _messages.insert(
              0,
              _Msg(
                  id: '${d['_id']}',
                  mine: false,
                  text: '${d['message']}',
                  time: DateTime.tryParse('${d['createdAt']}')?.toLocal() ?? DateTime.now()));
        });
        _socket.markRead(widget.otherId);
      case 'message_sent':
        final m = _messages.where((x) => x.tempId != null && x.tempId == d['tempId']).firstOrNull;
        if (m != null) setState(() => m.id = '${d['_id']}');
      case 'message_delivered':
        final m = _messages.where((x) => x.tempId != null && x.tempId == d['tempId']).firstOrNull;
        if (m != null) setState(() => m.delivered = true);
      case 'messages_read':
        if ('${d['readBy']}' != widget.otherId) return;
        setState(() {
          for (final m in _messages) {
            if (m.mine) m.read = true;
          }
        });
      case 'user_typing':
        if ('${d['userId']}' != widget.otherId) return;
        setState(() => _theyType = d['isTyping'] == true);
        _typingOff?.cancel();
        _typingOff = Timer(const Duration(seconds: 5), () {
          if (mounted) setState(() => _theyType = false);
        });
      case 'error':
        final m = _messages.where((x) => x.tempId != null && x.tempId == d['tempId']).firstOrNull;
        if (m != null) setState(() => m.failed = true);
        jsToast(context, '${d['message'] ?? 'Message not sent'}');
    }
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final tempId = DateTime.now().microsecondsSinceEpoch.toString();
    setState(() {
      _messages.insert(0, _Msg(tempId: tempId, mine: true, text: text, time: DateTime.now()));
      _input.clear();
    });
    _socket.send(widget.otherId, text, tempId);
    _socket.typing(widget.otherId, false);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _onTyping(String _) {
    if (_myTyping == null) _socket.typing(widget.otherId, true);
    _myTyping?.cancel();
    _myTyping = Timer(const Duration(seconds: 3), () {
      _socket.typing(widget.otherId, false);
      _myTyping = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final online = context.watch<ChatSocket>().online.contains(widget.otherId);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          _header(online),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: Js.red))
                : _blocked != null
                    ? Center(
                        child: Padding(
                            padding: const EdgeInsets.all(30), child: Text(_blocked!, textAlign: TextAlign.center)))
                    : _messages.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(30),
                              child: Text('Say hello to $_name 👋\nBe polite and get to know each other.',
                                  textAlign: TextAlign.center, style: Js.body.copyWith(color: Js.muted)),
                            ),
                          )
                        // Newest at the bottom, but a short chat starts at the top like the reference app.
                        : Align(
                            alignment: Alignment.topCenter,
                            child: ListView.builder(
                              controller: _scroll,
                              reverse: true,
                              shrinkWrap: true,
                              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                              itemCount: _messages.length,
                              itemBuilder: (context, i) {
                                final m = _messages[i];
                                final next = i + 1 < _messages.length ? _messages[i + 1] : null;
                                final newDay =
                                    next == null || DateUtils.dateOnly(next.time) != DateUtils.dateOnly(m.time);
                                return Column(children: [
                                  if (newDay && _messages.length > 1) _DayLabel(m.time),
                                  _Bubble(m: m, onLongPress: m.reportable ? () => _messageMenu(m) : null),
                                ]);
                              },
                            ),
                          ),
          ),
          if (_blocked == null && !_loading) _iBlocked || _cantMessage ? _blockedBanner() : _composer(),
        ]),
      ),
    );
  }

  Widget _header(bool online) {
    final c = _card;
    final age = c?.age;
    final status = _theyType
        ? 'typing…'
        : online
            ? 'Online now'
            : c?.lastActiveAt != null
                ? 'Last seen on ${DateFormat('d MMM yy').format(c!.lastActiveAt!.toLocal())}'
                : null;
    final line1 = _line1;
    final line2 = _line2;
    const sub = TextStyle(fontSize: 13, color: Js.text, height: 1.35);
    return Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Js.line))),
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: Js.ink),
            onPressed: () => context.pop(),
          ),
          Expanded(
            child: InkWell(
              onTap: () => context.push('/profile/${widget.otherId}'),
              child: Row(children: [
                MemberAvatar(url: _photo, size: 64, name: _name, online: online),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(age == null ? _name : '$_name, $age',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Js.ink)),
                    if (status != null)
                      Text(status,
                          style: TextStyle(
                              fontSize: 12.5,
                              fontStyle: FontStyle.italic,
                              color: _theyType || online ? Js.green : Js.text)),
                    if (line1.isNotEmpty) Text(line1, maxLines: 1, overflow: TextOverflow.ellipsis, style: sub),
                    if (line2.isNotEmpty) Text(line2, maxLines: 1, overflow: TextOverflow.ellipsis, style: sub),
                  ]),
                ),
              ]),
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Js.ink),
            tooltip: 'More',
            color: Colors.white,
            onSelected: _onMenu,
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'profile', child: Text('View Profile')),
              const PopupMenuItem(value: 'report', child: Text('Report')),
              PopupMenuItem(value: 'block', child: Text(_iBlocked ? 'Unblock' : 'Block')),
            ],
          ),
        ]),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(children: [
            Expanded(
                child: _pill(
                    const Icon(Icons.contact_page_outlined, size: 17, color: Js.ink), 'View contact', _viewContact)),
            const SizedBox(width: 8),
            Expanded(
                child: _pill(const Icon(Icons.chat, size: 16, color: Color(0xFF25D366)), 'Send WhatsApp', _whatsApp)),
          ]),
        ),
      ]),
    );
  }

  Widget _pill(Widget icon, String label, VoidCallback onTap) => Material(
        color: const Color(0xFFF1F3F6),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: SizedBox(
            height: 36,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              icon,
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(fontSize: 13.5, color: Js.ink)),
            ]),
          ),
        ),
      );

  Widget _composer() => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          color: Colors.white,
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                onChanged: _onTyping,
                decoration: InputDecoration(
                  hintText: 'Enter Message!',
                  hintStyle: const TextStyle(color: Js.muted, fontSize: 16),
                  filled: true,
                  fillColor: const Color(0xFFF1F3F6),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _input,
              builder: (_, v, __) => Material(
                color: v.text.trim().isEmpty ? const Color(0xFFE39BBD) : Js.red,
                shape: const CircleBorder(),
                child: IconButton(onPressed: _send, icon: const Icon(Icons.send_outlined, color: Colors.white)),
              ),
            ),
          ]),
        ),
      );
}

class _DayLabel extends StatelessWidget {
  final DateTime day;
  const _DayLabel(this.day);

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final d = DateUtils.dateOnly(day);
    final text = d == today
        ? 'Today'
        : d == today.subtract(const Duration(days: 1))
            ? 'Yesterday'
            : DateFormat('d MMM yyyy').format(d);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: Js.small),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final _Msg m;
  final VoidCallback? onLongPress;
  const _Bubble({required this.m, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final tick = m.failed
        ? const Icon(Icons.error_outline, size: 14, color: Js.red)
        : Icon(
            m.id == null
                ? Icons.schedule
                : m.delivered || m.read
                    ? Icons.done_all
                    : Icons.done,
            size: 14,
            color: m.read ? const Color(0xFF2B8BD6) : Js.text);
    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
          decoration: BoxDecoration(
            color: m.event || m.mine ? Js.redSoft : const Color(0xFFF1F3F6),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(m.text, style: const TextStyle(fontSize: 15, color: Js.ink, height: 1.3)),
            const SizedBox(height: 4),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(DateFormat('d MMM, h:mm a').format(m.time), style: const TextStyle(fontSize: 10.5, color: Js.text)),
              if (m.mine && !m.event) ...[const SizedBox(width: 5), tick],
            ]),
          ]),
        ),
      ),
    );
  }
}
