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

class FamilyDetailsScreen extends StatefulWidget {
  const FamilyDetailsScreen({super.key});

  @override
  State<FamilyDetailsScreen> createState() => _FamilyDetailsScreenState();
}

class _FamilyDetailsScreenState extends State<FamilyDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final AuthService _authService = AuthService();
  final ApiClient _apiClient = ApiClient();
  final TextEditingController _gothraController = TextEditingController();

  String? _selectedFamilyStatus; // Value from lookup
  String? _selectedFamilyType; // Value from lookup
  String? _selectedFamilyValues; // Value from lookup
  String? _selectedFamilyIncome; // Value from lookup
  String? _selectedFatherOccupation; // Value from lookup
  String? _selectedMotherOccupation; // Value from lookup
  int _brothers = 0; // None = 0
  int _sisters = 0; // None = 0
  int _marriedBrothers = 0; // None = 0
  int _marriedSisters = 0; // None = 0
  String? _livingWithParents; // Value from lookup, default 'Y'
  String? _selectedFamilyBaseLocation; // Country value
  String? _selectedFamilyBaseLocationLabel; // Country label

  bool _isLoading = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _livingWithParents = 'Y'; // Default as per webapp
    _checkScreenName();
    _loadLookupData();
  }

  @override
  void dispose() {
    _gothraController.dispose();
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
          screenName != 'familydetails') {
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
      final lookupProvider =
          Provider.of<LookupProvider>(context, listen: false);

      // Get family income value - convert to number
      num? familyIncomeValue;
      if (_selectedFamilyIncome != null) {
        try {
          final incomeOption = lookupProvider.incomeOptions.firstWhere(
            (i) => i.value?.toString() == _selectedFamilyIncome,
          );
          if (incomeOption.value != null) {
            familyIncomeValue = incomeOption.value is num
                ? incomeOption.value as num
                : (incomeOption.value is String
                    ? num.tryParse(incomeOption.value.toString())
                    : null);
          }
        } catch (e) {
          // Income option not found, try parsing directly
          familyIncomeValue = num.tryParse(_selectedFamilyIncome!);
        }
      }

      // Prepare payload (match webapp exactly - PATCH /family)
      final payload = <String, dynamic>{
        if (_selectedFamilyStatus != null)
          'familyStatus': _selectedFamilyStatus,
        if (_selectedFamilyType != null) 'familyType': _selectedFamilyType,
        if (_selectedFamilyValues != null)
          'familyValues': _selectedFamilyValues,
        if (familyIncomeValue != null) 'familyIncome': familyIncomeValue,
        if (_selectedFatherOccupation != null)
          'fatherOccupation': _selectedFatherOccupation,
        if (_selectedMotherOccupation != null)
          'motherOccupation': _selectedMotherOccupation,
        'brothers': _brothers, // None = 0
        'sisters': _sisters, // None = 0
        'marriedBrothers': _marriedBrothers, // None = 0
        'marriedSisters': _marriedSisters, // None = 0
        if (_livingWithParents != null) 'livingWithParents': _livingWithParents,
        if (_gothraController.text.trim().isNotEmpty)
          'gothra': _gothraController.text.trim(),
        if (_selectedFamilyBaseLocation != null)
          'familyBasedOutOf': _selectedFamilyBaseLocation,
      };

      // Call PATCH /family (like webapp)
      final response = await _apiClient.patch<Map<String, dynamic>>(
        '/family',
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
                  'Family details updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }

        // Update last active screen (like webapp)
        await _authService.updateLastActiveScreen('partnerpreferences');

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

            final route = routeMap[screenName] ?? '/partner-preference';
            context.go(route);
          } else if (mounted) {
            // Default to partner preferences
            context.go('/partner-preference');
          }
        } catch (e) {
          // If getUser fails, navigate to partner preferences
          if (mounted) {
            context.go('/partner-preference');
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message']?.toString() ??
                  'Failed to update family details'),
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
                : 'Failed to update family details'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _buildCountSelector({
    required String label,
    required int value,
    required Function(int) onChanged,
    int max = 4,
  }) {
    Widget roundButton(IconData icon, VoidCallback? onTap) {
      final enabled = onTap != null;
      return Material(
        color: enabled ? Js.redSoft : Js.greyBg,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 18, color: enabled ? Js.red : const Color(0xFFB8BDC6)),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OLabel(label),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFD7DBE2), width: 1.2),
          ),
          child: Row(
            children: [
              roundButton(Icons.remove, value > 0 ? () => onChanged(value - 1) : null),
              Expanded(
                child: Text(
                  '$value',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Js.ink),
                ),
              ),
              roundButton(Icons.add, value < max ? () => onChanged(value + 1) : null),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final lookupProvider = Provider.of<LookupProvider>(context);

    return OnboardingFrame(
      step: 5,
      formKey: _formKey,
      loading: _isLoading,
      title: 'Family details',
      subtitle: 'Provide additional information about your family.',
      onBack: () => context.go('/srcm-details'),
      busy: _isSubmitting,
      onNext: _handleSubmit,
      children: [
        OSection(title: 'Family background', children: [
          SearchableDropdown(
            label: 'Family Status',
            value: _selectedFamilyStatus,
            options: lookupProvider.familyStatusOptions,
            hint: 'Select family status',
            onChanged: (value) {
              setState(() => _selectedFamilyStatus = value);
            },
          ),
          oGap,
          SearchableDropdown(
            label: 'Family Type',
            value: _selectedFamilyType,
            options: lookupProvider.familyTypeOptions,
            hint: 'Select family type',
            onChanged: (value) {
              setState(() => _selectedFamilyType = value);
            },
          ),
          oGap,
          SearchableDropdown(
            label: 'Family Values',
            value: _selectedFamilyValues,
            options: lookupProvider.familyValuesOptions,
            hint: 'Select family values',
            onChanged: (value) {
              setState(() => _selectedFamilyValues = value);
            },
          ),
          oGap,
          SearchableDropdown(
            label: 'Family Income',
            value: _selectedFamilyIncome,
            options: lookupProvider.incomeOptions,
            hint: 'Select family income',
            onChanged: (value) {
              setState(() => _selectedFamilyIncome = value);
            },
          ),
        ]),
        oGap,
        OSection(title: 'Family members', children: [
          SearchableDropdown(
            label: 'Father\'s Occupation',
            value: _selectedFatherOccupation,
            options: lookupProvider.fathersOccupationOptions,
            hint: 'Select father\'s occupation',
            onChanged: (value) {
              setState(() => _selectedFatherOccupation = value);
            },
          ),
          oGap,
          SearchableDropdown(
            label: 'Mother\'s Occupation',
            value: _selectedMotherOccupation,
            options: lookupProvider.mothersOccupationOptions,
            hint: 'Select mother\'s occupation',
            onChanged: (value) {
              setState(() => _selectedMotherOccupation = value);
            },
          ),
          oGap,
          // Brothers, and married brothers (only shown if brothers > 0)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildCountSelector(
                  label: 'Brothers',
                  value: _brothers,
                  onChanged: (count) {
                    setState(() {
                      _brothers = count;
                      // Ensure married brothers doesn't exceed brothers
                      if (_marriedBrothers > count) {
                        _marriedBrothers = count;
                      }
                    });
                  },
                  max: 4,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _brothers > 0
                    ? _buildCountSelector(
                        label: 'Married Brothers',
                        value: _marriedBrothers,
                        onChanged: (count) {
                          setState(() => _marriedBrothers = count);
                        },
                        max: _brothers,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
          oGap,
          // Sisters, and married sisters (only shown if sisters > 0)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildCountSelector(
                  label: 'Sisters',
                  value: _sisters,
                  onChanged: (count) {
                    setState(() {
                      _sisters = count;
                      // Ensure married sisters doesn't exceed sisters
                      if (_marriedSisters > count) {
                        _marriedSisters = count;
                      }
                    });
                  },
                  max: 4,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _sisters > 0
                    ? _buildCountSelector(
                        label: 'Married Sisters',
                        value: _marriedSisters,
                        onChanged: (count) {
                          setState(() => _marriedSisters = count);
                        },
                        max: _sisters,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
          oGap,
          SearchableDropdown(
            label: 'Living with parents',
            value: _livingWithParents,
            options: lookupProvider.livingWithParentsOptions,
            hint: 'Select option',
            onChanged: (value) {
              setState(() => _livingWithParents = value);
            },
          ),
        ]),
        oGap,
        OSection(title: 'Additional details', children: [
          const OLabel('Gothra'),
          TextFormField(
            controller: _gothraController,
            decoration: const InputDecoration(hintText: 'Enter gothra'),
            style: const TextStyle(fontSize: 16, color: Js.ink),
          ),
          oGap,
          SearchableDropdown(
            label: 'My family based out of',
            value: _selectedFamilyBaseLocation,
            options: lookupProvider.countries,
            hint: 'Select country',
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _selectedFamilyBaseLocation = value;
                });
              } else {
                setState(() {
                  _selectedFamilyBaseLocation = null;
                });
              }
            },
          ),
        ]),
      ],
    );
  }
}
