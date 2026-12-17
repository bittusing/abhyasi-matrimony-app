import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/lookup_provider.dart';
import '../../services/auth_service.dart';
import '../../services/api_client.dart';
import '../../theme/colors.dart';
import '../../models/profile_models.dart';
import '../../widgets/common/searchable_dropdown.dart';
import 'onboarding_ui.dart';

class CareerDetailsScreen extends StatefulWidget {
  const CareerDetailsScreen({super.key});

  @override
  State<CareerDetailsScreen> createState() => _CareerDetailsScreenState();
}

class _CareerDetailsScreenState extends State<CareerDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final AuthService _authService = AuthService();
  final ApiClient _apiClient = ApiClient();
  final TextEditingController _otherDegreeController = TextEditingController();

  String? _selectedQualification; // Value from lookup
  String? _selectedEmployedIn; // Value from lookup, default 'pvtSct'
  String? _selectedOccupation; // Value from lookup
  String? _selectedIncome; // Value from lookup

  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _lookupDataLoaded = false;

  @override
  void initState() {
    super.initState();
    _selectedEmployedIn = 'pvtSct'; // Default as per webapp
    _checkScreenName();
    _loadLookupData();
  }

  @override
  void dispose() {
    _otherDegreeController.dispose();
    super.dispose();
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
          screenName != 'careerdetails') {
        _navigateToScreen(screenName);
      }
    } catch (e) {
      // Handle error silently
    }
  }

  void _navigateToScreen(String screenName) {
    final routeMap = {
      'personaldetails': '/personal-details',
      'socialdetails': '/social-details',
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

      setState(() => _lookupDataLoaded = true);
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
      final lookupProvider =
          Provider.of<LookupProvider>(context, listen: false);

      // Get income value - convert to number
      num? incomeValue;
      if (_selectedIncome != null) {
        try {
          final incomeOption = lookupProvider.incomeOptions.firstWhere(
            (i) => i.value?.toString() == _selectedIncome,
          );
          if (incomeOption.value != null) {
            incomeValue = incomeOption.value is num
                ? incomeOption.value as num
                : (incomeOption.value is String
                    ? num.tryParse(incomeOption.value.toString())
                    : null);
          }
        } catch (e) {
          // Income option not found, try parsing directly
          incomeValue = num.tryParse(_selectedIncome!);
        }
      }

      // Prepare payload (match webapp exactly - PATCH /personalDetails)
      final payload = <String, dynamic>{
        if (_selectedEmployedIn != null) 'employed_in': _selectedEmployedIn,
        if (_selectedOccupation != null) 'occupation': _selectedOccupation,
        if (incomeValue != null) 'income': incomeValue,
      };

      // Always include education if qualification exists (like webapp)
      if (_selectedQualification != null) {
        payload['education'] = {
          'qualification': _selectedQualification,
          if (_otherDegreeController.text.isNotEmpty)
            'otherUGDegree': _otherDegreeController.text,
        };
      }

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
                  'Career details updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }

        // Update last active screen (like webapp)
        await _authService.updateLastActiveScreen('socialdetails');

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

            final route = routeMap[screenName] ?? '/social-details';
            context.go(route);
          } else if (mounted) {
            // Default to social details
            context.go('/social-details');
          }
        } catch (e) {
          // If getUser fails, navigate to social details
          if (mounted) {
            context.go('/social-details');
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message']?.toString() ??
                  'Failed to update career details'),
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
                : 'Failed to update career details'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lookupProvider = Provider.of<LookupProvider>(context);

    return OnboardingFrame(
      step: 2,
      formKey: _formKey,
      loading: _isLoading,
      title: 'Fill in your Career Details',
      subtitle:
          'Provide additional information like your education, profession and income.',
      onBack: () => context.go('/personal-details'),
      busy: _isSubmitting,
      onNext: _handleSubmit,
      children: [
        OSection(title: 'Education', children: [
          SearchableDropdown(
            label: 'Highest Qualification',
            value: _selectedQualification,
            options: lookupProvider.highestEducation,
            hint: 'Select education',
            onChanged: (value) {
              setState(() => _selectedQualification = value);
            },
          ),
          // Other UG Degree - only show when qualification is selected
          if (_selectedQualification != null) ...[
            oGap,
            const OLabel('Other UG Degree'),
            TextFormField(
              controller: _otherDegreeController,
              decoration: const InputDecoration(hintText: 'Enter degree name'),
            ),
          ],
        ]),
        oGap,
        OSection(title: 'Work Experience', children: [
          SearchableDropdown(
            label: 'Employed In',
            value: _selectedEmployedIn,
            options: lookupProvider.employedInOptions,
            hint: 'Select Employed In',
            onChanged: (value) {
              setState(() => _selectedEmployedIn = value);
            },
          ),
          oGap,
          SearchableDropdown(
            label: 'Occupation',
            value: _selectedOccupation,
            options: lookupProvider.occupations,
            hint: 'Select occupation',
            onChanged: (value) {
              setState(() => _selectedOccupation = value);
            },
          ),
          oGap,
          SearchableDropdown(
            label: 'Income',
            value: _selectedIncome,
            options: lookupProvider.incomeOptions,
            hint: 'Select income',
            onChanged: (value) {
              setState(() => _selectedIncome = value);
            },
          ),
        ]),
      ],
    );
  }
}
