import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/lookup_provider.dart';
import '../../services/auth_service.dart';
import '../../services/profile_service.dart';
import '../../services/api_client.dart';
import '../../theme/colors.dart';
import '../../models/profile_models.dart';
import '../../widgets/common/searchable_dropdown.dart';
import '../../widgets/common/searchable_multi_select.dart';
import '../../theme/js.dart';
import 'onboarding_ui.dart';

class PartnerPreferenceScreen extends StatefulWidget {
  const PartnerPreferenceScreen({super.key});

  @override
  State<PartnerPreferenceScreen> createState() =>
      _PartnerPreferenceScreenState();
}

class _PartnerPreferenceScreenState extends State<PartnerPreferenceScreen> {
  final _formKey = GlobalKey<FormState>();
  final AuthService _authService = AuthService();
  final ProfileService _profileService = ProfileService();
  final ApiClient _apiClient = ApiClient();

  // Basic Preferences (ranges)
  String? _minAge; // Value from lookup
  String? _maxAge; // Value from lookup
  String? _minHeight; // Value from lookup
  String? _maxHeight; // Value from lookup
  String? _minIncome; // Value from lookup
  String? _maxIncome; // Value from lookup

  // Location & Background (multi-select)
  List<String> _selectedCountries = []; // Values from lookup
  List<String> _selectedResidentialStatuses = []; // Values from lookup
  List<String> _selectedOccupations = []; // Values from lookup
  List<String> _selectedMotherTongues = []; // Values from lookup

  // Religion & Family (multi-select)
  List<String> _selectedReligions = []; // Values from lookup
  List<String> _selectedMaritalStatuses = []; // Values from lookup
  List<String> _selectedCastes = []; // Values from lookup
  List<String> _selectedEducations = []; // Values from lookup

  // Horoscope (multi-select)
  List<String> _selectedHoroscopes = []; // Values from lookup
  List<String> _selectedManglik = []; // Values from lookup

  bool _isLoading = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _checkScreenName();
    _loadData();
  }

  Future<void> _checkScreenName() async {
    try {
      final userResponse = await _authService.getUser();
      final responseStatus = userResponse['status']?.toString() ?? '';
      final userData = userResponse['data'] as Map<String, dynamic>?;
      final screenName = userData?['screenName']
              ?.toString()
              .toLowerCase()
              .replaceAll(RegExp(r'\s+'), '') ??
          '';

      if (responseStatus == 'success' &&
          screenName.isNotEmpty &&
          screenName != 'partnerpreferences') {
        _navigateToScreen(screenName);
      }
    } catch (e) {
      // Handle error silently
    }
  }

  void _navigateToScreen(String screenName) {
    final routeMap = {
      'personaldetails': '/personal-details',
      'careerdetails': '/career-details',
      'socialdetails': '/social-details',
      'srcmdetails': '/srcm-details',
      'familydetails': '/family-details',
      'aboutyou': '/about-you',
      'underverification': '/verification-pending',
      'dashboard': '/',
    };
    final route = routeMap[screenName];
    if (route != null && mounted) {
      context.go(route);
    }
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final lookupProvider =
          Provider.of<LookupProvider>(context, listen: false);

      // Load lookup data (includes countries)
      await lookupProvider.loadLookupData();

      // Ensure countries are loaded - loadLookupData() calls fetchCountries() internally
      // Countries should be available via lookupProvider.countries

      // Load existing partner preferences (like webapp)
      try {
        final response = await _profileService.getPartnerPreferences();
        if (response['status'] == 'success' && response['data'] != null) {
          _hydrateForm(
              response['data'] as Map<String, dynamic>, lookupProvider);
        }
      } catch (e) {
        // Silently fail - user can set preferences fresh
      }

      // Also call validateToken API (like webapp)
      try {
        await _authService.validateToken();
      } catch (e) {
        // Silently fail
      }

      // Data loaded
    } catch (e) {
      // Handle error
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _hydrateForm(Map<String, dynamic> data, LookupProvider lookupProvider) {
    // Hydrate age range
    if (data['age'] != null && data['age'] is Map) {
      final age = data['age'] as Map<String, dynamic>;
      _minAge = age['min']?.toString();
      _maxAge = age['max']?.toString();
    }

    // Hydrate height range
    if (data['height'] != null && data['height'] is Map) {
      final height = data['height'] as Map<String, dynamic>;
      _minHeight = height['min']?.toString();
      _maxHeight = height['max']?.toString();
    }

    // Hydrate income range
    if (data['income'] != null && data['income'] is Map) {
      final income = data['income'] as Map<String, dynamic>;
      _minIncome = income['min']?.toString();
      _maxIncome = income['max']?.toString();
    }

    // Hydrate multi-select fields
    _selectedCountries =
        _normalizeMultiValue(data['countries'] ?? data['country']);
    _selectedResidentialStatuses =
        _normalizeMultiValue(data['residentialStatus']);
    _selectedOccupations = _normalizeMultiValue(data['occupation']);
    _selectedMotherTongues = _normalizeMultiValue(data['motherTongue']);
    _selectedReligions =
        _normalizeMultiValue(data['religions'] ?? data['religion']);
    _selectedMaritalStatuses =
        _normalizeMultiValue(data['maritalStatuses'] ?? data['maritalStatus']);
    _selectedCastes = _normalizeMultiValue(data['caste'] ?? data['casts']);
    _selectedEducations =
        _normalizeMultiValue(data['education'] ?? data['educations']);
    _selectedHoroscopes =
        _normalizeMultiValue(data['horoscope'] ?? data['horoscopes']);
    _selectedManglik = _normalizeMultiValue(data['manglik']);
  }

  List<String> _normalizeMultiValue(dynamic value) {
    if (value == null) return [];
    if (value is List) {
      return value
          .map((e) => e?.toString() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (value is String) {
      return value
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return [value.toString()];
  }

  Future<void> _handleSubmit() async {
    setState(() => _isSubmitting = true);

    try {
      // Build range payloads
      Map<String, dynamic>? ageRange;
      if (_minAge != null || _maxAge != null) {
        ageRange = {};
        if (_minAge != null) {
          final minValue = num.tryParse(_minAge!);
          if (minValue != null) ageRange['min'] = minValue;
        }
        if (_maxAge != null) {
          final maxValue = num.tryParse(_maxAge!);
          if (maxValue != null) ageRange['max'] = maxValue;
        }
      }

      Map<String, dynamic>? heightRange;
      if (_minHeight != null || _maxHeight != null) {
        heightRange = {};
        if (_minHeight != null) {
          final minValue = num.tryParse(_minHeight!);
          if (minValue != null) heightRange['min'] = minValue;
        }
        if (_maxHeight != null) {
          final maxValue = num.tryParse(_maxHeight!);
          if (maxValue != null) heightRange['max'] = maxValue;
        }
      }

      Map<String, dynamic>? incomeRange;
      if (_minIncome != null || _maxIncome != null) {
        incomeRange = {};
        if (_minIncome != null) {
          final minValue = num.tryParse(_minIncome!);
          if (minValue != null) incomeRange['min'] = minValue;
        }
        if (_maxIncome != null) {
          final maxValue = num.tryParse(_maxIncome!);
          if (maxValue != null) incomeRange['max'] = maxValue;
        }
      }

      // Prepare payload (match webapp exactly - PATCH /preference)
      // No fields are required - can submit empty payload
      final payload = <String, dynamic>{
        if (ageRange != null && ageRange.isNotEmpty) 'age': ageRange,
        if (heightRange != null && heightRange.isNotEmpty)
          'height': heightRange,
        if (incomeRange != null && incomeRange.isNotEmpty)
          'income': incomeRange,
        if (_selectedCountries.isNotEmpty) 'country': _selectedCountries,
        if (_selectedResidentialStatuses.isNotEmpty)
          'residentialStatus': _selectedResidentialStatuses,
        if (_selectedOccupations.isNotEmpty) 'occupation': _selectedOccupations,
        if (_selectedMotherTongues.isNotEmpty)
          'motherTongue': _selectedMotherTongues,
        if (_selectedReligions.isNotEmpty) 'religion': _selectedReligions,
        if (_selectedMaritalStatuses.isNotEmpty)
          'maritalStatus': _selectedMaritalStatuses,
        if (_selectedCastes.isNotEmpty) 'caste': _selectedCastes,
        if (_selectedEducations.isNotEmpty) 'education': _selectedEducations,
        if (_selectedHoroscopes.isNotEmpty) 'horoscope': _selectedHoroscopes,
        if (_selectedManglik.isNotEmpty) 'manglik': _selectedManglik,
      };

      // Call PATCH /preference (like webapp) - even if payload is empty
      final response = await _apiClient.patch<Map<String, dynamic>>(
        '/preference',
        body: payload.isEmpty ? {} : payload,
      );

      // Check response
      final status = response['status']?.toString() ?? '';
      final code = response['code']?.toString() ?? '';

      if (status == 'success' || code == 'CH200') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message']?.toString() ??
                  'Partner preferences updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }

        // Update last active screen (like webapp)
        await _authService.updateLastActiveScreen('aboutyou');

        // Get user data and navigate (like webapp)
        try {
          final userResponse = await _authService.getUser();
          final responseStatus = userResponse['status']?.toString() ?? '';
          final userData = userResponse['data'] as Map<String, dynamic>?;
          final screenName = userData?['screenName']
                  ?.toString()
                  .toLowerCase()
                  .replaceAll(RegExp(r'\s+'), '') ??
              '';

          if (responseStatus == 'success' && screenName.isNotEmpty && mounted) {
            final routeMap = {
              'personaldetails': '/personal-details',
              'careerdetails': '/career-details',
              'socialdetails': '/social-details',
              'srcmdetails': '/srcm-details',
              'familydetails': '/family-details',
              'partnerpreferences': '/partner-preference',
              'aboutyou': '/about-you',
              'underverification': '/verification-pending',
              'dashboard': '/',
            };

            final route = routeMap[screenName] ?? '/about-you';
            context.go(route);
          } else if (mounted) {
            // Default to about you
            context.go('/about-you');
          }
        } catch (e) {
          // If getUser fails, navigate to about you
          if (mounted) {
            context.go('/about-you');
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message']?.toString() ??
                  'Failed to update partner preferences'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        String errorMsg =
            e.toString().replaceAll(RegExp(r'^Exception:\s*'), '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg.isNotEmpty
                ? errorMsg
                : 'Failed to update partner preferences'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _buildRangeGroup({
    required String label,
    required String minLabel,
    required String maxLabel,
    required String? minValue,
    required String? maxValue,
    required List<LookupOption> options,
    required Function(String?) onMinChanged,
    required Function(String?) onMaxChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SearchableDropdown(
                label: minLabel,
                value: minValue,
                options: options,
                hint: 'Select',
                onChanged: onMinChanged,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SearchableDropdown(
                label: maxLabel,
                value: maxValue,
                options: options,
                hint: 'Select',
                onChanged: onMaxChanged,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCheckboxGroup({
    required String label,
    required List<String> selectedValues,
    required List<LookupOption> options,
    required Function(String) onToggle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OLabel(label),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: options.map((option) {
            final value = option.value?.toString() ?? '';
            return JsChip(
              option.label,
              selected: selectedValues.contains(value),
              onTap: () => onToggle(value),
            );
          }).toList(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final lookupProvider = Provider.of<LookupProvider>(context);

    return OnboardingFrame(
      step: 6,
      formKey: _formKey,
      loading: _isLoading,
      title: 'Partner Preferences',
      subtitle: 'Update your ideal partner criteria to find the perfect match.',
      onBack: () => context.go('/family-details'),
      busy: _isSubmitting,
      onNext: _handleSubmit,
      nextLabel: 'Save Preferences',
      aboveButton: Center(
        child: GestureDetector(
          onTap: () {
            context.go('/');
          },
          child: const Text('Skip for now', style: Js.link),
        ),
      ),
      children: [
        OSection(title: 'Basic Preferences', children: [
          _buildRangeGroup(
            label: 'Age',
            minLabel: 'Min Age',
            maxLabel: 'Max Age',
            minValue: _minAge,
            maxValue: _maxAge,
            options: lookupProvider.ageOptions,
            onMinChanged: (value) {
              setState(() => _minAge = value);
            },
            onMaxChanged: (value) {
              setState(() => _maxAge = value);
            },
          ),
          oGap,
          _buildRangeGroup(
            label: 'Height',
            minLabel: 'Min Height',
            maxLabel: 'Max Height',
            minValue: _minHeight,
            maxValue: _maxHeight,
            options: lookupProvider.heightOptions,
            onMinChanged: (value) {
              setState(() => _minHeight = value);
            },
            onMaxChanged: (value) {
              setState(() => _maxHeight = value);
            },
          ),
          oGap,
          _buildRangeGroup(
            label: 'Income',
            minLabel: 'Min Income',
            maxLabel: 'Max Income',
            minValue: _minIncome,
            maxValue: _maxIncome,
            options: lookupProvider.incomeOptions,
            onMinChanged: (value) {
              setState(() => _minIncome = value);
            },
            onMaxChanged: (value) {
              setState(() => _maxIncome = value);
            },
          ),
        ]),
        oGap,
        OSection(title: 'Location & Background', children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SearchableMultiSelect(
                  label: 'Country',
                  values: _selectedCountries,
                  options: lookupProvider.countries,
                  hint: 'Select country',
                  onChanged: (values) {
                    setState(() => _selectedCountries = values);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SearchableMultiSelect(
                  label: 'Residential Status',
                  values: _selectedResidentialStatuses,
                  options: lookupProvider.residentialStatuses,
                  hint: 'Select residential status',
                  onChanged: (values) {
                    setState(() => _selectedResidentialStatuses = values);
                  },
                ),
              ),
            ],
          ),
          oGap,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SearchableMultiSelect(
                  label: 'Occupation',
                  values: _selectedOccupations,
                  options: lookupProvider.occupations,
                  hint: 'Select occupation',
                  onChanged: (values) {
                    setState(() => _selectedOccupations = values);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SearchableMultiSelect(
                  label: 'Mother Tongue',
                  values: _selectedMotherTongues,
                  options: lookupProvider.motherTongues,
                  hint: 'Select mother tongue',
                  onChanged: (values) {
                    setState(() => _selectedMotherTongues = values);
                  },
                ),
              ),
            ],
          ),
        ]),
        oGap,
        OSection(title: 'Religion & Family', children: [
          _buildCheckboxGroup(
            label: 'Religion',
            selectedValues: _selectedReligions,
            options: lookupProvider.religions,
            onToggle: (value) {
              setState(() {
                if (_selectedReligions.contains(value)) {
                  _selectedReligions.remove(value);
                } else {
                  _selectedReligions.add(value);
                }
              });
            },
          ),
          oGap,
          _buildCheckboxGroup(
            label: 'Marital Status',
            selectedValues: _selectedMaritalStatuses,
            options: lookupProvider.maritalStatuses,
            onToggle: (value) {
              setState(() {
                if (_selectedMaritalStatuses.contains(value)) {
                  _selectedMaritalStatuses.remove(value);
                } else {
                  _selectedMaritalStatuses.add(value);
                }
              });
            },
          ),
          oGap,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SearchableMultiSelect(
                  label: 'Caste',
                  values: _selectedCastes,
                  options: lookupProvider.castes,
                  hint: 'Select caste',
                  onChanged: (values) {
                    setState(() => _selectedCastes = values);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SearchableMultiSelect(
                  label: 'Education',
                  values: _selectedEducations,
                  options: lookupProvider.highestEducation,
                  hint: 'Select education',
                  onChanged: (values) {
                    setState(() => _selectedEducations = values);
                  },
                ),
              ),
            ],
          ),
        ]),
        oGap,
        OSection(title: 'Horoscope', children: [
          SearchableMultiSelect(
            label: 'Horoscope',
            values: _selectedHoroscopes,
            options: lookupProvider.horoscopes,
            hint: 'Select horoscope',
            onChanged: (values) {
              setState(() => _selectedHoroscopes = values);
            },
          ),
          oGap,
          _buildCheckboxGroup(
            label: 'Manglik',
            selectedValues: _selectedManglik,
            options: lookupProvider.manglik,
            onToggle: (value) {
              setState(() {
                if (_selectedManglik.contains(value)) {
                  _selectedManglik.remove(value);
                } else {
                  _selectedManglik.add(value);
                }
              });
            },
          ),
        ]),
      ],
    );
  }
}
