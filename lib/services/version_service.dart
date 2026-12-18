import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../config/store_links.dart';
import 'api_client.dart';

/// What the server says about app versions (GET /auth/appVersion, no login needed).
class UpdateInfo {
  final String latest;
  final String storeUrl;
  const UpdateInfo({required this.latest, required this.storeUrl});
}

/// The app's own version (from the build, not typed in code) and the must-update check.
class VersionService {
  VersionService._();
  static final instance = VersionService._();

  final ApiClient _api = ApiClient();

  /// "1.0.3" once loaded at start-up; empty before that.
  static final ValueNotifier<String> appVersion = ValueNotifier('');

  Future<String> currentVersion() async {
    if (appVersion.value.isEmpty) appVersion.value = (await PackageInfo.fromPlatform()).version;
    return appVersion.value;
  }

  /// -1, 0 or 1, number by number: 1.0.10 is newer than 1.0.9; 1.2 equals 1.2.0; "+6" build parts are ignored.
  static int compare(String a, String b) {
    List<int> parts(String v) => v.split(RegExp(r'[+-]')).first.split('.').map((n) => int.tryParse(n) ?? 0).toList();
    final x = parts(a), y = parts(b);
    for (var i = 0; i < 3 || i < x.length || i < y.length; i++) {
      final p = i < x.length ? x[i] : 0, q = i < y.length ? y[i] : 0;
      if (p != q) return p > q ? 1 : -1;
    }
    return 0;
  }

  /// Not null when this app is older than the version admins set: the app must be updated.
  /// Network or server problems never block the app.
  Future<UpdateInfo?> requiredUpdate() async {
    try {
      final current = await currentVersion();
      final data = await _api.get<Map<String, dynamic>>('/auth/appVersion');
      final latest = (data['version'] ?? '').toString();
      if (latest.isEmpty || data['forceUpdate'] == false || compare(latest, current) <= 0) return null;
      final ios = !kIsWeb && Platform.isIOS;
      final fromServer = (ios ? data['iosUrl'] : data['androidUrl'])?.toString() ?? '';
      return UpdateInfo(
        latest: latest,
        storeUrl: fromServer.isNotEmpty ? fromServer : (ios ? StoreLinks.appStore : StoreLinks.playStore),
      );
    } catch (e) {
      debugPrint('Version check failed: $e');
      return null;
    }
  }

  /// Older screens ask in this shape. Kept so they still work.
  Future<Map<String, dynamic>?> checkForUpdate() async {
    final update = await requiredUpdate();
    return update == null ? null : {'forceUpgrade': true, 'recommendUpgrade': true};
  }
}
