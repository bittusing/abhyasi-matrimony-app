import 'package:flutter/material.dart';
import '../screens/profile_lists/profile_list_type.dart';
import '../services/profile_service.dart';
import '../services/storage_service.dart';
import '../utils/profile_utils.dart';

/// The rows of profiles on the home page. The last visit's rows show at once while new ones load.
class DashboardProvider with ChangeNotifier {
  static const sections = [
    ProfileListType.interestReceived,
    ProfileListType.dailyRecommendations,
    ProfileListType.justJoined,
    ProfileListType.profileVisitors,
    ProfileListType.allProfiles,
  ];
  static const _keepFresh = Duration(minutes: 2);

  final ProfileService _profileService = ProfileService();
  final StorageService _storageService = StorageService();

  Map<ProfileListType, List<Map<String, dynamic>>> _profiles = {};
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _error;
  DateTime? _loadedAt;
  int _session = 0;

  List<Map<String, dynamic>> profilesOf(ProfileListType type) =>
      _profiles[type] ?? const [];
  bool get isFirstLoad => !_hasLoaded && _error == null;
  bool get isEmpty => _profiles.values.every((list) => list.isEmpty);
  String? get error => _error;

  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    if (!force &&
        _loadedAt != null &&
        DateTime.now().difference(_loadedAt!) < _keepFresh) return;
    _isLoading = true;
    final session = _session;
    if (!_hasLoaded) await _loadFromCache();

    final fresh = <ProfileListType, List<Map<String, dynamic>>>{};
    Object? failure;
    await Future.wait(sections.map((type) async {
      try {
        final response =
            await _profileService.getPage(type.endpoint, limit: 10);
        fresh[type] = response.data.map(transformProfile).toList();
      } catch (e) {
        // Visitors need a plan, and one failed row must not empty the page.
        if (type == ProfileListType.allProfiles) failure = e;
      }
    }));

    _isLoading = false;
    if (session != _session) return; // signed out meanwhile
    _error = failure?.toString();
    if (failure == null) {
      _profiles = fresh;
      _loadedAt = DateTime.now();
      _storageService.setDashboardCache({
        for (final entry in fresh.entries) entry.key.name: entry.value,
      });
    }
    if (fresh.isNotEmpty) _hasLoaded = true;
    notifyListeners();
  }

  Future<void> _loadFromCache() async {
    final cached = await _storageService.getDashboardCache();
    if (cached == null) return;
    for (final type in sections) {
      final list = cached[type.name];
      if (list is List) {
        _profiles[type] = list.whereType<Map<String, dynamic>>().toList();
      }
    }
    if (!isEmpty) {
      _hasLoaded = true;
      notifyListeners();
    }
  }

  Future<void> clearCache() async {
    _session++;
    _isLoading = false;
    _hasLoaded = false;
    _loadedAt = null;
    _error = null;
    _profiles = {};
    notifyListeners();
    await _storageService.deleteDashboardCache();
  }
}
