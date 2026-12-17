import 'package:flutter/foundation.dart';
import '../screens/profile_lists/profile_list_type.dart';
import '../services/api_client.dart';

/// How many profiles are in each activity list, how many of them are new, and the unread messages.
class NotificationCountProvider extends ChangeNotifier {
  static const _names = {
    ProfileListType.interestReceived: 'interestReceived',
    ProfileListType.interestSent: 'interestSent',
    ProfileListType.acceptedMe: 'accepted',
    ProfileListType.acceptedByMe: 'acceptedByMe',
    ProfileListType.unlocked: 'unlockedProfiles',
    ProfileListType.iDeclined: 'iDeclined',
    ProfileListType.theyDeclined: 'theyDeclined',
    ProfileListType.shortlisted: 'shortlisted',
    ProfileListType.ignored: 'ignored',
    ProfileListType.blocked: 'blocked',
  };

  /// What somebody else did. The member's own actions need no red badge.
  static const _fromOthers = [
    ProfileListType.interestReceived,
    ProfileListType.acceptedMe,
    ProfileListType.theyDeclined,
  ];

  final ApiClient _apiClient = ApiClient();
  Map<String, dynamic> _totals = const {};
  Map<String, dynamic> _unseen = const {};
  int _unreadMessages = 0;
  bool _isFetching = false;

  int totalOf(ProfileListType type) => _totals[_names[type]] ?? 0;
  int unseenOf(ProfileListType type) =>
      _fromOthers.contains(type) ? _unseen[_names[type]] ?? 0 : 0;
  int get unseen =>
      _fromOthers.fold(0, (sum, type) => sum + unseenOf(type));
  int get unreadMessages => _unreadMessages;

  Future<void> fetchCounts() async {
    if (_isFetching) return;
    _isFetching = true;
    try {
      final results = await Future.wait([
        _apiClient.get<Map<String, dynamic>>('dashboard/activityCounts'),
        _apiClient.get<Map<String, dynamic>>('chat/unreadCount'),
      ]);
      _totals = results[0]['totals'] ?? const {};
      _unseen = results[0]['unseen'] ?? const {};
      _unreadMessages = results[1]['data']?['unreadCount'] ?? 0;
      notifyListeners();
    } catch (_) {
      // The old numbers stay until the next try
    } finally {
      _isFetching = false;
    }
  }

  void clear() {
    _totals = const {};
    _unseen = const {};
    _unreadMessages = 0;
    notifyListeners();
  }
}
