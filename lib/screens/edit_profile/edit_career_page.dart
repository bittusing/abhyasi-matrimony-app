import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../services/profile_service.dart';
import '../../providers/lookup_provider.dart';
import '../../theme/colors.dart';
import '../../theme/js.dart';
import '../../member/widgets/js_form.dart';
import '../../models/profile_models.dart';

class EditCareerPage extends StatefulWidget {
  const EditCareerPage({super.key});

  @override
  State<EditCareerPage> createState() => _EditCareerPageState();
}

class _EditCareerPageState extends State<EditCareerPage> {
  final ProfileService _profileService = ProfileService();
  final _formKey = GlobalKey<FormState>();
  final _aboutMyCareerController = TextEditingController();
  final _organisationNameController = TextEditingController();
  final _linkedInController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  Map<String, dynamic>? _profileData;
  String? _error;

  String? _employedIn;
  String? _occupation;
  String? _interestedInSettlingAbroad;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _aboutMyCareerController.dispose();
    _organisationNameController.dispose();
    _linkedInController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final lookupProvider = Provider.of<LookupProvider>(context, listen: false);
      await lookupProvider.loadLookupData();

      final response = await _profileService.getUserProfileData();
      if (response['status'] == 'success' && response['data'] != null) {
        final data = response['data'] as Map<String, dynamic>;
        final career = data['career'] as Map<String, dynamic>? ?? {};

        setState(() {
          _profileData = data;
          _aboutMyCareerController.text =
              career['aboutMyCareer']?.toString() ?? career['aboutCareer']?.toString() ?? '';
          _employedIn = career['employed_in']?.toString();
          _occupation = career['occupation']?.toString();
          _organisationNameController.text = career['organisationName']?.toString() ?? '';
          _interestedInSettlingAbroad = career['interestedInSettlingAbroad']?.toString();
          _linkedInController.text = career['linkedInUrl']?.toString() ?? '';
        });
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final payload = <String, dynamic>{
        'section': 'career',
      };

      if (_aboutMyCareerController.text.isNotEmpty) {
        payload['aboutMyCareer'] = _aboutMyCareerController.text;
      }
      if (_employedIn != null && _employedIn!.isNotEmpty) {
        payload['employed_in'] = _employedIn;
      }
      if (_occupation != null && _occupation!.isNotEmpty) {
        payload['occupation'] = _occupation;
      }
      if (_organisationNameController.text.isNotEmpty) {
        payload['organisationName'] = _organisationNameController.text;
      }
      if (_interestedInSettlingAbroad != null && _interestedInSettlingAbroad!.isNotEmpty) {
        payload['interestedInSettlingAbroad'] = _interestedInSettlingAbroad;
      }

      // Always sent, so that emptying the field removes the link.
      payload['linkedInUrl'] = _linkedInController.text.trim();

      final response = await _profileService.updateProfileSection(payload);

      if (response['status'] == 'success' || response['code'] == 'CH200') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profile updated successfully!'),
              backgroundColor: Colors.green,
            ),
          );
          context.canPop() ? context.pop() : context.go('/my-profile');
        }
      } else {
        throw Exception(response['message'] ?? 'Failed to update profile');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lookupProvider = Provider.of<LookupProvider>(context);

    final interestedInSettlingAbroadOptions = <LookupOption>[
      LookupOption(label: 'Yes', value: 'Y'),
      LookupOption(label: 'No', value: 'N'),
    ];

    if (!_isLoading && (_error != null || _profileData == null)) {
      return JsEditFrame(
        title: 'Career',
        children: [
          const SizedBox(height: 80),
          Text(_error ?? 'Failed to load profile',
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.error)),
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: _loadData,
              child: const Text('Retry', style: TextStyle(color: Js.red)),
            ),
          ),
        ],
      );
    }

    const maxCharacters = 125;

    return JsEditFrame(
      title: 'Career',
      formKey: _formKey,
      loading: _isLoading,
      saving: _isSubmitting,
      onSave: _handleSubmit,
      children: [
        JsTextField(
          controller: _aboutMyCareerController,
          label: 'About My Career',
          hint: 'Tell us about your career...',
          maxLines: 6,
          maxLength: maxCharacters,
          onChanged: (_) => setState(() {}),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Employed In',
          value: _employedIn,
          options: lookupProvider.employedInOptions,
          hint: 'Select Employed In',
          onChanged: (value) => setState(() => _employedIn = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Occupation',
          value: _occupation,
          options: lookupProvider.occupations,
          hint: 'Select Occupation',
          onChanged: (value) => setState(() => _occupation = value),
        ),
        jsFieldGap,
        JsTextField(
          controller: _organisationNameController,
          label: 'Organisation',
          hint: 'Enter organisation name',
          capitalization: TextCapitalization.words,
        ),
        jsFieldGap,
        JsTextField(
          controller: _linkedInController,
          label: 'LinkedIn URL',
          hint: 'linkedin.com/in/your-name',
          keyboardType: TextInputType.url,
          validator: (v) {
            final t = (v ?? '').trim().toLowerCase();
            if (t.isEmpty) return null;
            return t.contains('linkedin.com/') ? null : 'Please enter your LinkedIn profile link';
          },
        ),
        jsFieldGap,
        JsRadioRow(
          label: 'Interested In Settling Abroad',
          value: _interestedInSettlingAbroad,
          options: interestedInSettlingAbroadOptions,
          onChanged: (value) => setState(() => _interestedInSettlingAbroad = value),
        ),
      ],
    );
  }
}
