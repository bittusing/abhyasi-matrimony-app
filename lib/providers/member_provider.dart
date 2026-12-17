import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import '../services/api_client.dart';
import '../services/member_api.dart';

/// What the member area shows everywhere: who I am, my plan, the counts on the tabs.
class MemberProvider extends ChangeNotifier {
  final _api = MemberApi.instance;
  final _client = ApiClient();

  String? id;
  String name = '';
  int? heartsId;
  String? gender;
  String? photoId;
  DateTime? spotlightUntil;
  MyPlan? plan;
  bool planLoaded = false;
  ActivityCounts counts = ActivityCounts(const {}, const {});
  int unreadChats = 0;
  bool _loading = false;

  String get profileCode => heartsId == null ? '' : 'ABH-$heartsId';

  String? photoUrl({int width = 160}) =>
      id == null || photoId == null ? null : ApiConfig.buildImageUrl(id!, photoId!, width: width);

  /// "her" or "his": the other side of the match
  String get theirPronoun => gender == 'F' ? 'his' : 'her';
  String get theyWord => gender == 'F' ? 'he' : 'she';

  bool get isPaid => plan != null && plan!.daysLeft > 0;

  Future<void> refresh() async {
    if (_loading) return;
    _loading = true;
    await Future.wait([_loadMe(), _loadPlan(), refreshCounts()]);
    _loading = false;
  }

  Future<void> _loadMe() async {
    try {
      final json = await _client.get<Map<String, dynamic>>('auth/getUser');
      final d = (json['data'] as Map?)?.cast<String, dynamic>() ?? const {};
      id = d['_id']?.toString();
      name = '${d['name'] ?? ''}';
      heartsId = d['heartsId'] is int ? d['heartsId'] : int.tryParse('${d['heartsId']}');
      gender = d['gender']?.toString();
      spotlightUntil = DateTime.tryParse('${d['spotlightUntil']}');
      final pics = [...((d['profilePic'] as List?) ?? const []).whereType<Map>()]
        ..sort((a, b) => (b['primary'] == true ? 1 : 0) - (a['primary'] == true ? 1 : 0));
      photoId = pics.isEmpty ? null : '${pics.first['id']}';
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _loadPlan() async {
    try {
      plan = await _api.myPlan();
    } catch (_) {}
    planLoaded = true;
    notifyListeners();
  }

  Future<void> refreshPlan() => _loadPlan();

  Future<void> refreshCounts() async {
    try {
      final r = await Future.wait([_api.activityCounts(), _api.unreadChats()]);
      counts = r[0] as ActivityCounts;
      unreadChats = r[1] as int;
      notifyListeners();
    } catch (_) {}
  }

  void setUnreadChats(int n) {
    unreadChats = n;
    notifyListeners();
  }

  void clear() {
    id = null;
    name = '';
    heartsId = null;
    photoId = null;
    plan = null;
    planLoaded = false;
    counts = ActivityCounts(const {}, const {});
    unreadChats = 0;
    notifyListeners();
  }
}
