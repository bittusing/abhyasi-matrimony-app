import '../navigation/deep_links.dart';
import 'package:flutter/foundation.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/storage_service.dart';

class UserData {
  final String? id;
  final String? name;
  final String? email;
  final String? phoneNumber;
  final String? heartsId;
  final String? planName;
  final String? avatarUrl;
  final String? screenName;

  UserData({
    this.id,
    this.name,
    this.email,
    this.phoneNumber,
    this.heartsId,
    this.planName,
    this.avatarUrl,
    this.screenName,
  });

  factory UserData.fromJson(Map<String, dynamic> json) {
    return UserData(
      id: json['_id'] ?? json['id'],
      name: json['name'],
      email: json['email'],
      phoneNumber: json['phoneNumber']?.toString(),
      heartsId: json['heartsId']?.toString(),
      planName: json['planName'],
      screenName: json['screenName'],
    );
  }
}

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final StorageService _storageService = StorageService();

  bool _isLoading = false;
  bool _isCheckingAuth = true; // Track initial auth check
  bool _isAuthenticated = false;
  String? _error;
  UserData? _user;

  bool get isLoading => _isLoading;
  bool get isCheckingAuth => _isCheckingAuth;
  bool get isAuthenticated => _isAuthenticated;
  String? get error => _error;
  UserData? get user => _user;

  AuthProvider() {
    ApiClient.onUnauthorized = () {
      if (_isAuthenticated) logout();
    };
    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    try {
      final token = await _storageService.getToken();
      if (token != null && token.isNotEmpty) {
        final response = await _authService.validateToken();
        if (response.success) {
          await _setSignedIn(response.data?.screenName);
        } else {
          await _storageService.clearAll();
        }
      }
    } on ApiException catch (e) {
      if (e.isOffline || e.statusCode! >= 500) {
        // No network or the server is restarting: the member stays signed in.
        await _setSignedIn(await _storageService.getScreenName());
      } else {
        await _storageService.clearAll();
      }
    } catch (_) {
      // Storage cannot be read: show the login page
    } finally {
      _isCheckingAuth = false;
      notifyListeners();
    }
    if (_isAuthenticated) refreshUser();
  }

  Future<void> _setSignedIn(String? screenName, {String? id}) async {
    _isAuthenticated = true;
    _user = UserData(id: id, screenName: screenName);
    if (screenName != null) await _storageService.setScreenName(screenName);
  }

  Future<Map<String, dynamic>> login(String phoneNumber, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _authService.login(phoneNumber, password);
      if (response.token == null) throw ApiException('Login failed');

      await _storageService.setToken(response.token!);
      if (response.userId != null) {
        await _storageService.setUserId(response.userId!);
      }
      await _setSignedIn(response.screenName, id: response.userId);
      refreshUser();
      return {'success': true, 'screenName': response.screenName};
    } catch (e) {
      _error = e.toString();
      return {'success': false};
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Creates the account of a member whose phone number was just verified, and signs them in.
  /// [token] comes from verifying the OTP. Throws when the account cannot be created.
  Future<void> signUp({
    required String token,
    required String? userId,
    required String name,
    required String email,
    required String password,
  }) async {
    await _storageService.setToken(token);
    final response = await _authService.signup(
      name: name,
      email: email,
      password: password,
      confirmPassword: password,
    );
    if (!response.success) {
      await _storageService.deleteToken();
      throw ApiException(response.message ?? 'Registration failed', statusCode: 400);
    }
    if (userId != null) await _storageService.setUserId(userId);
    await _setSignedIn('personaldetails', id: userId);
    notifyListeners();
  }

  /// Loads name, ID and plan of the signed-in member.
  Future<void> refreshUser() async {
    try {
      final response = await _authService.getUser();
      final data = response['data'];
      if (data is! Map<String, dynamic> || !_isAuthenticated) return;
      _user = UserData.fromJson(data);
      if (_user!.screenName != null) {
        await _storageService.setScreenName(_user!.screenName!);
      }
      notifyListeners();
    } catch (_) {
      // The pages work without it
    }
  }

  Future<void> logout() async {
    DeepLinks.forgetOnLogout(); // the page being left must not reopen at the next login
    _isAuthenticated = false;
    _user = null;
    // Clear all storage including profile data
    await _storageService.clearAll();
    notifyListeners();
  }
}
