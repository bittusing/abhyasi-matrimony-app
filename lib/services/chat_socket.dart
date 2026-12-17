import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../config/api_config.dart';
import 'storage_service.dart';

/// One live connection for chat: messages, typing and who is online. Same events as the website.
class ChatSocket extends ChangeNotifier {
  ChatSocket._();
  static final ChatSocket instance = ChatSocket._();

  io.Socket? _socket;
  bool connected = false;
  final Set<String> online = {};
  final _events = StreamController<ChatEvent>.broadcast();

  Stream<ChatEvent> get events => _events.stream;

  Future<void> connect() async {
    if (_socket != null) return;
    final token = await StorageService().getToken();
    if (token == null) return;
    final s = io.io(
      ApiConfig.backendBaseUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': 'Bearer $token'})
          .enableReconnection()
          .disableAutoConnect()
          .build(),
    );
    _socket = s;
    s.onConnect((_) {
      connected = true;
      notifyListeners();
    });
    s.onDisconnect((_) {
      connected = false;
      notifyListeners();
    });
    s.on('online_users', (d) {
      online
        ..clear()
        ..addAll(((d is Map ? d['userIds'] : null) as List? ?? const []).map((e) => '$e'));
      notifyListeners();
    });
    s.on('user_online', (d) {
      if (d is Map) online.add('${d['userId']}');
      notifyListeners();
    });
    s.on('user_offline', (d) {
      if (d is Map) online.remove('${d['userId']}');
      notifyListeners();
    });
    for (final name in const [
      'receive_message',
      'message_sent',
      'message_delivered',
      'messages_read',
      'user_typing',
      'error',
    ]) {
      s.on(name, (d) => _events.add(ChatEvent(name, d is Map ? d.cast<String, dynamic>() : const {})));
    }
    s.connect();
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
    connected = false;
    online.clear();
    notifyListeners();
  }

  void watch(String userId) => _socket?.emit('watch_user', {'userId': userId});

  void send(String to, String text, String tempId) => _socket
      ?.emit('send_message', {'receiverId': to, 'message': text, 'messageType': 'text', 'tempId': tempId});

  void typing(String to, bool isTyping) =>
      _socket?.emit('typing', {'receiverId': to, 'isTyping': isTyping});

  void markRead(String senderId) => _socket?.emit('mark_as_read', {'senderId': senderId});
}

class ChatEvent {
  final String name;
  final Map<String, dynamic> data;
  ChatEvent(this.name, this.data);
}
