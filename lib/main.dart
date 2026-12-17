import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/theme_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/lookup_provider.dart';
import 'providers/notification_count_provider.dart';
import 'providers/dashboard_provider.dart';
import 'theme/app_theme.dart';
import 'navigation/app_router.dart';
import 'services/settings_service.dart';
import 'providers/member_provider.dart';
import 'services/chat_socket.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(const AbhyasiMatrimonyApp());
}

class AbhyasiMatrimonyApp extends StatefulWidget {
  const AbhyasiMatrimonyApp({super.key});

  @override
  State<AbhyasiMatrimonyApp> createState() => _AbhyasiMatrimonyAppState();
}

class _AbhyasiMatrimonyAppState extends State<AbhyasiMatrimonyApp> {
  final _auth = AuthProvider();
  final _dashboard = DashboardProvider();
  final _member = MemberProvider();

  // Created once: a new router would throw the member back to the first page.
  late final _router = createAppRouter(_auth);

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
    SettingsService.load();
  }

  void _onAuthChanged() {
    // The next member on this phone must not see the previous member's lists.
    if (!_auth.isCheckingAuth && !_auth.isAuthenticated) {
      _dashboard.clearCache();
      _member.clear();
      ChatSocket.instance.disconnect();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _auth),
        ChangeNotifierProvider.value(value: _dashboard),
        ChangeNotifierProvider.value(value: _member),
        ChangeNotifierProvider.value(value: ChatSocket.instance),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => LookupProvider()),
        ChangeNotifierProvider(create: (_) => NotificationCountProvider()),
      ],
      child: MaterialApp.router(
        title: 'Abhyasi Matrimony',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        themeMode: ThemeMode.light,
        routerConfig: _router,
      ),
    );
  }
}
