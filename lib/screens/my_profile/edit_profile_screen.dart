import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../member/biodata/biodata_row.dart';
import '../../member/prompts/prompts_card.dart';
import '../../member/profile_fields.dart';
import '../../member/verification/gold_badge_banner.dart';
import '../../member/verification/gold_badge_icon.dart';

/// My Profile / Edit Profile, laid out like the reference app's own-profile page:
/// photo with "Add photos", a completion card, then one white card per section with
/// a pencil that opens the section editor.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

// Sizes and colours measured on the reference screens (575px shots of a 411dp phone: 1px = 0.715dp).
const _pageBg = Color(0xFFF0F1F5);
const _ink = Color(0xFF16181D);
const _grey = Color(0xFF5E636E);
const _chipBg = Color(0xFFF0F1F3);
const _ruleColor = Color(0xFFE8E9ED);
const _side = 15.0;
const _titleStyle = TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: _ink, height: 1.2);
const _rowStyle = TextStyle(fontSize: 16, color: _ink, height: 1.35);
const _subStyle = TextStyle(fontSize: 14.5, color: _grey, height: 1.35);
const _missingLabelStyle = TextStyle(fontSize: 16, color: Color(0xFF6B7080), height: 1.4);
const _cardDecoration = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.all(Radius.circular(18)),
  boxShadow: [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 2))],
);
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
    ProfileService.profileChanged.addListener(_onProfileChanged);
  }

  void _onProfileChanged() {
    if (mounted) _loadProfile(silent: true);
  }

  @override
  void dispose() {
    ProfileService.profileChanged.removeListener(_onProfileChanged);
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
      final lookupProvider = Provider.of<LookupProvider>(context, listen: false);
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
                  orElse: () => states.isNotEmpty ? states.first : LookupOption(label: '', value: ''),
                );
                stateLabel = state.label;

                // Get city label
                if (cityId != null && stateId.isNotEmpty) {
                  try {
                    final cities = await lookupProvider.getCities(stateId);
                    final city = cities.firstWhere(
                      (c) => c.value?.toString() == cityId,
                      orElse: () => cities.isNotEmpty ? cities.first : LookupOption(label: '', value: ''),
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
        final birthPlace = await _placeLabel(lookupProvider, horo['countryOfBirth']?.toString(),
            horo['stateOfBirth']?.toString(), horo['cityOfBirth']?.toString());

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
      await _profileService.uploadProfileImage(_selectedFile!.path, primary: true);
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
        title: const Text('Delete Photo', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Js.ink)),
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

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  String _formatDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return '';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day} ${_months[date.month - 1]} ${date.year}';
    } catch (_) {
      return dateString;
    }
  }

  /// "Aug 18, 1992, 18 hrs:20 mins", like the reference app.
  String _birthDateTime(String? dob, String? time) {
    String date = '';
    if (dob != null && dob.isNotEmpty) {
      final d = DateTime.tryParse(dob);
      date = d == null ? dob : '${_months[d.month - 1]} ${d.day}, ${d.year}';
    }
    String t = (time ?? '').trim();
    final m = RegExp(r'^(\d{1,2}):(\d{2})\s*([AaPp][Mm])?').firstMatch(t);
    if (m != null) {
      var h = int.parse(m.group(1)!);
      final ap = m.group(3)?.toLowerCase();
      if (ap == 'pm' && h < 12) h += 12;
      if (ap == 'am' && h == 12) h = 0;
      t = '$h hrs:${m.group(2)} mins';
    }
    if (date.isEmpty) return t;
    return t.isEmpty ? date : '$date, $t';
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

      final lookupProvider = Provider.of<LookupProvider>(context, listen: false);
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
    return _Item(
        label,
        [
          [s == null ? const _Part(_notFilled, missing: true) : _Part(s)]
        ],
        trailing: s == null ? null : trailing);
  }

  /// A value or a red "Name?" prompt, for rows with several values.
  _Part _p(dynamic value, String missingLabel, {String prefix = ''}) {
    final s = _v(value);
    return s == null ? _Part('$missingLabel?', missing: true) : _Part('$prefix$s');
  }

  String? _getClientId() {
    if (_profileData == null) return null;
    final misc = _profileData!['miscellaneous'] as Map<String, dynamic>?;
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    return misc?['clientID']?.toString() ?? authProvider.user?.id ?? misc?['heartsId']?.toString();
  }

  // ---------------------------------------------------------------- navigation

  GlobalKey _keyFor(String id) => _secKeys.putIfAbsent(id, () => GlobalKey());

  void _scrollTo(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), curve: Curves.easeOut, alignment: 0.02);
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollTo(_photosKey);
      });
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
    final lifestyle = _profileData!['lifeStyleData'] as Map<String, dynamic>? ?? {};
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
          [
            _v(about['description'] ?? about['aboutYourself']) == null
                ? const _Part(_notFilled, missing: true)
                : _Part(_v(about['description'] ?? about['aboutYourself'])!)
          ]
        ]),
        _row('Profile Created by', _getLabel(context, 'managedBy', about['managedBy'])),
        _row('Language known', _formatArray(lifestyle['languages'], context, 'languages')),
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
          [
            _v(_getLabel(context, 'occupation', career['occupation'])) == null
                ? const _Part(_notFilled, missing: true)
                : _Part(_getLabel(context, 'occupation', career['occupation']))
          ],
          [_p(career['organisationName'], 'Organisation Name')],
        ]),
        _row('Interested in settling abroad?', _formatYesNo(career['interestedInSettlingAbroad'])),
        _row('LinkedIn URL', career['linkedInUrl']),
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
        _row('Family Originally From', family['familyOriginallyFrom']),
        _row("Father's Name", family['fatherName']),
        _row("Mother's Name", family['motherName']),
      ]),
      _Sec('Contact Details', Icons.phone_outlined, '/edit-contact', _keyFor('contact'), [
        _row('Email ID', contact['email']),
        _row('Alternate Email ID', contact['alternateEmail'] ?? contact['alternateEmailId']),
        _row('Mobile no.', contact['phoneNumber'],
            trailing: IconButton(
              tooltip: 'Who can see my number',
              visualDensity: VisualDensity.compact,
              onPressed: () => context.push('/privacy-settings'),
              icon: const Icon(Icons.settings, size: 22, color: Color(0xFF4B5563)),
            )),
        _row('Alt. Mobile no', contact['altMobileNumber'] ?? contact['alternateMobileNo']),
        _row('Landline no.', contact['landline']),
        _row('Whose Number Is This', numberOwners[contact['numberBelongsTo']]),
      ]),
      _Sec('Horoscope', Icons.auto_awesome_outlined, '/edit-horoscope', _keyFor('horoscope'), [
        _row('City, Country of Birth', _birthPlace),
        _row('Date & Time of Birth', _birthDateTime(critical['dob']?.toString(), horoscope['timeOfBirth']?.toString())),
        _Item('More About Horoscope', [
          [_p(_getLabel(context, 'rashi', horoscope['rashi']), 'Rashi/Moon Sign', prefix: 'Rashi/Moon Sign - ')],
          [_p(_getLabel(context, 'nakshatra', horoscope['nakshatra']), 'Nakshatra', prefix: 'Nakshatra - ')],
          [_p(_getLabel(context, 'manglik', horoscope['manglik']), 'Manglik Status', prefix: 'Manglik Status - ')],
        ]),
        _row('Horoscope', _getLabel(context, 'horoscopes', horoscope['horoscope'])),
        _row('Horoscope match', horoscopeMatchChoices[horoscope['horoscopeMatch']]),
      ]),
      _Sec('Lifestyle', Icons.restaurant_outlined, '/edit-lifestyle', _keyFor('lifestyle'), [
        _Item('Habits', [
          [
            _p(_getLabel(context, 'dietaryHabits', lifestyle['dietaryHabits']), 'Dietary Habits',
                prefix: 'Dietary Habits - '),
            _p(_getLabel(context, 'smokingHabits', lifestyle['smokingHabits']), 'Smoking Habits',
                prefix: 'Smoking Habits - '),
            _p(_getLabel(context, 'drinkingHabits', lifestyle['drinkingHabits']), 'Drinking Habits',
                prefix: 'Drinking Habits - '),
            _p(_formatYesNo(lifestyle['openToPets']), 'Open to Pets', prefix: 'Open to Pets - '),
          ]
        ]),
        _Item('Assets', [
          [
            _p(_formatYesNo(lifestyle['ownAHouse']), 'Own a house', prefix: 'Own a house - '),
            _p(_formatYesNo(lifestyle['ownACar']), 'Own a car', prefix: 'Own a car - '),
          ]
        ]),
        _row('Food I cook', lifestyle['foodICook']),
        _row('Hobbies', _formatArray(lifestyle['hobbies'], context, 'hobbies')),
        _row('Favourite Music', _formatArray(lifestyle['favMusic'], context, 'music')),
        _row('Favourite books', _formatArray(lifestyle['books'], context, 'books')),
        _row('Dress style', _formatArray(lifestyle['dress'], context, 'dressStyle')),
        _row('Sports', _formatArray(lifestyle['sports'], context, 'sports')),
        _row('Favourite Cuisine', _formatArray(lifestyle['cuisine'], context, 'cuisines')),
        _row('Favourite Movies', lifestyle['movies']),
        _row('Favourite Read', lifestyle['favRead']),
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

  // ---------------------------------------------------------------- building blocks

  /// A white section card: big title, outline pencil, then its rows.
  Widget _box({
    Key? key,
    required String title,
    VoidCallback? onEdit,
    Widget? action,
    required List<Widget> children,
    EdgeInsets padding = const EdgeInsets.fromLTRB(16, 14, 16, 16),
  }) {
    return Container(
      key: key,
      margin: const EdgeInsets.fromLTRB(_side, 0, _side, 14),
      padding: padding,
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: _titleStyle)),
              if (action != null) action,
              if (onEdit != null)
                InkResponse(
                  onTap: onEdit,
                  radius: 22,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.edit_outlined, size: 24, color: _ink),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }

  /// An icon and a line of text.
  Widget _iconRow(IconData icon, String text, {Widget? trailing, int? maxLines}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 22, color: _ink)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(text,
                maxLines: maxLines, overflow: maxLines == null ? null : TextOverflow.ellipsis, style: _rowStyle),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ],
      ),
    );
  }

  Widget get _rule => const Divider(height: 1, thickness: 1, color: _ruleColor);

  /// A grey rounded chip with an icon.
  Widget _chip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
      decoration: BoxDecoration(color: _chipBg, borderRadius: BorderRadius.circular(22)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19, color: _ink),
          const SizedBox(width: 7),
          Flexible(child: Text(text, style: const TextStyle(fontSize: 15, color: _ink))),
        ],
      ),
    );
  }

  Widget _chips(List<Widget> chips) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Wrap(spacing: 8, runSpacing: 8, children: chips),
      );

  /// Marital status / date of birth: open lock while the one change is left, closed after it.
  Widget _onceRow(IconData icon, String text, bool left) {
    return InkWell(
      onTap: () {
        if (left) {
          _openEdit('/edit-critical');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('You have already changed this once. Please contact support to change it again.')));
        }
      },
      child: _iconRow(icon, text,
          trailing: Icon(left ? Icons.lock_open_outlined : Icons.lock_outline, size: 20, color: _grey)),
    );
  }

  /// Grey list of the empty fields with a red "Add" on the right, as in the reference app.
  Widget _missingRow(List<String> labels, VoidCallback onAdd, {bool rule = true}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (rule) ...[const SizedBox(height: 6), _rule],
        InkWell(
          onTap: onAdd,
          child: Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(labels.join(', '), style: _missingLabelStyle)),
                const SizedBox(width: 12),
                const Text('Add', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Js.red)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// A white square with an icon (career and education).
  Widget _iconTile(IconData icon) => Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 6, offset: Offset(0, 1))],
        ),
        child: Icon(icon, size: 22, color: _ink),
      );

  Widget _tileRow(IconData icon, String title, String? subtitle) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          _iconTile(icon),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _ink, height: 1.3)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 14.5, color: _grey, height: 1.3)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Rows with a thin rule after every second one (the reference app's grouping).
  List<Widget> _grouped(List<Widget> rows) => [
        for (var i = 0; i < rows.length; i++) ...[
          rows[i],
          if (i.isEven && i < rows.length - 1) _rule,
        ],
      ];

  // ---------------------------------------------------------------- small formatters

  static const _fullMonths = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December'
  ];

  String? _longDate(dynamic value) {
    final d = value is DateTime ? value : DateTime.tryParse('${value ?? ''}');
    if (d == null) return null;
    final l = d.toLocal();
    return '${l.day} ${_fullMonths[l.month - 1]}, ${l.year}';
  }

  /// Label of a code, or null when it is empty.
  String? _l(String key, dynamic value, [String? fallbackKey]) => _v(_getLabel(context, key, value, fallbackKey));

  String? _rupees(dynamic income) {
    final s = _v(_formatIncome(income));
    return s?.replaceAll('Rs. ', '₹').replaceAll('Lakh', 'Lacs');
  }

  String? _heightText(dynamic height) {
    final inches = int.tryParse('${height ?? ''}') ?? 0;
    if (inches <= 0) return null;
    return '${_formatHeight(height)} (${(inches * 0.0254).toStringAsFixed(2)} mts)';
  }

  List<String> _list(dynamic value, String lookupKey) {
    if (value is! List) return const [];
    final lookup = Provider.of<LookupProvider>(context, listen: false);
    return [
      for (final item in value)
        if (_v(lookup.getLabelFromValue(lookupKey, item) ?? item) != null)
          '${lookup.getLabelFromValue(lookupKey, item) ?? item}'
    ];
  }

  String _andJoin(List<String> items) =>
      items.length <= 1 ? items.join() : '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';

  bool _yes(dynamic value) => _formatYesNo(value) == 'Yes';
  bool _no(dynamic value) => _formatYesNo(value) == 'No';

  // ---------------------------------------------------------------- sections, as in the reference app

  Map<String, dynamic> _part(String name) => _profileData?[name] as Map<String, dynamic>? ?? const {};

  Widget _header(String name, String profileId) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_side + 6, 2, _side - 2, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text(name,
                        style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w700, color: _ink, height: 1.2)),
                  ),
                  if (_part('miscellaneous')['goldBadge'] == true) ...[
                    const SizedBox(width: 8),
                    const GoldBadgeIcon(size: 20),
                  ],
                ]),
                const SizedBox(height: 4),
                InkWell(
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: profileId));
                    if (mounted) jsToast(context, 'Profile ID copied');
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('ID - $profileId', style: const TextStyle(fontSize: 14, color: _grey)),
                      const SizedBox(width: 6),
                      const Icon(Icons.copy_outlined, size: 15, color: _grey),
                    ],
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit basic details',
            onPressed: () => _openEdit('/edit-profile-basic'),
            icon: const Icon(Icons.edit_outlined, size: 25, color: _ink),
          ),
        ],
      ),
    );
  }

  Widget _aboutCard() {
    final about = _part('about');
    final text = _v(about['description'] ?? about['aboutYourself']);
    return _box(
      key: _keyFor('about'),
      title: 'About Me',
      onEdit: () => _openEdit('/edit-about'),
      children: [
        if (text == null)
          _missingRow(const ['Write a few lines about yourself'], () => _openEdit('/edit-about'), rule: false)
        else
          Padding(padding: const EdgeInsets.only(top: 4), child: _quote('"$text"')),
      ],
    );
  }

  bool _aboutOpen = false;

  /// Italic bio cut after three lines with "... View More".
  Widget _quote(String text) {
    const style = TextStyle(fontSize: 17, fontStyle: FontStyle.italic, color: _ink, height: 1.55);
    const more = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _ink, height: 1.55);
    return LayoutBuilder(builder: (context, c) {
      if (_aboutOpen) {
        return GestureDetector(
          onTap: () => setState(() => _aboutOpen = false),
          child: Text(text, style: style),
        );
      }
      bool fits(String s, {bool tail = true}) {
        final tp = TextPainter(
          text: TextSpan(
              children: [TextSpan(text: s, style: style), if (tail) const TextSpan(text: ' View More', style: more)]),
          maxLines: 3,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: c.maxWidth);
        return !tp.didExceedMaxLines;
      }

      if (fits(text, tail: false)) return Text(text, style: style);
      var lo = 0, hi = text.length;
      while (lo < hi) {
        final mid = (lo + hi + 1) ~/ 2;
        if (fits('${text.substring(0, mid).trimRight()} ...')) {
          lo = mid;
        } else {
          hi = mid - 1;
        }
      }
      return GestureDetector(
        onTap: () => setState(() => _aboutOpen = true),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '${text.substring(0, lo).trimRight()} ...', style: style),
          const TextSpan(text: ' View More', style: more),
        ])),
      );
    });
  }

  Widget _basicCard() {
    final basic = _part('basic');
    final critical = _part('critical');
    final about = _part('about');
    final family = _part('family');
    final life = _part('lifeStyleData');
    final misc = _part('miscellaneous');

    final managed = _l('managedBy', about['managedBy']);
    final height = _heightText(basic['height']);
    final body = _l('bodyType', about['bodyType']);
    final place = [
      _v(_cityLabel) ?? _l('city', basic['city'] ?? misc['city']),
      _v(_stateLabel) ?? _l('state', basic['state'] ?? misc['state']),
      _v(_countryLabel) ?? _l('country', basic['country'] ?? misc['country']),
    ].whereType<String>().toList();
    final gothra = _v(family['gothra']);
    final faith = [
      _l('religion', basic['religion']),
      _l('casts', basic['cast']),
      if (gothra != null) '$gothra gotra',
    ].whereType<String>().toList();
    final tongue = _l('motherTongue', basic['motherTongue']);
    final also = _list(life['languages'], 'languages').where((l) => l != tongue).toList();
    final income = _rupees(basic['income']);
    final thal = _l('thalassemia', about['thalassemia']);
    final hiv = _v(_formatYesNo(about['hivPositive']));
    final challenged = _l('disability', about['disability']);
    final marital = _l('maritalStatus', critical['maritalStatus']);
    final dob = _longDate(critical['dob']);
    final left = (critical['editsLeft'] as Map?) ?? const {};

    final rows = <Widget>[
      if (managed != null) _iconRow(Icons.person_outline, 'Profile managed by $managed'),
      if (height != null) _iconRow(Icons.straighten, 'Height $height${body == null ? '' : ' • $body build'}'),
      if (place.isNotEmpty) _iconRow(Icons.location_on_outlined, 'Lives in ${place.join(', ')}'),
      if (faith.isNotEmpty) _iconRow(Icons.menu_book_outlined, faith.join('  •  ')),
      if (tongue != null)
        _iconRow(Icons.translate, 'Mother tongue is $tongue${also.isEmpty ? '' : '  •  Also knows ${_andJoin(also)}'}'),
      if (income != null) _iconRow(Icons.account_balance_wallet_outlined, 'Earns $income per annum'),
      if (thal != null || hiv != null)
        _iconRow(
            Icons.monitor_heart_outlined,
            [
              if (challenged != null && challenged.toLowerCase() != 'none') 'Challenged - $challenged',
              if (thal != null) 'Thalassemia - $thal',
              if (hiv != null) 'HIV+ - $hiv',
            ].join(' | ')),
    ];

    final diet = _l('dietaryHabits', life['dietaryHabits']);
    String? habit(dynamic v, String never, String verb) {
      final s = _v(v)?.toLowerCase();
      if (s == null) return null;
      if (s == 'never' || s == 'no' || s == 'n') return never;
      return '$verb ${_l(verb == 'Drinks' ? 'drinkingHabits' : 'smokingHabits', v)?.toLowerCase() ?? s}';
    }

    final drink = habit(life['drinkingHabits'], "Doesn't drink", 'Drinks');
    final smoke = habit(life['smokingHabits'], "Doesn't smoke", 'Smokes');

    final missing = <String>[
      if (managed == null) 'Profile managed by',
      if (height == null) 'Height',
      if (body == null) 'Body type',
      if (place.isEmpty) 'City',
      if (tongue == null) 'Mother tongue',
      if (income == null) 'Income',
      if (diet == null) 'Diet',
      if (drink == null) 'Drinking',
      if (smoke == null) 'Smoking',
      if (_v(life['openToPets']) == null) 'Open to Pets',
    ];
    String routeFor(String first) =>
        const {
          'Profile managed by': '/edit-about',
          'Body type': '/edit-about',
          'Diet': '/edit-lifestyle',
          'Drinking': '/edit-lifestyle',
          'Smoking': '/edit-lifestyle',
          'Open to Pets': '/edit-lifestyle',
        }[first] ??
        '/edit-profile-basic';

    return _box(
      key: _keyFor('basic'),
      title: 'Basic Details',
      onEdit: () => _openEdit('/edit-profile-basic'),
      children: [
        ..._grouped(rows),
        if (diet != null || drink != null || smoke != null || _yes(life['openToPets']))
          _chips([
            if (diet != null) _chip(Icons.eco_outlined, diet),
            if (drink != null) _chip(Icons.wine_bar_outlined, drink),
            if (smoke != null) _chip(Icons.smoke_free, smoke),
            if (_yes(life['openToPets'])) _chip(Icons.pets_outlined, 'Open to pets'),
          ]),
        if (marital != null || dob != null) ...[
          const SizedBox(height: 10),
          const Text('You can edit the following fields only once:',
              style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: _grey)),
          const SizedBox(height: 2),
          if (marital != null) _onceRow(Icons.diamond_outlined, marital, (left['maritalStatus'] ?? 1) != 0),
          if (dob != null) _onceRow(Icons.cake_outlined, dob, (left['dob'] ?? 1) != 0),
        ],
        if (missing.isNotEmpty) _missingRow(missing, () => _openEdit(routeFor(missing.first))),
      ],
    );
  }

  Widget _careerCard() {
    final career = _part('career');
    final occupation = _l('occupation', career['occupation']);
    final org = _v(career['organisationName']);
    final sector = _l('employed_in', career['employed_in']);
    final aboutCareer = _v(career['aboutMyCareer']);
    final abroad = career['interestedInSettlingAbroad'];
    final linkedIn = _v(career['linkedInUrl']);
    final missing = <String>[
      if (occupation == null) 'Occupation',
      if (org == null) 'Organisation Name',
      if (sector == null) 'Employed In',
      if (aboutCareer == null) 'About My Career',
      if (_v(abroad) == null) 'Settling abroad',
      if (linkedIn == null) 'LinkedIn URL',
    ];
    final sub = [org, sector].whereType<String>().join(' | ');
    return _box(
      key: _keyFor('career'),
      title: 'Career',
      onEdit: () => _openEdit('/edit-career'),
      children: [
        if (occupation != null || sub.isNotEmpty)
          _tileRow(Icons.work_outline, occupation ?? sector ?? 'Career', sub.isEmpty ? null : sub),
        if (aboutCareer != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Text(aboutCareer, maxLines: 3, overflow: TextOverflow.ellipsis, style: _subStyle),
          ),
        if (linkedIn != null)
          _iconRow(Icons.link, linkedIn.replaceFirst(RegExp(r'^https?://(www\.)?'), ''), maxLines: 1),
        if (_yes(abroad) || _no(abroad)) ...[
          const SizedBox(height: 6),
          _rule,
          _chips([
            _chip(Icons.push_pin_outlined,
                _yes(abroad) ? 'Interested in settling abroad' : 'Interested in settling in India'),
          ]),
        ],
        if (missing.isNotEmpty)
          _missingRow(missing, () => _openEdit('/edit-career'), rule: occupation != null || _v(abroad) != null),
      ],
    );
  }

  Widget _educationCard() {
    final edu = _part('education');
    final degree = _l('qualification', edu['qualification']);
    final ug = _v(edu['otherUGDegree']);
    final school = _v(edu['school']);
    final aboutEdu = _v(edu['aboutEducation']);
    final missing = <String>[
      if (degree == null) 'Highest Degree',
      if (ug == null) 'Under Graduation',
      if (school == null) 'School',
      if (aboutEdu == null) 'About My Education',
    ];
    return _box(
      key: _keyFor('education'),
      title: 'Education',
      onEdit: () => _openEdit('/edit-education'),
      children: [
        if (degree != null) _tileRow(Icons.school_outlined, degree, ug),
        if (school != null) _tileRow(Icons.account_balance_outlined, school, 'School'),
        if (aboutEdu != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Text(aboutEdu, maxLines: 3, overflow: TextOverflow.ellipsis, style: _subStyle),
          ),
        if (missing.isNotEmpty)
          _missingRow(missing, () => _openEdit('/edit-education'), rule: degree != null || school != null),
      ],
    );
  }

  String? _siblings(Map<String, dynamic> family) {
    final b = int.tryParse('${family['brothers'] ?? ''}');
    final s = int.tryParse('${family['sisters'] ?? ''}');
    if (b == null && s == null) return null;
    String one(int? n, dynamic married, String word) {
      if (n == null || n == 0) return '';
      final m = int.tryParse('${married ?? ''}') ?? 0;
      return '$n $word${n == 1 ? '' : 's'}${m > 0 ? ' ($m Married)' : ''}';
    }

    final parts = [one(b, family['marriedBrothers'], 'Brother'), one(s, family['marriedSisters'], 'Sister')]
        .where((p) => p.isNotEmpty)
        .toList();
    return parts.isEmpty ? 'No siblings' : parts.join(', ');
  }

  Widget _familyCard() {
    final family = _part('family');
    final misc = _part('miscellaneous');
    final lookup = Provider.of<LookupProvider>(context, listen: false);
    final basedOut =
        _v(lookup.getCountryLabel(family['familyBasedOutOf'] ?? misc['country']) ?? family['familyBasedOutOf']);
    final income = _rupees(family['familyIncome']);
    final kind = [
      _l('familyType', family['familyType']),
      _l('familyValues', family['familyValues']),
      _l('familyStatus', family['familyStatus']),
    ].whereType<String>().toList();
    final mother = _l('mothersOccupation', family['motherOccupation'], 'occupation');
    final father = _l('fathersOccupation', family['fatherOccupation'], 'occupation');
    final siblings = _siblings(family);
    final aboutFamily = _v(family['aboutMyFamily'] ?? family['aboutFamily']);
    final origin = _v(family['familyOriginallyFrom']);
    final fatherName = _v(family['fatherName']);
    final motherName = _v(family['motherName']);
    String? person(String? name, String? job) => name == null ? job : (job == null ? name : '$name  •  $job');
    final missing = <String>[
      if (basedOut == null) 'Family based out of',
      if (income == null) 'Family Income',
      if (_l('familyType', family['familyType']) == null) 'Family Type',
      if (_l('familyValues', family['familyValues']) == null) 'Family Values',
      if (_l('familyStatus', family['familyStatus']) == null) 'Family Status',
      if (mother == null) "Mother's Occupation",
      if (father == null) "Father's Occupation",
      if (siblings == null) 'Siblings',
      if (_v(family['gothra']) == null) 'Gothra',
      if (_v(family['livingWithParents']) == null) 'Living with parents',
      if (origin == null) 'Family Originally From',
      if (fatherName == null) "Father's Name",
      if (motherName == null) "Mother's Name",
      if (aboutFamily == null) 'About My Family',
    ];
    final motherText = person(motherName, mother);
    final fatherText = person(fatherName, father);
    final people = [
      if (motherText != null) ('Mother', motherText),
      if (fatherText != null) ('Father', fatherText),
      if (siblings != null) ('Siblings', siblings),
    ];
    return _box(
      key: _keyFor('family'),
      title: 'Family',
      onEdit: () => _openEdit('/edit-family'),
      children: [
        if (basedOut != null) _iconRow(Icons.location_on_outlined, 'Based out of $basedOut'),
        if (origin != null) _iconRow(Icons.home_work_outlined, 'Originally from $origin'),
        if (income != null) _iconRow(Icons.account_balance_wallet_outlined, 'Household income - $income p.a'),
        if (kind.isNotEmpty) _iconRow(Icons.diversity_3_outlined, kind.join('  •  ')),
        if (aboutFamily != null) _iconRow(Icons.notes_outlined, aboutFamily, maxLines: 3),
        if (people.isNotEmpty) ...[
          const SizedBox(height: 6),
          for (var i = 0; i < people.length; i++)
            _timelineEntry(people[i].$1, people[i].$2, last: i == people.length - 1),
        ],
        if (_yes(family['livingWithParents'])) _chips([_chip(Icons.push_pin_outlined, 'Living with parents')]),
        if (missing.isNotEmpty) _missingRow(missing, () => _openEdit('/edit-family')),
      ],
    );
  }

  Widget _timelineEntry(String tag, String value, {required bool last}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 26, child: CustomPaint(painter: _TimelinePainter(last: last))),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 1))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: _chipBg, borderRadius: BorderRadius.circular(12)),
                    child: Text(tag, style: const TextStyle(fontSize: 13, color: _grey)),
                  ),
                  const SizedBox(height: 6),
                  Text(value, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: _ink)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactCard() {
    final contact = _part('contact');
    final phone = _v(contact['phoneNumber']);
    final email = _v(contact['email']);
    final altPhone = _v(contact['altMobileNumber'] ?? contact['alternateMobileNo']);
    final altEmail = _v(contact['alternateEmail'] ?? contact['alternateEmailId']);
    final landline = _v(contact['landline']);
    final owner = numberOwners[_v(contact['numberBelongsTo'])];
    final rows = <Widget>[
      if (phone != null)
        _iconRow(Icons.phone_outlined, phone.startsWith('+') || phone.length != 10 ? phone : '+91 $phone',
            trailing: owner == null ? null : Text(owner, style: const TextStyle(fontSize: 14, color: _grey))),
      if (email != null) _iconRow(Icons.mail_outline, email),
      if (altPhone != null) _iconRow(Icons.phone_android_outlined, altPhone),
      if (altEmail != null) _iconRow(Icons.alternate_email, altEmail),
      if (landline != null) _iconRow(Icons.call_outlined, landline),
    ];
    final missing = <String>[
      if (owner == null) 'Whose Number Is This',
      if (altPhone == null) 'Alternate Mobile no.',
      if (altEmail == null) 'Alternate Email ID',
      if (landline == null) 'Landline no.',
    ];
    return _box(
      key: _keyFor('contact'),
      title: 'Contact Details',
      onEdit: () => _openEdit('/edit-contact'),
      children: [
        for (var i = 0; i < rows.length; i++) ...[if (i > 0) _rule, rows[i]],
        if (missing.isNotEmpty) _missingRow(missing, () => _openEdit('/edit-contact'), rule: rows.isNotEmpty),
      ],
    );
  }

  Widget _horoscopeCard() {
    final horo = _part('horoscope');
    final critical = _part('critical');
    final manglik = _l('manglik', horo['manglik']);
    final dob = _longDate(critical['dob']);
    final time = _v(horo['timeOfBirth']);
    final rashi = _l('rashi', horo['rashi']) ?? _l('horoscopes', horo['horoscope']);
    final nakshatra = _l('nakshatra', horo['nakshatra']);
    final stars = [if (rashi != null) 'Rashi - $rashi', if (nakshatra != null) 'Nakshatra - $nakshatra'];
    final rows = <Widget>[
      if (manglik != null) _iconRow(Icons.auto_awesome_outlined, manglik),
      if (dob != null) _iconRow(Icons.cake_outlined, time == null ? dob : '$dob, $time'),
      if (_v(_birthPlace) != null) _iconRow(Icons.location_on_outlined, 'Born in $_birthPlace'),
      if (stars.isNotEmpty) _iconRow(Icons.nightlight_outlined, stars.join('  •  ')),
    ];
    final match = _v(horo['horoscopeMatch']);
    final missing = <String>[
      if (manglik == null) 'Manglik',
      if (match == null) 'Horoscope match',
      if (time == null) 'Time of Birth',
      if (_v(_birthPlace) == null) 'Place of Birth',
      if (rashi == null) 'Rashi',
      if (nakshatra == null) 'Nakshatra',
    ];
    return _box(
      key: _keyFor('horoscope'),
      title: 'Horoscope',
      onEdit: () => _openEdit('/edit-horoscope'),
      children: [
        for (var i = 0; i < rows.length; i++) ...[if (i > 0) _rule, rows[i]],
        if (match == 'must') _chips([_chip(Icons.push_pin_outlined, 'Horoscope match is must')]),
        if (match == 'not_necessary') _chips([_chip(Icons.push_pin_outlined, 'Horoscope match is not necessary')]),
        if (missing.isNotEmpty) _missingRow(missing, () => _openEdit('/edit-horoscope'), rule: rows.isNotEmpty),
      ],
    );
  }

  /// Dark banner that leads to Kundli Milan.
  Widget _horoscopeBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(_side, 0, _side, 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF303030), Color(0xFF4A2E1A), Color(0xFF7E4413)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 8, 18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Match horoscope & check your compatibility with your guna match results',
                      style: TextStyle(fontSize: 15.5, color: Colors.white, height: 1.35)),
                  const SizedBox(height: 14),
                  OutlinedButton(
                    onPressed: () => context.push('/astrology'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white, width: 1.2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child:
                        const Text('+ Create horoscope', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 120, height: 120, child: CustomPaint(painter: _ZodiacPainter())),
          ],
        ),
      ),
    );
  }

  Widget _assetsCard() {
    final life = _part('lifeStyleData');
    final house = life['ownAHouse'];
    final car = life['ownACar'];
    Widget tile(IconData icon, String text) => Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 18),
            decoration: BoxDecoration(color: _chipBg, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 28, color: _grey),
                const SizedBox(height: 14),
                Text(text, style: const TextStyle(fontSize: 16, color: _ink)),
              ],
            ),
          ),
        );
    final tiles = [
      if (_yes(house)) tile(Icons.house_outlined, 'Owns a house'),
      if (_yes(car)) tile(Icons.directions_car_outlined, 'Owns a car'),
    ];
    final missing = [if (_v(house) == null) 'Own a house', if (_v(car) == null) 'Own a car'];
    return _box(
      title: 'Assets',
      onEdit: () => _openEdit('/edit-lifestyle'),
      children: [
        const SizedBox(height: 4),
        if (tiles.isNotEmpty)
          Row(children: [
            for (var i = 0; i < tiles.length; i++) ...[if (i > 0) const SizedBox(width: 12), tiles[i]]
          ])
        else if (missing.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text("Doesn't own a house or a car", style: _rowStyle),
          ),
        if (missing.isNotEmpty) _missingRow(missing, () => _openEdit('/edit-lifestyle'), rule: tiles.isNotEmpty),
      ],
    );
  }

  /// Our lifestyle fields that the reference page has no card for.
  Widget _lifestyleCard() {
    final life = _part('lifeStyleData');
    String? text(dynamic v) => _v(v);
    String? list(dynamic v, String key) {
      final l = _list(v, key);
      return l.isEmpty ? (v is String ? _v(v) : null) : l.join(', ');
    }

    final fields = <(String, String?)>[
      ('Hobbies', list(life['hobbies'], 'hobbies')),
      ('Food I cook', text(life['foodICook'])),
      ('Favourite Music', list(life['favMusic'], 'music')),
      ('Favourite books', list(life['books'], 'books')),
      ('Dress style', list(life['dress'], 'dressStyle')),
      ('Sports', list(life['sports'], 'sports')),
      ('Favourite Cuisine', list(life['cuisine'], 'cuisines')),
      ('Favourite Movies', text(life['movies'])),
      ('Favourite Read', text(life['favRead'])),
      ('Favourite TV shows', text(life['favTVShow'])),
      ('Vacation Destination', text(life['vacayDestination'])),
    ];
    final filled = fields.where((f) => f.$2 != null).toList();
    final missing = [
      for (final f in fields)
        if (f.$2 == null) f.$1
    ];
    return _box(
      key: _keyFor('lifestyle'),
      title: 'Lifestyle',
      onEdit: () => _openEdit('/edit-lifestyle'),
      children: [
        for (var i = 0; i < filled.length; i++) ...[
          if (i > 0) _rule,
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(filled[i].$1, style: const TextStyle(fontSize: 13.5, color: _grey)),
                const SizedBox(height: 3),
                Text(filled[i].$2!, style: _rowStyle),
              ],
            ),
          ),
        ],
        if (missing.isNotEmpty) _missingRow(missing, () => _openEdit('/edit-lifestyle'), rule: filled.isNotEmpty),
      ],
    );
  }

  Widget _biodataCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(_side, 0, _side, 18),
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 16),
      decoration: _cardDecoration,
      child: BiodataRow(onChangePhoto: (_) async => _scrollTo(_photosKey)),
    );
  }

  /// Pale pink strip at the end with the completion ring.
  Widget _completionFooter(int percent, _Sec? firstEmpty, bool needsPhoto) {
    if (percent >= 100) return const SizedBox(height: 10);
    return Container(
      color: const Color(0xFFFFF5F6),
      padding: const EdgeInsets.fromLTRB(_side - 2, 18, _side - 2, 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            SizedBox(
              width: 66,
              height: 66,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 66,
                    height: 66,
                    child: CircularProgressIndicator(
                      value: percent / 100,
                      strokeWidth: 4,
                      color: Js.red,
                      backgroundColor: const Color(0xFFE9EAEE),
                    ),
                  ),
                  Text('$percent%', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Add more details to ensure you attract the right matches',
                      style: TextStyle(fontSize: 15.5, color: _ink, height: 1.35)),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () =>
                        needsPhoto ? _scrollTo(_photosKey) : (firstEmpty == null ? null : _scrollTo(firstEmpty.key)),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Complete your profile',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Js.red)),
                          SizedBox(width: 12),
                          Icon(Icons.arrow_forward, size: 18, color: Js.red),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
        margin: const EdgeInsets.fromLTRB(_side, 0, _side, 14),
        clipBehavior: Clip.antiAlias,
        decoration: _cardDecoration,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFEDE3FB), Colors.white, Color(0xFFFDE9E3)],
              stops: [0, 0.55, 1],
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final k in const ['meditation', 'cooking', 'trekking', 'reading']) VibeChip(vibeFor(k)!),
            ]),
            const SizedBox(height: 14),
            const Text.rich(
                TextSpan(children: [
                  TextSpan(text: "What's your "),
                  TextSpan(text: 'vibe', style: TextStyle(fontStyle: FontStyle.italic)),
                  TextSpan(text: '?'),
                ]),
                style: TextStyle(fontSize: 13.5, color: _ink)),
            const SizedBox(height: 4),
            const Text('Your interests say a lot about you - add yours & let the right person notice',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _ink, height: 1.35)),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _pickVibes,
              style: FilledButton.styleFrom(
                backgroundColor: Js.red,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.fromLTRB(20, 10, 16, 10),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Text('Pick your interests', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                SizedBox(width: 6),
                Icon(Icons.arrow_forward, size: 18),
              ]),
            ),
          ]),
        ),
      );
    }
    return _box(
      title: 'Interests (${vibes.length}/$maxVibes)',
      onEdit: _pickVibes,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: Wrap(spacing: 8, runSpacing: 10, children: [for (final v in vibes) VibeChip(v)]),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- photos

  String? _picUrl(Map<String, dynamic> pic, String clientId) {
    final id = pic['id']?.toString() ?? pic['_id']?.toString() ?? '';
    final misc = _part('miscellaneous');
    final owner = _v(misc['clientID']) ??
        (clientId.isNotEmpty ? clientId : (Provider.of<AuthProvider>(context, listen: false).user?.id ?? ''));
    return owner.isNotEmpty && id.isNotEmpty ? ApiConfig.buildImageUrl(owner, id) : null;
  }

  /// Photo ids are the upload time in milliseconds.
  String? _photosUpdated(List<Map<String, dynamic>> pics) {
    var newest = 0;
    for (final p in pics) {
      final ms = int.tryParse('${p['id'] ?? ''}'.split('~').first) ?? 0;
      if (ms > newest) newest = ms;
    }
    if (newest < 1000000000000) return null;
    final d = DateTime.fromMillisecondsSinceEpoch(newest);
    return '${d.day} ${_fullMonths[d.month - 1]} ${d.year}';
  }

  String get _photoPrivacy => '${_part('miscellaneous')['photoPrivacy'] ?? 'all'}';

  static const _privacyChoices = [
    ('all', 'Visible to all', 'Every member can see your photos'),
    (
      'interest',
      'Only to interest sent/accepted',
      'Only members you sent an interest to, or whose interest you accepted'
    ),
  ];

  Future<void> _pickPhotoPrivacy() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Photo privacy', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: _ink)),
              const SizedBox(height: 4),
              const Text('Choose who can see your photos', style: _subStyle),
              const SizedBox(height: 8),
              for (final c in _privacyChoices)
                InkWell(
                  onTap: () => Navigator.pop(ctx, c.$1),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Icon(_photoPrivacy == c.$1 ? Icons.radio_button_checked : Icons.radio_button_off,
                            color: _photoPrivacy == c.$1 ? Js.red : _grey),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.$2, style: _rowStyle),
                              const SizedBox(height: 2),
                              Text(c.$3, style: const TextStyle(fontSize: 13.5, color: _grey, height: 1.3)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked == _photoPrivacy || !mounted) return;
    try {
      await _profileService.setPhotoPrivacy(picked);
      if (!mounted) return;
      setState(() => (_profileData!['miscellaneous'] as Map<String, dynamic>)['photoPrivacy'] = picked);
      jsToast(context, 'Photo privacy saved');
    } catch (e) {
      if (mounted) jsToast(context, e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> _makeProfilePhoto(String photoId) async {
    try {
      await _profileService.setProfilePic(photoId);
      if (!mounted) return;
      jsToast(context, 'Profile photo changed');
      await _loadProfile(silent: true);
    } catch (e) {
      if (mounted) jsToast(context, e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> _photoActions(Map<String, dynamic> pic, String? url, String gender) async {
    final id = pic['id']?.toString() ?? '';
    final primary = pic['primary'] == true;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) {
        Widget item(String key, IconData icon, String text, {Color color = _ink}) => ListTile(
              leading: Icon(icon, color: color),
              title: Text(text, style: TextStyle(fontSize: 16, color: color)),
              onTap: () => Navigator.pop(ctx, key),
            );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(width: 120, height: 120, child: _photoImage(url, gender, 120)),
              ),
              const SizedBox(height: 8),
              if (primary)
                const Text('This is your profile photo', style: _subStyle)
              else
                item('primary', Icons.account_circle_outlined, 'Set as profile photo'),
              item('privacy', Icons.lock_outline, 'Photo privacy'),
              item('delete', Icons.delete_outline, 'Delete photo', color: Js.red),
              const SizedBox(height: 6),
            ],
          ),
        );
      },
    );
    if (!mounted) return;
    switch (choice) {
      case 'primary':
        await _makeProfilePhoto(id);
      case 'privacy':
        await _pickPhotoPrivacy();
      case 'delete':
        await _deletePhoto(id);
    }
  }

  Widget _photoTile(Map<String, dynamic> pic, String clientId, String gender, double w, double h, {bool big = false}) {
    final url = _picUrl(pic, clientId);
    final id = pic['id']?.toString() ?? '';
    final deleting = _deletingPhotoId == id;
    return GestureDetector(
      onTap: deleting ? null : () => _photoActions(pic, url, gender),
      child: SizedBox(
        width: w,
        height: h,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            fit: StackFit.expand,
            children: [
              url == null
                  ? Image.asset(getGenderPlaceholder(gender), fit: BoxFit.cover)
                  : CachedNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(color: _chipBg),
                      errorWidget: (_, __, ___) => Image.asset(getGenderPlaceholder(gender), fit: BoxFit.cover),
                    ),
              if (big)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                      child: const Text('Profile Photo',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
                    ),
                  ),
                ),
              if (deleting)
                Container(
                  color: Colors.black38,
                  alignment: Alignment.center,
                  child: const SizedBox(
                      width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _addTile(double w, double h, List<dynamic> pics) {
    final busy = _uploadingPhotoId != null;
    return GestureDetector(
      onTap: busy ? null : () => _addPhotos(pics),
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 10, offset: Offset(0, 2))],
        ),
        alignment: Alignment.center,
        child: busy
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Js.red))
            : const Icon(Icons.add, size: 26, color: Color(0xFF9A9EA8)),
      ),
    );
  }

  Widget _photosCard(List<dynamic> rawPics, String clientId, String gender) {
    final pics = [
      for (final p in rawPics)
        if (p is Map) Map<String, dynamic>.from(p)
    ];
    final main = pics.isEmpty ? null : pics.firstWhere((p) => p['primary'] == true, orElse: () => pics.first);
    final others = [
      for (final p in pics)
        if (!identical(p, main)) p
    ];
    final canAdd = pics.length < 20;
    final updated = _photosUpdated(pics);
    final privacy = _privacyChoices.firstWhere((c) => c.$1 == _photoPrivacy, orElse: () => _privacyChoices.first).$2;

    return Container(
      key: _photosKey,
      margin: const EdgeInsets.fromLTRB(_side, 0, _side, 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Photos', style: _titleStyle)),
              if (canAdd)
                InkWell(
                  onTap: _uploadingPhotoId != null ? null : () => _addPhotos(rawPics),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child:
                        Text('Add Photos', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Js.red)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Text('Add upto 20 photos', style: TextStyle(fontSize: 15, color: Color(0xFF3F434C))),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, c) {
            const gap = 12.0;
            final small = (c.maxWidth - gap) * 0.325;
            final bigW = c.maxWidth - gap - small;
            final bigH = small * 2 + gap;
            final tiles = <Widget Function(double, double)>[
              for (final p in others) (w, h) => _photoTile(p, clientId, gender, w, h),
              if (canAdd) (w, h) => _addTile(w, h, rawPics),
            ];
            final side = tiles.take(2).toList();
            final rest = tiles.skip(2).toList();
            final third = (c.maxWidth - gap * 2) / 3;
            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (main != null)
                      _photoTile(main, clientId, gender, bigW, bigH, big: true)
                    else
                      GestureDetector(
                        onTap: () => _addPhotos(rawPics),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Stack(children: [
                            Image.asset(getGenderPlaceholder(gender), width: bigW, height: bigH, fit: BoxFit.cover),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 12,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                  decoration:
                                      BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                                  child: const Text('Add Profile Photo',
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Js.red)),
                                ),
                              ),
                            ),
                          ]),
                        ),
                      ),
                    const SizedBox(width: gap),
                    Column(children: [
                      for (var i = 0; i < side.length; i++) ...[
                        if (i > 0) const SizedBox(height: gap),
                        side[i](small, small),
                      ],
                    ]),
                  ],
                ),
                for (var r = 0; r < rest.length; r += 3)
                  Padding(
                    padding: const EdgeInsets.only(top: gap),
                    child: Row(children: [
                      for (var i = r; i < r + 3 && i < rest.length; i++) ...[
                        if (i > r) const SizedBox(width: gap),
                        rest[i](third, third),
                      ],
                    ]),
                  ),
              ],
            );
          }),
          if (updated != null) ...[
            const SizedBox(height: 12),
            Text('Last updated on - $updated', style: const TextStyle(fontSize: 13.5, color: Color(0xFF3F434C))),
          ],
          const SizedBox(height: 8),
          _rule,
          InkWell(
            onTap: _pickPhotoPrivacy,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline, size: 22, color: _ink),
                  const SizedBox(width: 14),
                  const Text('Photo privacy', style: _rowStyle),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(privacy,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, color: _grey)),
                  ),
                  const Icon(Icons.chevron_right, color: _grey),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- page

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

    final basic = _part('basic');
    final misc = _part('miscellaneous');

    final profileId = misc['heartsId'] != null ? 'ABH-${misc['heartsId']}' : '';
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
      backgroundColor: _pageBg,
      appBar: AppBar(
        backgroundColor: _pageBg,
        surfaceTintColor: _pageBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: _back,
          icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: _ink),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: _side),
            child: OutlinedButton.icon(
              onPressed: clientId.isEmpty
                  ? null
                  : () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => ProfileScreen(id: clientId, ownPreview: true))),
              style: OutlinedButton.styleFrom(
                foregroundColor: _ink,
                backgroundColor: Colors.white,
                side: const BorderSide(color: _ink, width: 1.3),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.visibility, size: 20),
              label: const Text('Preview', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
            ),
          ),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(_v(basic['name']) ?? 'My Profile', profileId),
                  _photosCard(profilePics, clientId, gender),
                  GoldBadgeBanner(
                    margin: const EdgeInsets.fromLTRB(_side, 0, _side, 14),
                    onChanged: () => _loadProfile(silent: true),
                  ),
                  _aboutCard(),
                  _basicCard(),
                  _careerCard(),
                  _educationCard(),
                  _familyCard(),
                  _contactCard(),
                  _vibesCard(),
                  _horoscopeCard(),
                  _horoscopeBanner(),
                  const Padding(padding: EdgeInsets.fromLTRB(_side, 0, _side, 14), child: PromptsCard()),
                  _assetsCard(),
                  _lifestyleCard(),
                  _biodataCard(),
                  _completionFooter(percent, firstEmpty, profilePics.isEmpty),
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

/// Dashed line with a circle, the left side of the family timeline.
class _TimelinePainter extends CustomPainter {
  final bool last;
  const _TimelinePainter({required this.last});

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    const cy = 30.0;
    final dash = Paint()
      ..color = const Color(0xFFB9BCC4)
      ..strokeWidth = 1.2;
    final end = last ? cy : size.height;
    for (var y = 0.0; y < end; y += 7) {
      canvas.drawLine(Offset(x, y), Offset(x, (y + 4).clamp(0, end)), dash);
    }
    canvas.drawCircle(Offset(x, cy), 7, Paint()..color = Colors.white);
    canvas.drawCircle(
        Offset(x, cy),
        7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = const Color(0xFF3A3D45));
  }

  @override
  bool shouldRepaint(_TimelinePainter old) => old.last != last;
}

/// A glowing zodiac wheel for the horoscope banner (drawn, no image).
class _ZodiacPainter extends CustomPainter {
  const _ZodiacPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [const Color(0xFFFFB347).withValues(alpha: 0.55), Colors.transparent])
              .createShader(Rect.fromCircle(center: c, radius: r)));
    final ring = r * 0.82;
    final rect = Rect.fromCircle(center: c, radius: ring);
    const step = 3.14159265 * 2 / 12;
    for (var i = 0; i < 12; i++) {
      canvas.drawArc(
          rect, i * step, step, true, Paint()..color = i.isEven ? const Color(0xFFF4A21C) : const Color(0xFFF9C846));
    }
    final line = Paint()
      ..color = const Color(0xFF7A3E0C)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 12; i++) {
      final a = i * step;
      canvas.drawLine(c + Offset.fromDirection(a, ring * 0.45), c + Offset.fromDirection(a, ring), line);
    }
    canvas.drawCircle(c, ring, line..strokeWidth = 1.6);
    canvas.drawCircle(c, ring * 0.45, Paint()..color = const Color(0xFFFFD54F));
    canvas.drawCircle(c, ring * 0.45, line..strokeWidth = 1.2);
    for (var i = 0; i < 12; i++) {
      canvas.drawCircle(
          c + Offset.fromDirection(i * step + step / 2, ring * 0.72), 2.2, Paint()..color = const Color(0xFF7A3E0C));
    }
    final star = Path();
    for (var i = 0; i < 12; i++) {
      final rr = i.isEven ? ring * 0.36 : ring * 0.18;
      final p = c + Offset.fromDirection(i * 3.14159265 / 6 - 3.14159265 / 2, rr);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    canvas.drawPath(star, Paint()..color = const Color(0xFFE07B12));
    canvas.drawCircle(c, ring * 0.1, Paint()..color = const Color(0xFFFFF3C4));
    final dashes = Paint()
      ..color = const Color(0xFF2B1A0E)
      ..strokeWidth = 1.4;
    for (var i = 0; i < 48; i++) {
      final a = i * 3.14159265 * 2 / 48;
      canvas.drawLine(c + Offset.fromDirection(a, ring + 4), c + Offset.fromDirection(a + 0.05, ring + 4), dashes);
    }
  }

  @override
  bool shouldRepaint(_ZodiacPainter old) => false;
}
