import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/lookup_provider.dart';
import '../../services/auth_service.dart';
import '../../services/api_client.dart';
import '../../theme/colors.dart';
import '../../models/profile_models.dart';
import '../../widgets/common/searchable_dropdown.dart';
import '../../theme/js.dart';
import 'onboarding_ui.dart';

class SocialDetailsScreen extends StatefulWidget {
  const SocialDetailsScreen({super.key});

  @override
  State<SocialDetailsScreen> createState() => _SocialDetailsScreenState();
}

class _SocialDetailsScreenState extends State<SocialDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final AuthService _authService = AuthService();
  final ApiClient _apiClient = ApiClient();

  String? _selectedMaritalStatus; // Label like "Never married"
  String? _selectedMotherTongue; // Value from lookup
  String? _selectedReligion; // Label like "Hindu"
  String? _selectedCaste; // Value from lookup
  bool _castNoBar = false;
  String? _selectedHoroscope; // Value from lookup
  String? _selectedManglik; // Value from lookup

  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _lookupDataLoaded = false;

  @override
  void initState() {
    super.initState();
    // No defaults - user must select
    _checkScreenName();
    _loadLookupData();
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
          screenName != 'socialdetails') {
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
      'srcmdetails': '/srcm-details',
      'familydetails': '/family-details',
      'partnerpreferences': '/partner-preference',
      'aboutyou': '/about-you',
      'underverification': '/verification-pending',
      'dashboard': '/',
    };
    final route = routeMap[screenName];
    if (route != null && mounted) {
      context.go(route);
    }
  }

  Future<void> _loadLookupData() async {
    setState(() => _isLoading = true);
    try {
      final lookupProvider =
          Provider.of<LookupProvider>(context, listen: false);
      await lookupProvider.loadLookupData();

      // Also call validateToken API (like webapp)
      try {
        await _authService.validateToken();
      } catch (e) {
        // Silently fail
      }

      // Lookup data loaded
    } catch (e) {
      // Handle error
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      // Convert marital status to value (like webapp)
      String? maritalStatusValue;
      if (_selectedMaritalStatus != null) {
        if (_selectedMaritalStatus == 'Never married') {
          maritalStatusValue = 'nvm';
        } else {
          maritalStatusValue = _selectedMaritalStatus!.toLowerCase();
        }
      }

      // Convert religion to value (first 3 chars, like webapp)
      String? religionValue;
      if (_selectedReligion != null) {
        religionValue = _selectedReligion!.toLowerCase().substring(0, 3);
      }

      // Prepare payload (match webapp exactly - PATCH /personalDetails)
      final payload = <String, dynamic>{
        if (maritalStatusValue != null) 'maritalStatus': maritalStatusValue,
        if (_selectedMotherTongue != null)
          'motherTongue': _selectedMotherTongue,
        if (religionValue != null) 'religion': religionValue,
        if (!_castNoBar && _selectedCaste != null) 'cast': _selectedCaste,
        'castNoBar': _castNoBar,
        if (_selectedHoroscope != null) 'horoscope': _selectedHoroscope,
        if (_selectedManglik != null) 'manglik': _selectedManglik,
      };

      // Call PATCH /personalDetails (like webapp)
      final response = await _apiClient.patch<Map<String, dynamic>>(
        '/personalDetails',
        body: payload,
      );

      // Check response
      final status = response['status']?.toString() ?? '';
      final code = response['code']?.toString() ?? '';

      if (status == 'success' || code == 'CH200') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message']?.toString() ??
                  'Social details updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }

        // Update last active screen (like webapp)
        await _authService.updateLastActiveScreen('srcmdetails');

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

            final route = routeMap[screenName] ?? '/srcm-details';
            context.go(route);
          } else if (mounted) {
            // Default to srcm details
            context.go('/srcm-details');
          }
        } catch (e) {
          // If getUser fails, navigate to srcm details
          if (mounted) {
            context.go('/srcm-details');
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message']?.toString() ??
                  'Failed to update social details'),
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
                : 'Failed to update social details'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _buildToggleGroup({
    required String label,
    required String? value,
    required List<String> options,
    required Function(String) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OLabel(label),
        OChoice(
          options: options,
          value: value,
          onChanged: (v) => onChanged(v),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final lookupProvider = Provider.of<LookupProvider>(context);

    // Get marital status options
    final maritalOptions =
        lookupProvider.maritalStatuses.map((m) => m.label).toList();

    // Get religion options
    final religionOptions =
        lookupProvider.religions.map((r) => r.label).toList();

    // Get caste options (webapp filters by religion on backend)
    final casteOptions = lookupProvider.castes;

    return OnboardingFrame(
      step: 3,
      formKey: _formKey,
      loading: _isLoading,
      title: 'Fill in your Social Details',
      subtitle:
          'Provide additional information like your marital status, religion, mother tongue and more.',
      onBack: () => context.go('/career-details'),
      busy: _isSubmitting,
      onNext: _handleSubmit,
      children: [
        OSection(title: 'Social details', children: [
          // Marital Status
          _buildToggleGroup(
            label: 'Marital Status',
            value: _selectedMaritalStatus,
            options: maritalOptions.isNotEmpty
                ? maritalOptions
                : [
                    'Never married',
                    'Divorced',
                    'Widowed',
                    'Annulled',
                    'Pending divorce'
                  ],
            onChanged: (value) {
              setState(() => _selectedMaritalStatus = value);
            },
          ),
          oGap,
          // Mother Tongue
          SearchableDropdown(
            label: 'Mother Tongue',
            value: _selectedMotherTongue,
            options: lookupProvider.motherTongues,
            hint: 'Select mother tongue',
            onChanged: (value) {
              setState(() => _selectedMotherTongue = value);
            },
          ),
          oGap,
          // Religion
          _buildToggleGroup(
            label: 'Religion',
            value: _selectedReligion,
            options: religionOptions.isNotEmpty
                ? religionOptions
                : [
                    'Hindu',
                    'Muslim',
                    'Christian',
                    'Sikh',
                    'Buddhist',
                    'Jain',
                    'Parsi',
                    'Others'
                  ],
            onChanged: (value) {
              setState(() {
                _selectedReligion = value;
                // Clear caste when religion changes
                _selectedCaste = null;
              });
            },
          ),
          oGap,
          // Cast No Bar checkbox
          Row(
            children: [
              Checkbox(
                value: _castNoBar,
                onChanged: (val) {
                  setState(() {
                    _castNoBar = val ?? false;
                    if (_castNoBar) {
                      _selectedCaste = null;
                    }
                  });
                },
              ),
              const Expanded(
                child: Text(
                  'I am open to marry people of any caste',
                  style: TextStyle(fontSize: 15, color: Js.ink),
                ),
              ),
            ],
          ),
          // Caste (only show if castNoBar is false)
          if (!_castNoBar) ...[
            oGap,
            SearchableDropdown(
              label: 'Caste',
              value: _selectedCaste,
              options: casteOptions,
              hint: 'Select caste',
              onChanged: (value) {
                setState(() => _selectedCaste = value);
              },
            ),
          ],
        ]),
        oGap,
        OSection(title: 'Horoscope', children: [
          SearchableDropdown(
            label: 'Horoscope',
            value: _selectedHoroscope,
            options: lookupProvider.horoscopes,
            hint: 'Select horoscope',
            onChanged: (value) {
              setState(() => _selectedHoroscope = value);
            },
          ),
          oGap,
          SearchableDropdown(
            label: 'Manglik',
            value: _selectedManglik,
            options: lookupProvider.manglik,
            hint: 'Select manglik',
            onChanged: (value) {
              setState(() => _selectedManglik = value);
            },
          ),
        ]),
      ],
    );
  }
}
