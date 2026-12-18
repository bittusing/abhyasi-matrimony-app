import 'dart:io';

import '../../config/api_config.dart';
import '../../services/api_client.dart';

/// One kind of ID proof the member can send, e.g. ("aadhaar", "Aadhaar card").
class IdDocType {
  final String value;
  final String label;
  const IdDocType(this.value, this.label);
}

/// The member's verified Gold Badge request, as GET /verification answers it.
class BadgeStatus {
  /// none, pending, verified or rejected
  final String status;
  final String? docType;
  final String? docTypeLabel;
  final String? reason;
  final DateTime? submittedAt;
  final String? docUrl;
  final String? selfieUrl;
  final List<IdDocType> docTypes;

  const BadgeStatus({
    this.status = 'none',
    this.docType,
    this.docTypeLabel,
    this.reason,
    this.submittedAt,
    this.docUrl,
    this.selfieUrl,
    this.docTypes = const [],
  });

  bool get isNone => status == 'none';
  bool get isPending => status == 'pending';
  bool get isVerified => status == 'verified';
  bool get isRejected => status == 'rejected';

  /// Full address of a signed file link from the server ("/api/srcmDetails/file/...").
  static String? fullUrl(String? path) =>
      path == null || path.isEmpty ? null : (path.startsWith('http') ? path : '${ApiConfig.backendBaseUrl}$path');

  factory BadgeStatus.fromJson(Map<String, dynamic> j) => BadgeStatus(
        status: '${j['status'] ?? 'none'}',
        docType: j['docType'] as String?,
        docTypeLabel: j['docTypeLabel'] as String?,
        reason: j['reason'] as String?,
        submittedAt: DateTime.tryParse('${j['submittedAt'] ?? ''}'),
        docUrl: fullUrl(j['docUrl'] as String?),
        selfieUrl: fullUrl(j['selfieUrl'] as String?),
        docTypes: [
          for (final d in (j['docTypes'] as List? ?? const []))
            if (d is Map) IdDocType('${d['value']}', '${d['label']}'),
        ],
      );
}

/// Server calls of the verified Gold Badge (backend: api/verification).
class VerificationService {
  VerificationService._();
  static final VerificationService instance = VerificationService._();
  final ApiClient _api = ApiClient();

  Future<BadgeStatus> status() async => BadgeStatus.fromJson(await _api.get<Map<String, dynamic>>('verification'));

  /// [kind] is "doc" (the ID proof) or "selfie". Returns the signed link of the stored file.
  Future<String?> upload(String kind, File file) async {
    final json = await _api.uploadFile<Map<String, dynamic>>(
        path: 'verification/upload?kind=$kind', file: file, fieldName: 'srcmPhoto');
    return BadgeStatus.fullUrl(json['fileUrl'] as String?);
  }

  Future<BadgeStatus> submit(String docType) async =>
      BadgeStatus.fromJson(await _api.post<Map<String, dynamic>>('verification/submit', body: {'docType': docType}));
}
