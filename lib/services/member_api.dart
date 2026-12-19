import '../models/member_card.dart';
import 'api_client.dart';

/// The member area's server calls, the same ones the website uses.
class MemberApi {
  MemberApi._();
  static final MemberApi instance = MemberApi._();
  final ApiClient _api = ApiClient();

  // ---------- Match feed ----------

  /// [list] is all, daily, new or top. [filters] has the shape `{smart:[..], religion:[..], age:{min,max}}`.
  Future<MemberPage> matches({
    String list = 'all',
    String q = '',
    Map<String, dynamic> filters = const {},
    int page = 1,
    int limit = 12,
  }) async {
    final json = await _api.post<Map<String, dynamic>>('dashboard/matches',
        body: {'list': list, 'q': q, 'filters': filters, 'page': page, 'limit': limit});
    return MemberPage.fromJson(json);
  }

  /// The groups of the Refine screen, each option with how many members it would leave.
  Future<FilterFacets> matchFilters({
    String list = 'all',
    String q = '',
    Map<String, dynamic> filters = const {},
  }) async {
    final json = await _api
        .post<Map<String, dynamic>>('dashboard/matchFilters', body: {'list': list, 'q': q, 'filters': filters});
    return FilterFacets.fromJson(json);
  }

  // ---------- Activity lists ----------

  Future<MemberPage> list(String endpoint, {int page = 1, int limit = 20}) async {
    final sep = endpoint.contains('?') ? '&' : '?';
    final json = await _api.get<dynamic>('$endpoint${sep}page=$page&limit=$limit');
    return MemberPage.fromJson(json);
  }

  Future<ActivityCounts> activityCounts() async =>
      ActivityCounts.fromJson(await _api.get<Map<String, dynamic>>('dashboard/activityCounts'));

  Future<void> markSeen(List<String> ids, String type) async {
    if (ids.isEmpty) return;
    await _api.post('dashboard/updateNotificationCount', body: {'ids': ids, 'type': type});
  }

  // ---------- Actions on a member ----------

  /// Returns how many super interests are left when [superInterest] is set.
  Future<Map<String, dynamic>> sendInterest(String id, {bool superInterest = false}) async => await _api
      .post<Map<String, dynamic>>('interest/sendInterest', body: {'targetId': id, if (superInterest) 'super': true});

  /// Reminds [id] about your waiting interest: {message, remindersLeft, nextReminderAt, reminderCount}.
  Future<Map<String, dynamic>> remind(String id) async =>
      await _api.post<Map<String, dynamic>>('interest/remind', body: {'targetId': id});

  Future<void> cancelInterest(String id) => _api.post('interest/unsendInterest', body: {'receiver_id': id});

  Future<void> answerInterest(String id, {required bool accept}) =>
      _api.post('interest/updateInterest', body: {'_id': id, 'status': accept ? 'accept' : 'reject'});

  Future<void> shortlist(String id, bool on) => _api.get('dashboard/${on ? 'shortlist' : 'unshortlist'}/$id');

  Future<void> ignore(String id, bool on) => _api.get('dashboard/${on ? 'ignoreProfile' : 'unIgnoreProfile'}/$id');

  /// Blocks with POST so a [reason] (a report reason value) can go with it; unblocks with GET.
  Future<void> block(String id, bool on, {String? reason}) => on
      ? _api.post('dashboard/blockProfile/$id', body: {if (reason != null) 'reason': reason})
      : _api.get('dashboard/unblockProfile/$id');

  /// Reports a member's profile or chat message; returns the server's thank-you message.
  Future<String> report(Map<String, dynamic> body) async {
    final json = await _api.post<Map<String, dynamic>>('report', body: body);
    return '${json['message'] ?? 'Thank you. Our team will review this within 24 hours.'}';
  }

  Future<void> requestPhoto(String id) => _api.post('dashboard/requestPhoto', body: {'targetId': id});

  Future<Map<String, dynamic>> unlockContact(String id) async =>
      await _api.get<Map<String, dynamic>>('dashboard/unlockProfile/$id');

  Future<void> shareContact(String id, bool share) =>
      _api.post('dashboard/shareContact', body: {'targetId': id, 'share': share});

  Future<Map<String, dynamic>> profileDetail(String id, {bool preview = false}) async {
    final json = await _api.get<Map<String, dynamic>>('dashboard/getDetailView1/$id${preview ? '?preview=1' : ''}');
    return (json['data'] as Map?)?.cast<String, dynamic>() ?? const {};
  }

  // ---------- Prompts ----------

  /// The fixed questions, how many can be answered, and the member's own answers.
  Future<PromptsData> prompts() async =>
      PromptsData.fromJson(await _api.get<Map<String, dynamic>>('personalDetails/prompts'));

  /// Saves up to three answers, `[{q, a}]`, in order. Returns them with their question text.
  Future<List<Prompt>> savePrompts(List<Prompt> prompts) async {
    final json = await _api.put<Map<String, dynamic>>('personalDetails/prompts', body: {
      'prompts': prompts.map((p) => {'q': p.key, 'a': p.answer}).toList()
    });
    return Prompt.listFrom(json['prompts']);
  }

  Future<String?> findByProfileId(String number) async {
    final json = await _api.get<Map<String, dynamic>>('auth/searchByProfileID/$number');
    return json['filteredProfile']?['clientID']?.toString();
  }

  // ---------- Kundli ----------

  /// Your own birth chart, or what is missing to draw it.
  Future<Map<String, dynamic>> kundli() async {
    final json = await _api.get<Map<String, dynamic>>('astro/kundli');
    return (json['data'] as Map?)?.cast<String, dynamic>() ?? const {};
  }

  /// The Ashtakoot (36 gunas) match between you and [id].
  /// The score is free; [full] opens the koota-by-koota report, which uses one Kundli Milan
  /// (once per member). With none left the server answers 403 with upgradeRequired.
  Future<Map<String, dynamic>> kundliMatch(String id, {bool full = false}) async {
    final json = await _api.get<Map<String, dynamic>>('astro/match/$id${full ? '?full=1' : ''}');
    return (json['data'] as Map?)?.cast<String, dynamic>() ?? const {};
  }

  /// Asks [id] to add their birth details.
  Future<void> requestHoroscope(String id) => _api.post('astro/request/$id', body: {});

  // ---------- Success stories ----------

  Future<Map<String, dynamic>> successStories({int page = 1}) async {
    final json = await _api.get<Map<String, dynamic>>('stories?page=$page&limit=10');
    return (json['data'] as Map?)?.cast<String, dynamic>() ?? const {};
  }

  /// Returns the thank-you message.
  Future<String> submitStory(Map<String, dynamic> story) async {
    final json = await _api.post<Map<String, dynamic>>('stories', body: story);
    return '${json['message'] ?? 'Thank you!'}';
  }

  // ---------- Plan ----------

  Future<MyPlan?> myPlan() async {
    final json = await _api.get<Map<String, dynamic>>('dashboard/getMyMembershipDetails');
    final data = json['membershipData'];
    return data is Map ? MyPlan.fromJson(data.cast()) : null;
  }

  Future<List<Map<String, dynamic>>> plans() async {
    final json = await _api.get<dynamic>('dashboard/getMembershipList');
    final list = json is List ? json : (json is Map ? json['data'] ?? const [] : const []);
    return [
      for (final p in list as List)
        if (p is Map) p.cast<String, dynamic>()
    ];
  }

  Future<Map<String, dynamic>> buyPlan(String id) async =>
      await _api.get<Map<String, dynamic>>('dashboard/buyMembership/$id');

  Future<Map<String, dynamic>> verifyPayment(String orderId) async =>
      await _api.get<Map<String, dynamic>>('dashboard/verifyPayment/$orderId');

  Future<Map<String, dynamic>> startSpotlight() async =>
      await _api.post<Map<String, dynamic>>('dashboard/spotlight', body: {});

  /// Spotlight packs for sale, how many spotlights are left and until when one is running.
  Future<Map<String, dynamic>> spotlightInfo() async => await _api.get<Map<String, dynamic>>('dashboard/spotlight');

  /// Mini packs on sale and what you have left: {packs: [...], balances: {spotlights, kundliMatches, superInterests}}.
  Future<Map<String, dynamic>> addonPacks() async => await _api.get<Map<String, dynamic>>('dashboard/addonPacks');

  /// Creates the Razorpay order for an add-on pack: {orderId, amount (paise), currency, keyId, pack}.
  Future<Map<String, dynamic>> orderAddon(String packId) async =>
      await _api.post<Map<String, dynamic>>('dashboard/addonPacks/$packId/order', body: {});

  /// Checks the payment and adds the pack: {message, already, spotlightsLeft}.
  Future<Map<String, dynamic>> verifyAddon(
          {required String orderId, required String paymentId, required String signature}) async =>
      await _api.post<Map<String, dynamic>>('dashboard/addonPacks/verify',
          body: {'orderId': orderId, 'paymentId': paymentId, 'signature': signature});

  // ---------- Chat ----------

  Future<List<ChatSummary>> chats() async {
    final json = await _api.get<Map<String, dynamic>>('chat/list');
    return [
      for (final c in (json['data'] as List?) ?? const [])
        if (c is Map) ChatSummary.fromJson(c.cast())
    ];
  }

  Future<int> unreadChats() async {
    final json = await _api.get<Map<String, dynamic>>('chat/unreadCount');
    return (json['data']?['unreadCount'] as num?)?.toInt() ?? 0;
  }

  Future<Map<String, dynamic>> chatHistory(String otherId, {int page = 1}) async {
    final json = await _api.get<Map<String, dynamic>>('chat/history/$otherId?page=$page&limit=50');
    return (json['data'] as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<Map<String, dynamic>> canChat(String otherId) async {
    final json = await _api.get<Map<String, dynamic>>('chat/checkEligibility/$otherId');
    return (json['data'] as Map?)?.cast<String, dynamic>() ?? const {};
  }
}

class ActivityCounts {
  final Map<String, int> totals;
  final Map<String, int> unseen;
  ActivityCounts(this.totals, this.unseen);

  factory ActivityCounts.fromJson(Map<String, dynamic> j) {
    Map<String, int> ints(dynamic m) => {
          if (m is Map)
            for (final e in m.entries) '${e.key}': (e.value as num?)?.toInt() ?? 0
        };
    return ActivityCounts(ints(j['totals']), ints(j['unseen']));
  }

  int total(String key) => totals[key] ?? 0;
  int fresh(String key) => unseen[key] ?? 0;

  /// The number on the bell, as on the website
  int get bell => fresh('interestReceived') + fresh('accepted') + fresh('contactSharedWithMe');
}

class PlanBenefit {
  final String key;
  final String type;
  final String label;
  final String description;
  final int? total;
  final int? remaining;
  PlanBenefit(this.key, this.type, this.label, this.description, this.total, this.remaining);

  factory PlanBenefit.fromJson(Map<String, dynamic> j) => PlanBenefit(
        '${j['key']}',
        '${j['type']}',
        '${j['label'] ?? ''}',
        '${j['description'] ?? ''}',
        (j['total'] as num?)?.toInt(),
        (j['remaining'] as num?)?.toInt(),
      );
}

class MyPlan {
  final String planName;
  final DateTime? start;
  final DateTime? expiry;
  final int daysLeft;
  final List<PlanBenefit> benefits;
  MyPlan(this.planName, this.start, this.expiry, this.daysLeft, this.benefits);

  factory MyPlan.fromJson(Map<String, dynamic> j) => MyPlan(
        '${j['planName'] ?? ''}',
        DateTime.tryParse('${j['membershipStartDate']}'),
        DateTime.tryParse('${j['memberShipExpiryDate']}'),
        (j['daysLeft'] as num?)?.toInt() ?? 0,
        [
          for (final b in (j['benefits'] as List?) ?? const [])
            if (b is Map) PlanBenefit.fromJson(b.cast())
        ],
      );

  int get totalDays {
    if (start == null || expiry == null) return daysLeft;
    return expiry!.difference(start!).inDays.clamp(1, 100000);
  }

  PlanBenefit? benefit(String key) {
    for (final b in benefits) {
      if (b.key == key) return b;
    }
    return null;
  }

  bool has(String key) => benefit(key) != null;
}

class ChatSummary {
  final String userId;
  final String userName;
  final String lastMessage;
  final int unreadCount;
  final bool isLastMessageFromMe;
  final DateTime? lastMessageTime;
  final String? photoId;
  ChatSummary(this.userId, this.userName, this.lastMessage, this.unreadCount, this.isLastMessageFromMe,
      this.lastMessageTime, this.photoId);

  factory ChatSummary.fromJson(Map<String, dynamic> j) => ChatSummary(
        '${j['userId']}',
        '${j['userName'] ?? 'Member'}',
        '${j['lastMessage'] ?? ''}',
        (j['unreadCount'] as num?)?.toInt() ?? 0,
        j['isLastMessageFromMe'] == true,
        DateTime.tryParse('${j['lastMessageTime']}'),
        j['photoId']?.toString(),
      );
}

/// The groups of the Refine screen (`dashboard/matchFilters`).
class FilterFacets {
  final int total;
  final List<FilterGroup> groups;
  FilterFacets(this.total, this.groups);

  factory FilterFacets.fromJson(Map<String, dynamic> j) => FilterFacets(
        (j['total'] as num?)?.toInt() ?? 0,
        [
          for (final g in (j['groups'] as List?) ?? const [])
            if (g is Map) FilterGroup.fromJson(g.cast())
        ],
      );
}

class FilterOption {
  final String value;
  final String label;
  final int? count;
  final String? group;
  FilterOption(this.value, this.label, this.count, this.group);

  factory FilterOption.fromJson(Map<String, dynamic> j) =>
      FilterOption('${j['value']}', '${j['label']}', (j['count'] as num?)?.toInt(), j['group']?.toString());
}

class FilterRangeField {
  final String key;
  final String title;
  final List<FilterOption> options;
  FilterRangeField(this.key, this.title, this.options);
}

class FilterGroup {
  final String key;
  final String title;

  /// options or range
  final String type;
  final List<FilterOption> options;
  final List<FilterRangeField> fields;
  FilterGroup(this.key, this.title, this.type, this.options, this.fields);

  bool get isRange => type == 'range';

  factory FilterGroup.fromJson(Map<String, dynamic> j) => FilterGroup(
        '${j['key']}',
        '${j['title']}',
        '${j['type'] ?? 'options'}',
        [
          for (final o in (j['options'] as List?) ?? const [])
            if (o is Map) FilterOption.fromJson(o.cast())
        ],
        [
          for (final f in (j['fields'] as List?) ?? const [])
            if (f is Map)
              FilterRangeField('${f['key']}', '${f['title']}', [
                for (final o in (f['options'] as List?) ?? const [])
                  if (o is Map) FilterOption.fromJson(o.cast())
              ])
        ],
      );
}

/// One answered prompt: [key] is the question's code, [question] its text.
class Prompt {
  final String key;
  final String question;
  final String answer;
  const Prompt(this.key, this.question, this.answer);

  static List<Prompt> listFrom(dynamic list) => [
        for (final p in (list as List?)?.whereType<Map>() ?? const <Map>[])
          Prompt(p['q']?.toString() ?? '', (p['question'] ?? '').toString(), (p['a'] ?? '').toString()),
      ];
}

class PromptsData {
  /// code -> question, in the server's order
  final Map<String, String> questions;
  final int max;
  final List<Prompt> prompts;
  const PromptsData(this.questions, this.max, this.prompts);

  factory PromptsData.fromJson(Map<String, dynamic> json) => PromptsData(
        {
          for (final q in (json['questions'] as List?)?.whereType<Map>() ?? const <Map>[])
            q['key'].toString(): q['text'].toString(),
        },
        (json['max'] as num?)?.toInt() ?? 3,
        Prompt.listFrom(json['prompts']),
      );
}
