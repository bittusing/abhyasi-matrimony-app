import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/api_config.dart';
import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../services/chat_socket.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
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
  _Msg({this.id, this.tempId, required this.mine, required this.text, required this.time,
      this.read = false, this.delivered = false});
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

  @override
  void initState() {
    super.initState();
    _name = widget.name;
    _socket.connect().then((_) => _socket.watch(widget.otherId));
    _sub = _socket.events.listen(_onEvent);
    _load();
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
      _add(data, older: false);
      _socket.markRead(widget.otherId);
      if (mounted) context.read<MemberProvider>().refreshCounts();
    } on ApiException catch (e) {
      _blocked = e.message;
    }
    if (mounted) setState(() => _loading = false);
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
          )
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
      backgroundColor: const Color(0xFFF7F4F2),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        titleSpacing: 0,
        title: InkWell(
          onTap: () => context.push('/profile/${widget.otherId}'),
          child: Row(children: [
            MemberAvatar(url: _photo, size: 40, name: _name, online: online),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_name, style: Js.h3.copyWith(fontSize: 17), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(_theyType ? 'typing…' : online ? 'Online' : 'Offline',
                    style: TextStyle(fontSize: 13, color: _theyType || online ? Js.green : Js.muted)),
              ]),
            ),
          ]),
        ),
      ),
      body: Column(children: [
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: Js.red))
              : _blocked != null
                  ? Center(child: Padding(padding: const EdgeInsets.all(30), child: Text(_blocked!, textAlign: TextAlign.center)))
                  : _messages.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(30),
                            child: Text('Say hello to $_name 👋\nBe polite and get to know each other.',
                                textAlign: TextAlign.center, style: Js.body.copyWith(color: Js.muted)),
                          ),
                        )
                      : ListView.builder(
                          controller: _scroll,
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                          itemCount: _messages.length,
                          itemBuilder: (context, i) {
                            final m = _messages[i];
                            final next = i + 1 < _messages.length ? _messages[i + 1] : null;
                            final newDay = next == null ||
                                DateUtils.dateOnly(next.time) != DateUtils.dateOnly(m.time);
                            return Column(children: [
                              if (newDay) _DayLabel(m.time),
                              _Bubble(m: m),
                            ]);
                          },
                        ),
        ),
        if (_blocked == null) _composer(),
      ]),
    );
  }

  Widget _composer() => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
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
                  hintText: 'Write a message',
                  filled: true,
                  fillColor: Js.greyBg,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: Js.red,
              shape: const CircleBorder(),
              child: IconButton(
                  onPressed: _send, icon: const Icon(Icons.send_rounded, color: Colors.white)),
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
  const _Bubble({required this.m});

  @override
  Widget build(BuildContext context) {
    final tick = m.failed
        ? const Icon(Icons.error_outline, size: 15, color: Colors.white)
        : Icon(m.id == null ? Icons.schedule : m.delivered || m.read ? Icons.done_all : Icons.done,
            size: 15, color: m.read ? const Color(0xFF9FE3FF) : Colors.white70);
    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.76),
        padding: const EdgeInsets.fromLTRB(14, 9, 12, 7),
        decoration: BoxDecoration(
          color: m.mine ? Js.red : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(m.mine ? 18 : 4),
            bottomRight: Radius.circular(m.mine ? 4 : 18),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(m.text, style: TextStyle(fontSize: 16, color: m.mine ? Colors.white : Js.ink)),
          const SizedBox(height: 3),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(DateFormat('h:mm a').format(m.time),
                style: TextStyle(fontSize: 11, color: m.mine ? Colors.white70 : Js.muted)),
            if (m.mine) ...[const SizedBox(width: 4), tick],
          ]),
        ]),
      ),
    );
  }
}
