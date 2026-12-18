import '../config/api_config.dart';

/// One member as the lists and the match feed send it (`dashboard/matches`, activity lists).
class MemberCard {
  final String id;
  final int? heartsId;
  final String displayName;
  final DateTime? dob;
  final int? heightInches;
  final String? gender;
  final List<String> photoIds;
  final bool photosHidden;
  final bool isVerified;
  final bool goldBadge;
  final bool isPaid;

  /// The member's plan, e.g. "Gold", while it is active
  final String? planName;
  final bool isSpotlight;
  final bool isCompatible;

  /// Gunas out of 36 when both kundlis are known
  final double? gunas;
  final bool photoRequested;
  bool isShortlisted;
  bool isIgnored;

  /// 'new', 'accept' or 'reject'; null when no interest was sent
  String? sentInterest;
  String? receivedInterest;
  bool isSuperSent;
  final bool isSuperReceived;
  final DateTime? lastActiveAt;
  final DateTime? joinedAt;

  /// When the other member did the action shown in a list (interest received, visit, ...)
  final DateTime? actionAt;
  final Map<String, String> labels;

  /// Sent interests: reminders still allowed, and when the next one may go (null: now).
  int? remindersLeft;
  DateTime? nextReminderAt;
  int reminderCount;

  /// Received interests: when the sender last reminded you.
  final DateTime? remindedAt;

  /// Paid and spotlight members get the coloured border and a badge on their card.
  bool get isPremium => isPaid || isSpotlight;

  /// Text of the badge over the name.
  String? get badgeText => isSpotlight
      ? 'Spotlight'
      : isPaid
          ? (planName ?? 'Premium')
          : null;

  MemberCard({
    required this.id,
    this.heartsId,
    required this.displayName,
    this.dob,
    this.heightInches,
    this.gender,
    this.photoIds = const [],
    this.photosHidden = false,
    this.isVerified = false,
    this.goldBadge = false,
    this.isPaid = false,
    this.planName,
    this.isSpotlight = false,
    this.isCompatible = false,
    this.gunas,
    this.photoRequested = false,
    this.isShortlisted = false,
    this.isIgnored = false,
    this.sentInterest,
    this.receivedInterest,
    this.isSuperSent = false,
    this.isSuperReceived = false,
    this.lastActiveAt,
    this.joinedAt,
    this.actionAt,
    this.labels = const {},
    this.remindersLeft,
    this.nextReminderAt,
    this.reminderCount = 0,
    this.remindedAt,
  });

  factory MemberCard.fromJson(Map<String, dynamic> j) {
    final pics = (j['profilePic'] as List?) ?? const [];
    final sorted = [...pics.whereType<Map>()]
      ..sort((a, b) => (b['primary'] == true ? 1 : 0) - (a['primary'] == true ? 1 : 0));
    final labels = <String, String>{};
    if (j['labels'] is Map) {
      (j['labels'] as Map).forEach((k, v) {
        if (v != null && '$v'.isNotEmpty) labels['$k'] = '$v';
      });
    }
    return MemberCard(
      id: '${j['clientID'] ?? j['_id'] ?? ''}',
      heartsId: j['heartsId'] is int ? j['heartsId'] : int.tryParse('${j['heartsId']}'),
      displayName: '${j['displayName'] ?? j['name'] ?? 'Member'}',
      dob: DateTime.tryParse('${j['dob']}'),
      heightInches: j['height'] is num ? (j['height'] as num).toInt() : int.tryParse('${j['height']}'),
      gender: j['gender']?.toString(),
      photoIds: [
        for (final p in sorted)
          if (p['id'] != null) '${p['id']}'
      ],
      photosHidden: j['photosHidden'] == true,
      isVerified: j['isVerified'] == true,
      goldBadge: j['goldBadge'] == true,
      isPaid: j['isPaid'] == true,
      planName: (j['planName'] == null || '${j['planName']}'.trim().isEmpty) ? null : '${j['planName']}'.trim(),
      isSpotlight: j['isSpotlight'] == true,
      isCompatible: j['isCompatible'] == true,
      gunas: (j['gunas'] as num?)?.toDouble(),
      photoRequested: j['photoRequested'] == true,
      isShortlisted: j['isShortlisted'] == true,
      isIgnored: j['isIgnored'] == true,
      sentInterest: j['sentInterest']?.toString(),
      receivedInterest: j['receivedInterest']?.toString(),
      isSuperSent: j['isSuperSent'] == true,
      isSuperReceived: j['isSuperReceived'] == true,
      lastActiveAt: DateTime.tryParse('${j['lastActiveAt']}'),
      joinedAt: DateTime.tryParse('${j['joinedAt']}'),
      actionAt: DateTime.tryParse('${j['actionAt'] ?? j['createdAt'] ?? j['updatedAt']}'),
      labels: labels,
      remindersLeft: (j['remindersLeft'] as num?)?.toInt(),
      nextReminderAt: DateTime.tryParse('${j['nextReminderAt']}'),
      reminderCount: (j['reminderCount'] as num?)?.toInt() ?? 0,
      remindedAt: DateTime.tryParse('${j['remindedAt']}'),
    );
  }

  /// A reminder can go now (the server checks again).
  bool get canRemind =>
      (remindersLeft ?? 1) > 0 && (nextReminderAt == null || nextReminderAt!.isBefore(DateTime.now()));

  String get profileCode => heartsId == null ? '' : 'ABH-$heartsId';

  int? get age {
    final d = dob;
    if (d == null) return null;
    final now = DateTime.now();
    var a = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) a--;
    return a;
  }

  String get heightText => formatHeight(heightInches);

  String? photoUrl({int width = 960}) =>
      photoIds.isEmpty || photosHidden ? null : ApiConfig.buildImageUrl(id, photoIds.first, width: width);

  bool get isOnline => lastActiveAt != null && DateTime.now().difference(lastActiveAt!).inMinutes < 10;

  bool get isActiveToday => lastActiveAt != null && DateTime.now().difference(lastActiveAt!).inHours < 24;

  bool get isNew => joinedAt != null && DateTime.now().difference(joinedAt!).inDays < 7;

  /// "Online", "Active today" ... as shown above the name
  String? get activityText {
    if (isOnline) return 'Online';
    if (isActiveToday) return 'Active Today';
    final d = lastActiveAt;
    if (d == null) return null;
    final days = DateTime.now().difference(d).inDays;
    if (days < 7) return 'Active $days days ago';
    return null;
  }

  /// "5' 3" · Lucknow · Brahmin"
  String get line1 => [heightText, labels['city'], labels['caste']].where((s) => s != null && s.isNotEmpty).join(' · ');

  /// "Doctor · Earns Rs. 5 - 7.5 Lakh"
  String get line2 => [
        labels['occupation'],
        if (labels['income'] != null) 'Earns ${labels['income']}',
      ].where((s) => s != null && s.isNotEmpty).join(' · ');

  /// "26/36 Gunas match"
  String? get gunasText {
    final g = gunas;
    if (g == null) return null;
    final n = g == g.roundToDouble() ? g.toInt().toString() : g.toString();
    return '$n/36 Gunas match';
  }

  String? get managedByText => labels['managedBy'] == null ? null : 'Profile managed by ${labels['managedBy']}';

  bool get hasPendingInterestFromThem => receivedInterest == 'new';
  bool get isConnected => sentInterest == 'accept' || receivedInterest == 'accept';
}

String formatHeight(int? inches) {
  if (inches == null || inches <= 0) return '';
  return "${inches ~/ 12}' ${inches % 12}\"";
}

/// A page of members with the total, as every list endpoint answers.
class MemberPage {
  final List<MemberCard> items;
  final int total;
  final bool hasMore;

  /// Quick filters for the feed; only on the first page of `dashboard/matches`
  final List<MapEntry<String, String>> chips;

  MemberPage(this.items, {this.total = 0, this.hasMore = false, this.chips = const []});

  static final empty = MemberPage(const []);

  factory MemberPage.fromJson(dynamic json) {
    if (json is List) {
      final items = [
        for (final e in json)
          if (e is Map) MemberCard.fromJson(e.cast())
      ];
      return MemberPage(items, total: items.length);
    }
    final j = (json as Map).cast<String, dynamic>();
    final list = j['filteredProfiles'] ?? j['shortlistedProfilesData'] ?? j['ignoreListData'] ?? j['data'] ?? const [];
    final items = [
      for (final e in list as List)
        if (e is Map) MemberCard.fromJson(e.cast())
    ];
    return MemberPage(
      items,
      total: (j['total'] as num?)?.toInt() ?? items.length,
      hasMore: j['hasMore'] == true,
      chips: [
        for (final c in (j['chips'] as List?) ?? const [])
          if (c is Map) MapEntry('${c['value']}', '${c['label']}'),
      ],
    );
  }
}
