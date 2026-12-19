import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'providers/theme_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/lookup_provider.dart';
import 'providers/notification_count_provider.dart';
import 'providers/dashboard_provider.dart';
import 'theme/app_theme.dart';
import 'navigation/app_router.dart';
import 'utils/screen_routes.dart';
import 'services/settings_service.dart';
import 'providers/member_provider.dart';
import 'services/chat_socket.dart';
import 'services/version_service.dart';
import 'services/push_service.dart';
import 'widgets/common/force_update_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  await PushService.instance.init();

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
  late final _backButton = _HomeBeforeExit(_router, _auth);

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
    SettingsService.load();
    VersionService.instance.currentVersion();
    PushService.instance.attach(_router, _auth);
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
        routerDelegate: _router.routerDelegate,
        routeInformationParser: _router.routeInformationParser,
        routeInformationProvider: _router.routeInformationProvider,
        backButtonDispatcher: _backButton,
        // Older apps are stopped here until they are updated (version set in the admin panel).
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          // Dark bar icons on the white pages; the wine pages set their own
          value: AppTheme.onLight,
          child: ForceUpdateGate(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}

/// A link from an email or a push opens its page on its own. Back on that page goes to the home page
/// instead of leaving the app.
class _HomeBeforeExit extends RootBackButtonDispatcher {
  _HomeBeforeExit(this.router, this.auth);
  final GoRouter router;
  final AuthProvider auth;

  @override
  Future<bool> didPopRoute() async {
    if (await super.didPopRoute()) return true;
    final path = router.routerDelegate.currentConfiguration.uri.path;
    final member = auth.isAuthenticated && routeForScreen(auth.user?.screenName) == '/';
    if (!member || path == '/') return false;
    router.go('/');
    return true;
  }
}
