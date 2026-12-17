import '../config/api_config.dart';
import '../models/profile_models.dart';

/// The member number as it is shown everywhere, for example ABH-1234567
String formatProfileId(dynamic number) =>
    number == null || number.toString().isEmpty ? '' : 'ABH-$number';

/// Get gender-based placeholder image
String getGenderPlaceholder(String? gender) {
  if (gender == null) return 'assets/images/girl-placeholder-lazy.png';
  final normalized = gender.trim().toUpperCase();
  if (normalized == 'M' || normalized == 'MALE') {
    return 'assets/images/boy-planceholder-lazy.png';
  }
  return 'assets/images/girl-placeholder-lazy.png';
}

/// Build profile image URL from clientId and imageId
String buildImageUrl(String clientId, String imageId) {
  return ApiConfig.buildImageUrl(clientId, imageId);
}

/// Get first profile image URL from ApiProfile
String? getProfileImageUrl(ApiProfile profile) {
  if (profile.profilePic != null && profile.profilePic!.isNotEmpty) {
    final pic = profile.profilePic!.first;
    if (pic.s3Link != null && pic.id != null) {
      final clientId = profile.clientID ?? profile.id ?? '';
      return buildImageUrl(clientId, pic.id!);
    }
  }
  return null;
}

/// Transform API profile to display format
Map<String, dynamic> transformProfile(
  ApiProfile apiProfile, {
  Map<String, List<LookupOption>>? lookupData,
  List<LookupOption>? countries,
  String? dob,
}) {
  // Calculate age from DOB if available (prioritize apiProfile.dob, then parameter dob)
  int? age;
  final dobToUse = apiProfile.dob ?? dob;
  if (dobToUse != null && dobToUse.isNotEmpty) {
    try {
      final dobDate = DateTime.parse(dobToUse);
      age = calculateAge(dobDate);
    } catch (_) {
      // If parsing fails, try to calculate from age field if available
      age = apiProfile.age;
    }
  } else {
    // Fallback to age field if DOB is not available
    age = apiProfile.age;
  }

  final labels = apiProfile.labels;
  String? countryLabel;
  for (final country in countries ?? const <LookupOption>[]) {
    if (country.value?.toString() == apiProfile.country) {
      countryLabel = country.label;
      break;
    }
  }
  // The server sends the names of city and state. A bare code says nothing, so it is not shown.
  final location = [labels['city'], labels['state'], countryLabel]
      .where((s) => s != null && s.toString().isNotEmpty)
      .join(', ');

  String? imageUrl;
  final photos = (apiProfile.profilePic ?? const <ProfilePic>[])
      .where((pic) => pic.id?.isNotEmpty ?? false);
  if (photos.isNotEmpty) {
    final primary =
        photos.firstWhere((pic) => pic.primary, orElse: () => photos.first);
    imageUrl = buildImageUrl(
        apiProfile.clientID ?? apiProfile.id ?? '', primary.id!);
  }

  return {
    'id': apiProfile.clientID ?? apiProfile.id ?? '',
    'clientID': apiProfile.clientID ?? apiProfile.id ?? '',
    'name': apiProfile.displayName ?? formatProfileId(apiProfile.heartsId),
    'profileId': formatProfileId(apiProfile.heartsId),
    'age': age ?? apiProfile.age ?? 0,
    'height': formatHeightInMeters(apiProfile.height),
    'location': location,
    'religion':
        _getLabelFromLookup(lookupData, 'religion', apiProfile.religion),
    'caste': labels['caste'],
    'occupation': labels['occupation'],
    'income': labels['income'] ?? formatIncome(apiProfile.income),
    'qualification': labels['qualification'],
    'maritalStatus': labels['maritalStatus'],
    'managedBy': labels['managedBy'],
    'isVerified': apiProfile.isVerified,
    'isPaid': apiProfile.isPaid,
    'interestSent': apiProfile.sentInterest != null,
    'isShortlisted': apiProfile.isShortlisted,
    'lastActiveAt': apiProfile.lastActiveAt,
    'imageUrl': imageUrl,
    'heartsId': apiProfile.heartsId,
    'gender': apiProfile.gender,
    'dob': dob,
  };
}

String? _getLabelFromLookup(
  Map<String, List<LookupOption>>? lookupData,
  String key,
  dynamic value,
) {
  if (lookupData == null || value == null) return null;
  final options = lookupData[key];
  if (options == null) return null;
  try {
    final option = options.firstWhere(
      (opt) => opt.value.toString() == value.toString(),
    );
    return option.label;
  } catch (_) {
    return null;
  }
}

/// Format height from inches to feet'inches format
String formatHeight(dynamic height) {
  if (height == null) return '';
  if (height is String && height.isEmpty) return '';

  int inches;
  if (height is int) {
    inches = height;
  } else if (height is double) {
    inches = height.toInt();
  } else if (height is String) {
    inches = int.tryParse(height) ?? 0;
  } else {
    return height.toString();
  }

  if (inches == 0) return '';

  final feet = inches ~/ 12;
  final remainingInches = inches % 12;
  return "$feet' $remainingInches\"";
}

//////formate height from feet and inches to meters like 5'0" (1.52 mts)
String formatHeightInMeters(dynamic height) {
  if (height == null) return '';

  int inches;
  if (height is int) {
    inches = height;
  } else if (height is double) {
    inches = height.toInt();
  } else if (height is String) {
    if (height.isEmpty) return '';
    inches = int.tryParse(height) ?? 0;
  } else {
    return '';
  }

  if (inches == 0) return '';

  final feet = inches ~/ 12;
  final remainingInches = inches % 12;
  final meters = (inches * 0.0254).toStringAsFixed(2);
  return "$feet'$remainingInches\" ($meters mts)";
}

/// Format income from code to readable string
String formatIncome(dynamic income) {
  if (income == null) return '';
  if (income is String && income.isEmpty) return '';

  // Income codes: 0.5, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
  // Map to income ranges (this is a simplified mapping, adjust based on actual API)
  final incomeMap = {
    0.5: 'Not Working',
    1: 'Rs. 0 - 1 Lakh',
    2: 'Rs. 1 - 2.5 Lakh',
    3: 'Rs. 2.5 - 5 Lakh',
    4: 'Rs. 5 - 7.5 Lakh',
    5: 'Rs. 7.5 - 10 Lakh',
    6: 'Rs. 10 - 15 Lakh',
    7: 'Rs. 15 - 20 Lakh',
    8: 'Rs. 20 - 25 Lakh',
    9: 'Rs. 25 - 30 Lakh',
    10: 'Rs. 30 - 40 Lakh',
    11: 'Rs. 40 - 50 Lakh',
    12: 'Rs. 50 - 75 Lakh',
    13: 'Rs. 75 Lakh - 1 Crore',
    14: 'Rs. 1 - 2 Crore',
    15: 'Rs. 2+ Crore',
  };

  if (income is num) {
    return incomeMap[income] ?? income.toString();
  }
  if (income is String) {
    final numValue = double.tryParse(income);
    if (numValue != null) {
      return incomeMap[numValue] ?? income;
    }
  }
  return income.toString();
}

/// Calculate age from date of birth (matches TypeScript version)
/// const calculateAge = (dob: string): number => {
///   const birthDate = new Date(dob)
///   const today = new Date()
///   let age = today.getFullYear() - birthDate.getFullYear()
///   const monthDiff = today.getMonth() - birthDate.getMonth()
///   if (monthDiff < 0 || (monthDiff === 0 && today.getDate() < birthDate.getDate())) {
///     age--
///   }
///   return age
/// }
int calculateAge(DateTime dob) {
  final today = DateTime.now();
  int age = today.year - dob.year;
  final monthDiff = today.month - dob.month;
  if (monthDiff < 0 || (monthDiff == 0 && today.day < dob.day)) {
    age--;
  }
  return age;
}

/// Calculate age from date of birth string (ISO format)
int? calculateAgeFromString(String? dobString) {
  if (dobString == null || dobString.isEmpty) return null;
  try {
    final dob = DateTime.parse(dobString);
    return calculateAge(dob);
  } catch (_) {
    return null;
  }
}

/// Format date to readable string
String formatDate(String? dateString) {
  if (dateString == null || dateString.isEmpty) return '';
  try {
    final date = DateTime.parse(dateString);
    return '${date.day}/${date.month}/${date.year}';
  } catch (_) {
    return dateString;
  }
}

/// Format time of birth
String formatTimeOfBirth(String? tob) {
  if (tob == null || tob.isEmpty) return '';
  try {
    final date = DateTime.parse(tob);
    final hours = date.hour;
    final minutes = date.minute;
    final ampm = hours >= 12 ? 'PM' : 'AM';
    final displayHours = hours % 12 == 0 ? 12 : hours % 12;
    final displayMinutes = minutes.toString().padLeft(2, '0');
    return '$displayHours:$displayMinutes $ampm';
  } catch (_) {
    return tob;
  }
}
