import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';

import '../navigation/deep_links.dart';
import '../providers/auth_provider.dart';
import 'api_client.dart';

/// Push notifications (Firebase Cloud Messaging, project abhyasi-matrimony).
///
/// * After signing in the app asks for the notification permission (Android 13+) and sends the phone's
///   token to the server (PUT /api/account/fcmToken), again whenever Firebase renews it.
/// * Every push carries `data.route`, a website path like /activity/received or /profile/<id>. Tapping the
///   push opens that page, whether the app was open, in the background or closed.
/// * While the app is open Android shows nothing by itself, so the push is shown here.
/// * Signing out deletes the token: the next member on this phone does not get the previous one's pushes.
///
/// It uses FCM registration tokens (getToken / onTokenRefresh / deleteToken), which firebase_messaging 17
/// marks deprecated in favour of installation-id registration. The server sends to tokens
/// (firebase-admin `send({ token })`), so tokens stay until the server is moved over as well.
// ignore_for_file: deprecated_member_use
class PushService {
  PushService._();
  static final instance = PushService._();

  /// Same id as in the server's pushes and AndroidManifest.xml.
  static const _channel = AndroidNotificationChannel(
    'abhyasi_updates',
    'Interests, messages and updates',
    description: 'New interests, acceptances, messages and profile visits',
    importance: Importance.high,
  );
  static const _wine = Color(0xFFA3124A);

  bool _ready = false;
  bool _signedIn = false;
  GoRouter? _router;
  AuthProvider? _auth;
  final _local = FlutterLocalNotificationsPlugin();

  /// Starts Firebase. Call once before runApp; the app works without pushes when this fails.
  Future<void> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Firebase.initializeApp();
      await _local.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_notify')),
        onDidReceiveNotificationResponse: (response) => _open(_routeIn(response.payload)),
      );
      await _local
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_channel);
      _ready = true;
    } catch (e) {
      debugPrint('Push notifications are off: $e');
    }
  }

  /// Connects the router and the login state. Call once the router exists.
  Future<void> attach(GoRouter router, AuthProvider auth) async {
    if (!_ready) return;
    _router = router;
    _auth = auth;
    auth.addListener(_onAuthChanged);
    _onAuthChanged();

    final messaging = FirebaseMessaging.instance;
    FirebaseMessaging.onMessage.listen(_showInApp);
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data['route']));
    messaging.onTokenRefresh.listen((token) {
      if (_signedIn) _sendToken(token);
    });

    // The app was closed and started by tapping a push
    final initial = await messaging.getInitialMessage();
    if (initial != null) _open(initial.data['route']);
    // … or by tapping a push this app showed while it was open
    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) _open(_routeIn(launch!.notificationResponse?.payload));
  }

  void _onAuthChanged() {
    final auth = _auth!;
    if (auth.isCheckingAuth) return;
    if (auth.isAuthenticated && !_signedIn) {
      _signedIn = true;
      unawaited(_register());
    } else if (!auth.isAuthenticated && _signedIn) {
      _signedIn = false;
      unawaited(FirebaseMessaging.instance.deleteToken().catchError((_) {}));
    }
  }

  Future<void> _register() async {
    try {
      final messaging = FirebaseMessaging.instance;
      // Android 13+ asks the member here; older phones allow notifications already.
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await messaging.getToken();
      if (token != null && _signedIn) await _sendToken(token);
    } catch (e) {
      debugPrint('Push registration failed: $e');
    }
  }

  Future<void> _sendToken(String token) async {
    try {
      await ApiClient().put<dynamic>('account/fcmToken', body: {'fcmToken': token});
    } catch (e) {
      debugPrint('Could not save the push token: $e');
    }
  }

  Future<void> _showInApp(RemoteMessage message) async {
    final n = message.notification;
    if (n == null) return;
    await _local.show(
      id: message.messageId.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_notify',
          color: _wine,
          tag: message.data['tag'] as String?,
        ),
      ),
      payload: jsonEncode({'route': message.data['route']}),
    );
  }

  String? _routeIn(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final route = (jsonDecode(payload) as Map)['route'];
      return route is String ? route : null;
    } catch (_) {
      return null;
    }
  }

  /// Opens the page of a tapped push. Before the login is known, or while signed out, the page waits
  /// until the member reaches the home page (see the router's redirect).
  void _open(String? route) {
    final router = _router;
    if (route == null || route.isEmpty || router == null) return;
    final uri = Uri.tryParse(route);
    if (uri == null || !uri.path.startsWith('/')) return;
    final auth = _auth!;
    if (auth.isCheckingAuth || !auth.isAuthenticated) {
      DeepLinks.remember(uri);
      return;
    }
    final location = DeepLinks.toApp(uri) ?? uri.toString();
    if (location.startsWith('/?')) {
      router.go(location);
    } else {
      router.push(location);
    }
  }
}
