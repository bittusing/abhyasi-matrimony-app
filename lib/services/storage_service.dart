import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const String _tokenKey = 'abhyasi-token';
  static const String _userIdKey = 'abhyasi-userId';
  static const String _profileNameKey = 'abhyasi-profileName';
  static const String _profileImageUrlKey = 'abhyasi-profileImageUrl';
  static const String _screenNameKey = 'abhyasi-screenName';
  static const String _dashboardCacheKey = 'abhyasi-dashboardCache';

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock,
    ),
  );

  // Every request needs the token, and reading secure storage is slow, so it is kept in memory.
  static String? _token;
  static bool _tokenLoaded = false;

  Future<String?> getToken() async {
    if (!_tokenLoaded) {
      try {
        _token = await _storage.read(key: _tokenKey);
      } catch (_) {
        // After restoring a phone backup the old key can be unreadable: start with a fresh login
        await _storage.deleteAll();
      }
      _tokenLoaded = true;
    }
    return _token;
  }

  Future<void> setToken(String token) async {
    _token = token;
    _tokenLoaded = true;
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<void> deleteToken() async {
    _token = null;
    _tokenLoaded = true;
    await _storage.delete(key: _tokenKey);
  }

  // The registration step the member has reached, or "dashboard"
  Future<String?> getScreenName() => _storage.read(key: _screenNameKey);

  Future<void> setScreenName(String screenName) =>
      _storage.write(key: _screenNameKey, value: screenName);

  Future<String?> getUserId() async {
    return await _storage.read(key: _userIdKey);
  }

  Future<void> setUserId(String userId) async {
    await _storage.write(key: _userIdKey, value: userId);
  }

  Future<void> deleteUserId() async {
    await _storage.delete(key: _userIdKey);
  }

  // Profile name storage
  Future<String?> getProfileName() async {
    return await _storage.read(key: _profileNameKey);
  }

  Future<void> setProfileName(String name) async {
    await _storage.write(key: _profileNameKey, value: name);
  }

  Future<void> deleteProfileName() async {
    await _storage.delete(key: _profileNameKey);
  }

  // Profile image URL storage
  Future<String?> getProfileImageUrl() async {
    return await _storage.read(key: _profileImageUrlKey);
  }

  Future<void> setProfileImageUrl(String imageUrl) async {
    await _storage.write(key: _profileImageUrlKey, value: imageUrl);
  }

  Future<void> deleteProfileImageUrl() async {
    await _storage.delete(key: _profileImageUrlKey);
  }

  // Dashboard cache storage. Too big for secure storage.
  Future<Map<String, dynamic>?> getDashboardCache() async {
    try {
      final cacheJson =
          (await SharedPreferences.getInstance()).getString(_dashboardCacheKey);
      if (cacheJson != null) {
        return json.decode(cacheJson) as Map<String, dynamic>;
      }
    } catch (_) {
      // An unreadable cache is the same as no cache
    }
    return null;
  }

  Future<void> setDashboardCache(Map<String, dynamic> data) async {
    await (await SharedPreferences.getInstance())
        .setString(_dashboardCacheKey, json.encode(data));
  }

  Future<void> deleteDashboardCache() async {
    await (await SharedPreferences.getInstance()).remove(_dashboardCacheKey);
  }

  // Clear profile data
  Future<void> clearProfileData() async {
    await deleteProfileName();
    await deleteProfileImageUrl();
    await deleteDashboardCache();
  }

  Future<void> clearAll() async {
    _token = null;
    _tokenLoaded = true;
    await deleteDashboardCache();
    await _storage.deleteAll();
  }
}
