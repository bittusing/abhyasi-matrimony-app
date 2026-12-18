import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../theme/js.dart';
import '../../member/widgets/js_form.dart';
import '../../services/profile_service.dart';
import '../../providers/lookup_provider.dart';
import '../../providers/auth_provider.dart';
import '../../config/api_config.dart';
import '../../utils/profile_utils.dart';
import '../../models/profile_models.dart';
import '../../member/widgets/photo_flow.dart';
import '../../member/profile/profile_screen.dart';
import '../../member/widgets/vibes.dart';

/// My Profile / Edit Profile, laid out like the reference app's own-profile page:
/// photo with "Add photos", a completion card, then one white card per section with
/// a pencil that opens the section editor.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

// Sizes and colours measured on the reference screens (1px = 1dp at 900px tall).
const _labelStyle = TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF3A4150), height: 1.3);
const _valueStyle = TextStyle(fontSize: 15, color: Color(0xFF555B66), height: 1.4);
const _missingStyle = TextStyle(fontSize: 15, color: Js.red, height: 1.4);
const _factStyle = TextStyle(fontSize: 14.5, color: Color(0xFF3A4150), height: 1.3);
const _factMissingStyle = TextStyle(fontSize: 14.5, color: Js.red, height: 1.3);
const _iconColor = Color(0xFF2E3A4F);
const _notFilled = 'Not Filled';

/// One value in a row; [missing] values are shown in red and count as empty.
class _Part {
  final String text;
  final bool missing;
  const _Part(this.text, {this.missing = false});
}

/// A label with one or more lines of values under it.
class _Item {
  final String? label;
  final List<List<_Part>> lines;
  final Widget? trailing;
  const _Item(this.label, this.lines, {this.trailing});

  Iterable<_Part> get parts => lines.expand((l) => l);
}

class _Sec {
  final String title;
  final IconData icon;
  final String route;
  final GlobalKey key;
  final List<_Item> items;
  final List<_Part> facts;
  const _Sec(this.title, this.icon, this.route, this.key, this.items, {this.facts = const []});

  Iterable<_Part> get parts => [...facts, ...items.expand((i) => i.parts)];
  bool get hasEmpty => parts.any((p) => p.missing);
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final ProfileService _profileService = ProfileService();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _photosKey = GlobalKey();
  final Map<String, GlobalKey> _secKeys = {};
  bool _didDeepLink = false;

  bool _isLoading = true;
  Map<String, dynamic>? _profileData;
  String? _error;
  bool _uploadModalOpen = false;
  File? _selectedFile;
  String? _uploadPreview;
  bool _uploadingImage = false;
  String? _uploadError;
  String? _uploadingPhotoId;
  String? _deletingPhotoId;

  // Enriched labels
  String? _countryLabel;
  String? _stateLabel;
  String? _cityLabel;
  String? _birthPlace;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// [silent] keeps the page on screen while it reloads (after an edit page).
  Future<void> _loadProfile({bool silent = false}) async {
    try {
      if (!silent) {
        setState(() {
          _isLoading = true;
          _error = null;
        });
      }
      final lookupProvider =
          Provider.of<LookupProvider>(context, listen: false);
      await lookupProvider.loadLookupData();

      final response = await _profileService.getUserProfileData();
      if (response['status'] == 'success' && response['data'] != null) {
        final data = response['data'] as Map<String, dynamic>;
        final misc = data['miscellaneous'] as Map<String, dynamic>?;

        // Fetch enriched location labels
        String? countryLabel;
        String? stateLabel;
        String? cityLabel;

        if (misc != null) {
          final countryId = misc['country']?.toString();
          final stateId = misc['state']?.toString();
          final cityId = misc['city']?.toString();

          // Get country label
          if (countryId != null) {
            countryLabel = lookupProvider.getCountryLabel(countryId);

            // Get state label
            if (stateId != null && countryId.isNotEmpty) {
              try {
                final states = await lookupProvider.getStates(countryId);
                final state = states.firstWhere(
                  (s) => s.value?.toString() == stateId,
                  orElse: () => states.isNotEmpty
                      ? states.first
                      : LookupOption(label: '', value: ''),
                );
                stateLabel = state.label;

                // Get city label
                if (cityId != null && stateId.isNotEmpty) {
                  try {
                    final cities = await lookupProvider.getCities(stateId);
                    final city = cities.firstWhere(
                      (c) => c.value?.toString() == cityId,
                      orElse: () => cities.isNotEmpty
                          ? cities.first
                          : LookupOption(label: '', value: ''),
                    );
                    cityLabel = city.label;
                  } catch (_) {
                    // Silently fail
                  }
                }
              } catch (_) {
                // Silently fail
              }
            }
          }
        }

        // Place of birth is stored as country / state / city ids too.
        final horo = data['horoscope'] as Map<String, dynamic>? ?? {};
        final birthPlace = await _placeLabel(lookupProvider,
            horo['countryOfBirth']?.toString(), horo['stateOfBirth']?.toString(), horo['cityOfBirth']?.toString());

        if (!mounted) return;
        setState(() {
          _birthPlace = birthPlace;
          _profileData = data;
          _error = null;
          _countryLabel = countryLabel;
          _stateLabel = stateLabel;
          _cityLabel = cityLabel;
          _isLoading = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _error = 'Failed to load profile';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  /// "Lucknow, Uttar Pradesh, India" from location ids; parts that cannot be found are left out.
  Future<String?> _placeLabel(LookupProvider lookup, String? country, String? state, String? city) async {
    String? find(List<LookupOption> list, String? id) {
      if (id == null || id.isEmpty) return null;
      for (final o in list) {
        if (o.value?.toString() == id) return o.label;
      }
      return null;
    }

    final parts = <String?>[];
    try {
      if (country != null && country.isNotEmpty && state != null && state.isNotEmpty) {
        final states = await lookup.getStates(country);
        if (city != null && city.isNotEmpty) parts.add(find(await lookup.getCities(state), city));
        parts.add(find(states, state));
      }
    } catch (_) {}
    parts.add(country == null ? null : lookup.getCountryLabel(country));
    final out = parts.whereType<String>().where((s) => s.trim().isNotEmpty).toList();
    return out.isEmpty ? null : out.join(', ');
  }

  Future<void> _pickImage() async {
    try {
      final file = await pickProfilePhoto(context);
      if (file != null) {
        setState(() {
          _selectedFile = file;
          _uploadPreview = file.path;
          _uploadError = null;
        });
      }
    } catch (e) {
      setState(() {
        _uploadError = 'Failed to pick image: ${e.toString()}';
      });
    }
  }

  Future<void> _uploadProfileImage() async {
    if (_selectedFile == null) {
      setState(() => _uploadError = 'Please choose a file to upload.');
      return;
    }

    setState(() {
      _uploadingImage = true;
      _uploadError = null;
    });

    try {
      await _profileService.uploadProfileImage(_selectedFile!.path,
          primary: true);
      if (mounted) {
        jsToast(context, 'Profile picture uploaded successfully!');
        setState(() {
          _uploadModalOpen = false;
          _selectedFile = null;
          _uploadPreview = null;
        });
        await _loadProfile(silent: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploadError = e.toString().replaceAll('Exception: ', '');
      });
      jsToast(context, _uploadError ?? 'Failed to upload image');
    } finally {
      if (mounted) {
        setState(() => _uploadingImage = false);
      }
    }
  }

  Future<void> _uploadAdditionalPhoto(File file) async {
    setState(() => _uploadingPhotoId = 'uploading');
    try {
      await _profileService.uploadProfileImage(file.path, primary: false);
      if (mounted) {
        jsToast(context, 'Photo uploaded successfully!');
        await _loadProfile(silent: true);
      }
    } catch (e) {
      if (mounted) {
        jsToast(context, 'Failed to upload photo: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => _uploadingPhotoId = null);
      }
    }
  }

  Future<void> _deletePhoto(String photoId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        title: const Text('Delete Photo',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Js.ink)),
        content: const Text('Are you sure you want to delete this photo?', style: Js.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL', style: TextStyle(color: Js.muted, fontWeight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('DELETE', style: TextStyle(color: Js.red, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _deletingPhotoId = photoId);
    try {
      await _profileService.deleteProfilePic(photoId);
      if (mounted) {
        jsToast(context, 'Photo deleted successfully!');
        await _loadProfile(silent: true);
      }
    } catch (e) {
      if (mounted) {
        jsToast(context, 'Failed to delete photo: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => _deletingPhotoId = null);
      }
    }
  }

  Future<void> _handlePhotoFileSelect() async {
    try {
      final file = await pickProfilePhoto(context);
      if (file != null) await _uploadAdditionalPhoto(file);
    } catch (e) {
      if (mounted) {
        jsToast(context, 'Failed to pick image: ${e.toString()}');
      }
    }
  }

  // ---------------------------------------------------------------- formatting

  String _formatHeight(dynamic height) {
    if (height == null) return '';
    final inches = int.tryParse(height.toString()) ?? 0;
    if (inches == 0) return '';
    final feet = inches ~/ 12;
    final remainingInches = inches % 12;
    return "$feet' $remainingInches\"";
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  String _formatDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return '';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day} ${_months[date.month - 1]} ${date.year}';
    } catch (_) {
      return dateString;
    }
  }

  String _formatIncome(dynamic income) {
    if (income == null) return '';
    final incomeMap = {
      1: 'Rs. 0 - 1 Lakh',
      2: 'Rs. 1 - 2 Lakh',
      3: 'Rs. 2 - 3 Lakh',
      4: 'Rs. 3 - 4 Lakh',
      5: 'Rs. 4 - 5 Lakh',
      6: 'Rs. 5 - 7 Lakh',
      7: 'Rs. 7 - 10 Lakh',
      8: 'Rs. 10 - 15 Lakh',
      9: 'Rs. 15 - 20 Lakh',
      10: 'Rs. 20 - 30 Lakh',
      11: 'Rs. 30 - 50 Lakh',
      12: 'Rs. 50+ Lakh',
    };
    return incomeMap[income] ?? '';
  }

  String _formatYesNo(dynamic value) {
    if (value == null) return '';
    final map = {'y': 'Yes', 'n': 'No', 'yes0': 'Yes', 'no1': 'No'};
    return map[value.toString().toLowerCase()] ?? value.toString();
  }

  String _formatGender(dynamic gender) {
    if (gender == null) return _notFilled;
    final genderMap = {
      'm': 'Male',
      'f': 'Female',
      'male': 'Male',
      'female': 'Female',
    };
    return genderMap[gender.toString().toLowerCase()] ?? gender.toString();
  }

  /// The label of a stored code. A value that is set but not in the list is shown as it is,
  /// never as "Not Filled".
  String _getLabel(BuildContext context, String lookupKey, dynamic value, [String? fallbackKey]) {
    if (_v(value) == null) return _notFilled;
    final lookupProvider = Provider.of<LookupProvider>(context, listen: false);
    final label = lookupProvider.getLabelFromValue(lookupKey, value) ??
        (fallbackKey == null ? null : lookupProvider.getLabelFromValue(fallbackKey, value));
    return _v(label) ?? _pretty(value.toString());
  }

  /// "software_professional" -> "Software professional"
  String _pretty(String code) {
    final t = code.replaceAll(RegExp(r'[_\-]+'), ' ').trim();
    if (t.isEmpty) return _notFilled;
    return t[0].toUpperCase() + t.substring(1);
  }

  String _formatArray(dynamic value, BuildContext context, String lookupKey) {
    if (value == null) return _notFilled;

    if (value is List) {
      if (value.isEmpty) return _notFilled;

      final lookupProvider =
          Provider.of<LookupProvider>(context, listen: false);
      final labels = value
          .map((item) {
            final label = lookupProvider.getLabelFromValue(lookupKey, item);
            return label ?? item.toString();
          })
          .where((label) => label.isNotEmpty)
          .toList();

      return labels.isEmpty ? _notFilled : labels.join(', ');
    }

    return value.toString();
  }

  /// The text, or null when there is nothing to show.
  String? _v(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    if (s.isEmpty || s == _notFilled || s == 'null' || s.toUpperCase() == 'NA' || s == '-') return null;
    return s;
  }

  /// A row with one value, "Not Filled" in red when empty.
  _Item _row(String label, dynamic value, {Widget? trailing}) {
    final s = _v(value);
    return _Item(label, [
      [s == null ? const _Part(_notFilled, missing: true) : _Part(s)]
    ], trailing: s == null ? null : trailing);
  }

  /// A value or a red "Name?" prompt, for rows with several values.
  _Part _p(dynamic value, String missingLabel, {String prefix = ''}) {
    final s = _v(value);
    return s == null ? _Part('$missingLabel?', missing: true) : _Part('$prefix$s');
  }

  String? _getProfileImageUrl() {
    if (_profileData == null) return null;
    final misc = _profileData!['miscellaneous'] as Map<String, dynamic>?;
    final profilePic = misc?['profilePic'] as List<dynamic>?;
    if (profilePic == null || profilePic.isEmpty) return null;

    final primaryPic = profilePic.firstWhere(
      (pic) => pic['primary'] == true,
      orElse: () => profilePic.first,
    ) as Map<String, dynamic>?;

    if (primaryPic == null || primaryPic['id'] == null) return null;

    // Try to get clientID first, then fallback to user id or heartsId
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final clientId = misc?['clientID']?.toString() ??
        authProvider.user?.id ??
        misc?['heartsId']?.toString() ??
        '';
    if (clientId.isEmpty) return null;

    return ApiConfig.buildImageUrl(clientId, primaryPic['id'].toString());
  }

  String? _getClientId() {
    if (_profileData == null) return null;
    final misc = _profileData!['miscellaneous'] as Map<String, dynamic>?;
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    return misc?['clientID']?.toString() ??
        authProvider.user?.id ??
        misc?['heartsId']?.toString();
  }

  // ---------------------------------------------------------------- navigation

  GlobalKey _keyFor(String id) => _secKeys.putIfAbsent(id, () => GlobalKey());

  void _scrollTo(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx,
        duration: const Duration(milliseconds: 350), curve: Curves.easeOut, alignment: 0.02);
  }

  Future<void> _openEdit(String route) async {
    await context.push(route);
    if (mounted) await _loadProfile(silent: true);
  }

  void _back() => context.canPop() ? context.pop() : context.go('/');

  String? _sectionParam() {
    try {
      return GoRouterState.of(context).uri.queryParameters['section'];
    } catch (_) {
      return null;
    }
  }

  void _maybeDeepLink() {
    if (_didDeepLink) return;
    _didDeepLink = true;
    if (_sectionParam() == 'photos') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(_photosKey));
    }
  }

  void _addPhotos(List<dynamic> profilePics) {
    if (_uploadingPhotoId != null) return;
    if (profilePics.isEmpty) {
      setState(() => _uploadModalOpen = true);
    } else {
      _handlePhotoFileSelect();
    }
  }

  // ---------------------------------------------------------------- sections

  List<_Sec> _sections(BuildContext context) {
    final basic = _profileData!['basic'] as Map<String, dynamic>? ?? {};
    final critical = _profileData!['critical'] as Map<String, dynamic>? ?? {};
    final about = _profileData!['about'] as Map<String, dynamic>? ?? {};
    final education = _profileData!['education'] as Map<String, dynamic>? ?? {};
    final career = _profileData!['career'] as Map<String, dynamic>? ?? {};
    final family = _profileData!['family'] as Map<String, dynamic>? ?? {};
    final contact = _profileData!['contact'] as Map<String, dynamic>? ?? {};
    final horoscope = _profileData!['horoscope'] as Map<String, dynamic>? ?? {};
    final lifestyle =
        _profileData!['lifeStyleData'] as Map<String, dynamic>? ?? {};
    final misc = _profileData!['miscellaneous'] as Map<String, dynamic>? ?? {};

    final name = _v(basic['name']);

    // Basic: short facts in two columns (left, right, left, right ...).
    final facts = <_Part>[
      if (name == null) const _Part('Name?', missing: true),
      _p(_getLabel(context, 'religion', basic['religion']), 'Religion'),
      _p(_formatIncome(basic['income']), 'Income'),
      _p(_formatHeight(basic['height']), 'Height'),
      _p(_getLabel(context, 'motherTongue', basic['motherTongue']), 'Mother tongue'),
      _p(_getLabel(context, 'casts', basic['cast']), 'Caste'),
      _p(_formatGender(basic['gender']), 'Gender'),
      _p(_v(_cityLabel) ?? _getLabel(context, 'city', basic['city'] ?? misc['city']), 'City'),
      _p(_v(_stateLabel) ?? _getLabel(context, 'state', basic['state'] ?? misc['state']), 'State'),
      _p(_v(_countryLabel) ?? _getLabel(context, 'country', basic['country'] ?? misc['country']), 'Country'),
      _p(_getLabel(context, 'residentialStatus', basic['residentialStatus']), 'Residential status'),
      _p(_getLabel(context, 'maritalStatus', critical['maritalStatus']), 'Marital status'),
      _p(_formatDate(critical['dob']?.toString()), 'Date of birth'),
    ];

    // Brothers / sisters: "1 brother of which married 1"
    List<_Part> sibling(dynamic count, dynamic married, String one, String many) {
      final n = int.tryParse('${count ?? ''}');
      if (n == null) return [_Part('${many[0].toUpperCase()}${many.substring(1)}?', missing: true)];
      final m = int.tryParse('${married ?? ''}');
      final word = n == 1 ? one : many;
      final tail = (n > 0 && m != null) ? ' of which married $m' : '';
      return [_Part('$n $word$tail')];
    }

    return [
      _Sec(name ?? 'Basic details', Icons.person_outline, '/edit-profile-basic', _keyFor('basic'), const [],
          facts: facts),
      _Sec('About Me', Icons.person_outline, '/edit-about', _keyFor('about'), [
        _Item(null, [
          [_v(about['description'] ?? about['aboutYourself']) == null
              ? const _Part(_notFilled, missing: true)
              : _Part(_v(about['description'] ?? about['aboutYourself'])!)]
        ]),
        _row('Profile Managed By', _getLabel(context, 'managedBy', about['managedBy'])),
        _row('Body Type', _getLabel(context, 'bodyType', about['bodyType'])),
        _Item('Special Cases', [
          [
            _p(_getLabel(context, 'disability', about['disability']), 'Challenged', prefix: 'Challenged - '),
            _p(_getLabel(context, 'thalassemia', about['thalassemia']), 'Thalassemia', prefix: 'Thalassemia - '),
            _p(_formatYesNo(about['hivPositive']), 'HIV+', prefix: 'HIV+ - '),
          ]
        ]),
      ]),
      _Sec('Education', Icons.school_outlined, '/edit-education', _keyFor('education'), [
        _row('About My Education', education['aboutEducation']),
        _row('Highest Degree', _getLabel(context, 'qualification', education['qualification'])),
        _row('Under Graduation', education['otherUGDegree']),
        _row('School', education['school']),
      ]),
      _Sec('Career', Icons.work_outline, '/edit-career', _keyFor('career'), [
        _row('About My Career', career['aboutMyCareer']),
        _row('Employed In', _getLabel(context, 'employed_in', career['employed_in'])),
        _Item('Occupation', [
          [_v(_getLabel(context, 'occupation', career['occupation'])) == null
              ? const _Part(_notFilled, missing: true)
              : _Part(_getLabel(context, 'occupation', career['occupation']))],
          [_p(career['organisationName'], 'Organisation Name')],
        ]),
        _row('Interested in settling abroad?', _formatYesNo(career['interestedInSettlingAbroad'])),
      ]),
      _Sec('Family', Icons.groups_outlined, '/edit-family', _keyFor('family'), [
        _row('About My Family', family['aboutMyFamily'] ?? family['aboutFamily']),
        _Item('Family Background', [
          [
            _p(_getLabel(context, 'familyValues', family['familyValues']), 'Family Values'),
            _p(_getLabel(context, 'familyType', family['familyType']), 'Family Type'),
            _p(_getLabel(context, 'familyStatus', family['familyStatus']), 'Family Status'),
          ]
        ]),
        _row('Family Income', _formatIncome(family['familyIncome'])),
        _row('Father is', _getLabel(context, 'fathersOccupation', family['fatherOccupation'], 'occupation')),
        _row('Mother is', _getLabel(context, 'mothersOccupation', family['motherOccupation'], 'occupation')),
        _Item('Brother/Sister', [
          sibling(family['brothers'], family['marriedBrothers'], 'brother', 'brothers'),
          sibling(family['sisters'], family['marriedSisters'], 'sister', 'sisters'),
        ]),
        _row('Gothra', family['gothra']),
        _row('Living With Parents?', _formatYesNo(family['livingWithParents'])),
        _row(
            'Family based out of',
            Provider.of<LookupProvider>(context, listen: false)
                    .getCountryLabel(family['familyBasedOutOf'] ?? misc['country']) ??
                family['familyBasedOutOf']),
      ]),
      _Sec('Contact Details', Icons.phone_outlined, '/edit-contact', _keyFor('contact'), [
        _row('Mobile no.', contact['phoneNumber'],
            trailing: const Text('VERIFIED',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Js.green))),
        _row('Email ID', contact['email']),
        _row('Alt. Mobile no.', contact['altMobileNumber'] ?? contact['alternateMobileNo']),
        _row('Alternate Email ID', contact['alternateEmail'] ?? contact['alternateEmailId']),
        _row('Landline no.', contact['landline']),
      ]),
      _Sec('Horoscope', Icons.auto_awesome_outlined, '/edit-horoscope', _keyFor('horoscope'), [
        _row('Place of Birth', _birthPlace),
        _row('Time of Birth', horoscope['timeOfBirth']),
        _Item('More About Horoscope', [
          [_p(_getLabel(context, 'rashi', horoscope['rashi']), 'Rashi/Moon Sign', prefix: 'Rashi/Moon Sign - ')],
          [_p(_getLabel(context, 'nakshatra', horoscope['nakshatra']), 'Nakshatra', prefix: 'Nakshatra - ')],
          [_p(_getLabel(context, 'manglik', horoscope['manglik']), 'Manglik Status', prefix: 'Manglik Status - ')],
        ]),
        _row('Horoscope', _getLabel(context, 'horoscopes', horoscope['horoscope'])),
      ]),
      _Sec('Lifestyle', Icons.restaurant_outlined, '/edit-lifestyle', _keyFor('lifestyle'), [
        _Item('Habits', [
          [
            _p(_getLabel(context, 'dietaryHabits', lifestyle['dietaryHabits']), 'Diet'),
            _p(_getLabel(context, 'smokingHabits', lifestyle['smokingHabits']), 'Smoking'),
            _p(_getLabel(context, 'drinkingHabits', lifestyle['drinkingHabits']), 'Drinking'),
          ]
        ]),
        _Item('Assets', [
          [
            _p(_formatYesNo(lifestyle['ownAHouse']), 'Own a house', prefix: 'Own a house - '),
            _p(_formatYesNo(lifestyle['ownACar']), 'Own a car', prefix: 'Own a car - '),
            _p(_formatYesNo(lifestyle['openToPets']), 'Open to pets', prefix: 'Open to pets - '),
          ]
        ]),
        _row('Languages known', _formatArray(lifestyle['languages'], context, 'languages')),
        _row('Hobbies', _formatArray(lifestyle['hobbies'], context, 'hobbies')),
        _row('Interests', _formatArray(lifestyle['interest'], context, 'interests')),
        _row('Food I cook', lifestyle['foodICook']),
        _row('Favourite Music', _formatArray(lifestyle['favMusic'], context, 'music')),
        _row('Favourite Read', lifestyle['favRead']),
        _row('Favourite books', _formatArray(lifestyle['books'], context, 'books')),
        _row('Dress style', _formatArray(lifestyle['dress'], context, 'dressStyle')),
        _row('Sports', _formatArray(lifestyle['sports'], context, 'sports')),
        _row('Favourite Cuisine', _formatArray(lifestyle['cuisine'], context, 'cuisines')),
        _row('Favourite Movies', lifestyle['movies']),
        _row('Favourite TV shows', lifestyle['favTVShow']),
        _row('Vacation Destination', lifestyle['vacayDestination']),
      ]),
    ];
  }

  // ---------------------------------------------------------------- widgets

  Widget _photoImage(String? url, String gender, double size) {
    final placeholder = Image.asset(getGenderPlaceholder(gender), fit: BoxFit.cover, width: size, height: size);
    if (url == null || url.isEmpty) return placeholder;
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      width: size,
      height: size,
      placeholder: (context, url) => placeholder,
      errorWidget: (context, url, error) {
        debugPrint('Image load error: $error for URL: $url');
        return placeholder;
      },
    );
  }

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 5,
            height: 5,
            margin: const EdgeInsets.only(top: 8, right: 7),
            decoration: const BoxDecoration(color: Color(0xFFC4C8CF), shape: BoxShape.circle),
          ),
          Flexible(
            child: Text(text, style: const TextStyle(fontSize: 14.5, color: Color(0xFF4A5060), height: 1.35)),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoHeader(String? imageUrl, String gender, List<dynamic> profilePics) {
    final busy = _uploadingPhotoId != null;
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 34, 16, 20),
      child: Column(
        children: [
          SizedBox(
            width: 130,
            height: 122,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                GestureDetector(
                  onTap: () => setState(() => _uploadModalOpen = true),
                  child: Container(
                    width: 118,
                    height: 118,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Js.greyBg),
                    child: ClipOval(child: _photoImage(imageUrl, gender, 118)),
                  ),
                ),
                if (profilePics.isNotEmpty)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 22),
                      height: 22,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Js.red,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text('${profilePics.length}',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                    ),
                  ),
                Positioned(
                  bottom: 0,
                  child: SizedBox(
                    height: 32,
                    child: FilledButton(
                      onPressed: busy ? null : () => _addPhotos(profilePics),
                      style: FilledButton.styleFrom(
                        backgroundColor: Js.red,
                        disabledBackgroundColor: Js.red.withValues(alpha: 0.7),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: busy
                          ? const SizedBox(
                              width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Add photos',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _bullet('Profile with photo gives 10 times better response'),
              _bullet('Add quality photos, your photos are safe with us'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompletionCard(int percent, _Sec? firstEmpty, bool needsPhoto) {
    final done = percent >= 100;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 26, 10, 10),
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: Js.red.withValues(alpha: 0.35)),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1))],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 62,
            height: 62,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 62,
                  height: 62,
                  child: CircularProgressIndicator(
                    value: percent / 100,
                    strokeWidth: 5,
                    color: Js.red,
                    backgroundColor: const Color(0xFFECEDF1),
                  ),
                ),
                Text('$percent%', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Js.ink)),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  done
                      ? 'Your profile is complete. Great job!'
                      : 'Add a few more details to make your profile rich!',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF2E3442), height: 1.3),
                ),
                if (!done) ...[
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () {
                      if (firstEmpty != null) {
                        _scrollTo(firstEmpty.key);
                      } else if (needsPhoto) {
                        _scrollTo(_photosKey);
                      }
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Complete your profile',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Js.red)),
                          SizedBox(width: 14),
                          Icon(Icons.arrow_forward, size: 18, color: Js.red),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({
    Key? key,
    required String title,
    required IconData icon,
    required Widget body,
    required VoidCallback? onAction,
    IconData actionIcon = Icons.edit_square,
    String? actionTooltip,
  }) {
    return Container(
      key: key,
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 3, offset: Offset(0, 1))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 22, color: _iconColor),
              const SizedBox(width: 17),
              Expanded(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w500, color: Js.ink)),
              ),
              IconButton(
                tooltip: actionTooltip ?? 'Edit $title',
                onPressed: onAction,
                icon: Icon(actionIcon, size: 26, color: const Color(0xFF4B5563)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(padding: const EdgeInsets.only(right: 10), child: body),
        ],
      ),
    );
  }

  Widget _line(List<_Part> parts, {TextStyle value = _valueStyle, TextStyle missing = _missingStyle}) {
    final spans = <TextSpan>[];
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) spans.add(TextSpan(text: ', ', style: value));
      spans.add(TextSpan(text: parts[i].text, style: parts[i].missing ? missing : value));
    }
    return Text.rich(TextSpan(children: spans));
  }

  Widget _sectionBody(_Sec sec) {
    if (sec.facts.isNotEmpty) {
      final rows = <Widget>[];
      for (var i = 0; i < sec.facts.length; i += 2) {
        final right = i + 1 < sec.facts.length ? sec.facts[i + 1] : null;
        rows.add(Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _line([sec.facts[i]], value: _factStyle, missing: _factMissingStyle)),
              const SizedBox(width: 12),
              Expanded(
                  child: right == null
                      ? const SizedBox.shrink()
                      : _line([right], value: _factStyle, missing: _factMissingStyle)),
            ],
          ),
        ));
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in sec.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.label != null) ...[
                        Text(item.label!, style: _labelStyle),
                        const SizedBox(height: 4),
                      ],
                      for (final l in item.lines) _line(l),
                    ],
                  ),
                ),
                if (item.trailing != null) ...[const SizedBox(width: 10), item.trailing!],
              ],
            ),
          ),
      ],
    );
  }

  List<String> get _vibeKeys {
    final life = _profileData?['lifeStyleData'] as Map<String, dynamic>? ?? const {};
    return [for (final k in (life['vibes'] as List?) ?? const []) '$k'];
  }

  Future<void> _pickVibes() async {
    final saved = await Navigator.of(context).push<List<String>>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => VibePickerScreen(initial: _vibeKeys, onSave: _profileService.saveVibes),
    ));
    if (saved != null && mounted) {
      jsToast(context, 'Interests saved');
      await _loadProfile(silent: true);
    }
  }

  /// "Interests (3/5)" with emoji pills, or a "What's your vibe?" invitation when none are picked.
  Widget _vibesCard() {
    final vibes = vibesFrom(_vibeKeys);
    if (vibes.isEmpty) {
      return Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          gradient: const LinearGradient(colors: [Color(0xFFFDE6EA), Color(0xFFEDE7FB)]),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text("What's your vibe?", style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Js.ink)),
          const SizedBox(height: 4),
          const Text('Add interests to show your personality and start better conversations.',
              style: TextStyle(fontSize: 14, color: Color(0xFF4B5160), height: 1.35)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in const ['meditation', 'cooking', 'trekking', 'reading']) VibeChip(vibeFor(k)!),
          ]),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _pickVibes,
            style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: Js.red),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Pick your interests', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              SizedBox(width: 8),
              Icon(Icons.arrow_forward, size: 18),
            ]),
          ),
        ]),
      );
    }
    return _card(
      title: 'Interests (${vibes.length}/$maxVibes)',
      icon: Icons.format_quote_rounded,
      onAction: _pickVibes,
      body: Padding(
        padding: const EdgeInsets.only(bottom: 14, top: 4),
        child: Wrap(spacing: 8, runSpacing: 10, children: [for (final v in vibes) VibeChip(v)]),
      ),
    );
  }

  Widget _buildPhotosCard(List<dynamic> profilePics, String clientId, String gender) {
    return _card(
      key: _photosKey,
      title: 'Photos',
      icon: Icons.photo_library_outlined,
      actionIcon: Icons.add_a_photo_outlined,
      actionTooltip: 'Add photo',
      onAction: _uploadingPhotoId != null ? null : _handlePhotoFileSelect,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            profilePics.isEmpty
                ? 'You have not added any photos yet'
                : '${profilePics.length} photo${profilePics.length == 1 ? '' : 's'} added. Tap your main photo above to change it.',
            style: const TextStyle(fontSize: 14, color: Js.muted, height: 1.35),
          ),
          const SizedBox(height: 12),
          _buildPhotoGrid(profilePics, clientId, gender),
          const SizedBox(height: 10),
          const Divider(height: 1, color: Js.line),
          InkWell(
            onTap: () => context.push('/privacy-settings'),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  Icon(Icons.lock_outline, size: 22, color: _iconColor),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Photo privacy', style: _labelStyle),
                        SizedBox(height: 2),
                        Text('Choose who can see your photos',
                            style: TextStyle(fontSize: 14, color: Js.muted, height: 1.3)),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: Js.muted),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoGrid(List<dynamic> profilePics, String clientId, String gender) {
    return GridView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: profilePics.length + 1,
      itemBuilder: (context, index) {
        if (index == profilePics.length) {
          return _buildAddPhotoButton();
        }

        final pic = profilePics[index] as Map<String, dynamic>;
        final photoId = pic['id']?.toString() ?? pic['_id']?.toString() ?? '';
        // Use clientID from misc if available, otherwise use clientId parameter
        final misc = _profileData!['miscellaneous'] as Map<String, dynamic>?;
        final clientIdFromMisc = misc?['clientID']?.toString();
        final effectiveClientId = (clientIdFromMisc != null &&
                clientIdFromMisc.isNotEmpty)
            ? clientIdFromMisc
            : (clientId.isNotEmpty
                ? clientId
                : (Provider.of<AuthProvider>(context, listen: false).user?.id ??
                    ''));
        final imageUrl = effectiveClientId.isNotEmpty && photoId.isNotEmpty
            ? ApiConfig.buildImageUrl(effectiveClientId, photoId)
            : null;
        final isPrimary = pic['primary'] == true;
        final isDeleting = _deletingPhotoId == photoId;

        return Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: isPrimary ? Js.red : Js.line,
                  width: isPrimary ? 2 : 1,
                ),
                color: Js.greyBg,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: imageUrl != null
                    ? CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Image.asset(
                          getGenderPlaceholder(gender),
                          fit: BoxFit.cover,
                        ),
                        errorWidget: (context, url, error) => Image.asset(
                          getGenderPlaceholder(gender),
                          fit: BoxFit.cover,
                        ),
                      )
                    : Image.asset(
                        getGenderPlaceholder(gender),
                        fit: BoxFit.cover,
                      ),
              ),
            ),
            if (isPrimary)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  decoration: const BoxDecoration(
                    color: Js.red,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(4)),
                  ),
                  child: const Text(
                    'Profile photo',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            Positioned(
              top: 6,
              right: 6,
              child: GestureDetector(
                onTap: isDeleting ? null : () => _deletePhoto(photoId),
                child: Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                  ),
                  child: isDeleting
                      ? const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.delete_outline, color: Colors.white, size: 16),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAddPhotoButton() {
    final busy = _uploadingPhotoId != null;
    return Material(
      color: Js.redSoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: Js.red.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: busy ? null : _handlePhotoFileSelect,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: busy
                ? const [
                    SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Js.red)),
                    SizedBox(height: 8),
                    Text('Uploading...', style: TextStyle(fontSize: 13, color: Js.muted)),
                  ]
                : const [
                    Icon(Icons.add_a_photo_outlined, size: 26, color: Js.red),
                    SizedBox(height: 6),
                    Text('Add photo', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Js.red)),
                  ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _profileData == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: JsAppBar(title: 'My Profile', onBack: _back),
        body: const Center(child: CircularProgressIndicator(color: Js.red)),
      );
    }

    if (_profileData == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: JsAppBar(title: 'My Profile', onBack: _back),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 48, color: Js.muted),
                const SizedBox(height: 14),
                Text(_error ?? 'Failed to load profile', textAlign: TextAlign.center, style: Js.body),
                const SizedBox(height: 20),
                SizedBox(width: 200, child: JsButton('Retry', onPressed: _loadProfile)),
              ],
            ),
          ),
        ),
      );
    }

    final basic = _profileData!['basic'] as Map<String, dynamic>? ?? {};
    final misc = _profileData!['miscellaneous'] as Map<String, dynamic>? ?? {};

    final profileId = misc['heartsId'] != null ? 'ABH-${misc['heartsId']}' : 'My Profile';
    final profileImageUrl = _getProfileImageUrl();
    final clientId = _getClientId() ?? '';
    final gender = basic['gender']?.toString() ?? 'M';
    final profilePics = misc['profilePic'] as List<dynamic>? ?? [];

    final sections = _sections(context);
    var total = 1; // the photo
    var filled = profilePics.isNotEmpty ? 1 : 0;
    for (final s in sections) {
      for (final p in s.parts) {
        total++;
        if (!p.missing) filled++;
      }
    }
    final percent = (filled * 100 / total).round().clamp(0, 100);
    final firstEmpty = sections.cast<_Sec?>().firstWhere((s) => s!.hasEmpty, orElse: () => null);

    _maybeDeepLink();

    return Scaffold(
      backgroundColor: Js.greyBg,
      appBar: JsAppBar(
        title: profileId,
        onBack: _back,
        actions: [
          IconButton(
            tooltip: 'Photos',
            icon: const Icon(Icons.add_a_photo_outlined, size: 24, color: Js.ink),
            onPressed: () => _scrollTo(_photosKey),
          ),
          IconButton(
            tooltip: 'Preview',
            icon: const Icon(Icons.visibility_outlined, size: 25, color: Js.ink),
            onPressed: clientId.isEmpty
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => ProfileScreen(id: clientId, ownPreview: true))),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            color: Js.red,
            onRefresh: () => _loadProfile(silent: true),
            child: SingleChildScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildPhotoHeader(profileImageUrl, gender, profilePics),
                  _buildCompletionCard(percent, firstEmpty, profilePics.isEmpty),
                  _buildPhotosCard(profilePics, clientId, gender),
                  for (final s in sections) ...[
                    if (s.title == 'Lifestyle') _vibesCard(),
                    _card(
                      key: s.key,
                      title: s.title,
                      icon: s.icon,
                      onAction: () => _openEdit(s.route),
                      body: _sectionBody(s),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_uploadModalOpen) _buildUploadModal(),
        ],
      ),
    );
  }

  void _closeUploadModal() => setState(() {
        _uploadModalOpen = false;
        _selectedFile = null;
        _uploadPreview = null;
        _uploadError = null;
      });

  Widget _buildUploadModal() {
    return GestureDetector(
      onTap: _uploadingImage ? null : _closeUploadModal,
      child: Container(
        color: Colors.black54,
        child: Center(
          child: GestureDetector(
            onTap: () {}, // Prevent closing when tapping modal content
            child: Container(
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Profile photo',
                            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Js.ink)),
                      ),
                      IconButton(
                        onPressed: _uploadingImage ? null : _closeUploadModal,
                        icon: const Icon(Icons.close, color: Js.muted),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('This photo is shown first on your profile.', style: Js.small),
                        const SizedBox(height: 16),
                        if (_uploadPreview != null)
                          Container(
                            height: 200,
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Js.line),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: Image.file(
                                File(_uploadPreview!),
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        JsButton(
                          _selectedFile == null ? 'Choose photo' : 'Upload photo',
                          busy: _uploadingImage,
                          onPressed: _selectedFile == null ? _pickImage : _uploadProfileImage,
                        ),
                        if (_selectedFile != null) ...[
                          const SizedBox(height: 10),
                          JsButton('Choose another', outlined: true, onPressed: _uploadingImage ? null : _pickImage),
                        ],
                        if (_uploadError != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _uploadError!,
                            style: const TextStyle(color: Js.red, fontSize: 13),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
