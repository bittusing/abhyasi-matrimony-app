import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../services/profile_service.dart';
import '../../providers/lookup_provider.dart';
import '../../theme/colors.dart';
import '../../theme/js.dart';
import '../../member/widgets/js_form.dart';
import '../../models/profile_models.dart';

class EditAboutPage extends StatefulWidget {
  const EditAboutPage({super.key});

  @override
  State<EditAboutPage> createState() => _EditAboutPageState();
}

class _EditAboutPageState extends State<EditAboutPage> {
  final ProfileService _profileService = ProfileService();
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  Map<String, dynamic>? _profileData;
  String? _error;

  String? _managedBy;
  String? _disability;
  String? _bodyType;
  String? _thalassemia;
  String? _hivPositive;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final lookupProvider =
          Provider.of<LookupProvider>(context, listen: false);
      await lookupProvider.loadLookupData();

      final response = await _profileService.getUserProfileData();
      if (response['status'] == 'success' && response['data'] != null) {
        final data = response['data'] as Map<String, dynamic>;
        final about = data['about'] as Map<String, dynamic>? ?? {};

        setState(() {
          _profileData = data;
          _descriptionController.text = about['description']?.toString() ??
              about['aboutYourself']?.toString() ??
              '';
          _managedBy = about['managedBy']?.toString();
          _disability = about['disability']?.toString();
          _bodyType = about['bodyType']?.toString();
          _thalassemia = about['thalassemia']?.toString();
          _hivPositive = about['hivPositive']?.toString();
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
        'section': 'about',
      };

      if (_descriptionController.text.isNotEmpty) {
        payload['description'] = _descriptionController.text;
      }
      if (_managedBy != null && _managedBy!.isNotEmpty) {
        payload['managedBy'] = _managedBy;
      }
      if (_disability != null && _disability!.isNotEmpty) {
        payload['disability'] = _disability;
      }
      if (_bodyType != null && _bodyType!.isNotEmpty) {
        payload['bodyType'] = _bodyType;
      }
      if (_thalassemia != null && _thalassemia!.isNotEmpty) {
        payload['thalassemia'] = _thalassemia;
      }
      if (_hivPositive != null && _hivPositive!.isNotEmpty) {
        payload['hivPositive'] = _hivPositive;
      }

      final response = await _profileService.updateProfileSection(payload);

      if (response['status'] == 'success' || response['code'] == 'CH200') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profile updated successfully!'),
              backgroundColor: Colors.green,
            ),
          );
          context.go('/my-profile');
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

    // Get lookup options
    final managedByOptions =
        (lookupProvider.lookupData['managedBy'] as List<dynamic>?)
                ?.cast<LookupOption>() ??
            <LookupOption>[];
    final disabilityOptions =
        (lookupProvider.lookupData['disability'] as List<dynamic>?)
                ?.cast<LookupOption>() ??
            <LookupOption>[];
    final bodyTypeOptions =
        (lookupProvider.lookupData['bodyType'] as List<dynamic>?)
                ?.cast<LookupOption>() ??
            <LookupOption>[];
    final thalassemiaOptions =
        (lookupProvider.lookupData['thalassemia'] as List<dynamic>?)
                ?.cast<LookupOption>() ??
            <LookupOption>[];
    final hivPositiveOptions = <LookupOption>[
      LookupOption(label: 'Yes', value: 'Y'),
      LookupOption(label: 'No', value: 'N'),
    ];

    if (!_isLoading && (_error != null || _profileData == null)) {
      return JsEditFrame(
        title: 'About Me',
        children: [
          const SizedBox(height: 80),
          Text(_error ?? 'Failed to load profile',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.error)),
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

    const maxCharacters = 500;

    return JsEditFrame(
      title: 'About Me',
      formKey: _formKey,
      loading: _isLoading,
      saving: _isSubmitting,
      onSave: _handleSubmit,
      children: [
        JsTextField(
          controller: _descriptionController,
          label: 'Tell us About YourSelf',
          hint: 'Tell us about yourself...',
          maxLines: 8,
          maxLength: maxCharacters,
          onChanged: (_) => setState(() {}),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Profile Managed By',
          value: _managedBy,
          options: managedByOptions,
          hint: 'Select Profile Managed By',
          onChanged: (value) => setState(() => _managedBy = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Disability',
          value: _disability,
          options: disabilityOptions,
          hint: 'Select Disability',
          onChanged: (value) => setState(() => _disability = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Body Type',
          value: _bodyType,
          options: bodyTypeOptions,
          hint: 'Select Body Type',
          onChanged: (value) => setState(() => _bodyType = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Thalassemia',
          value: _thalassemia,
          options: thalassemiaOptions,
          hint: 'Select Thalassemia',
          onChanged: (value) => setState(() => _thalassemia = value),
        ),
        jsFieldGap,
        JsRadioRow(
          label: 'HIV Positive',
          value: _hivPositive,
          options: hivPositiveOptions,
          onChanged: (value) => setState(() => _hivPositive = value),
        ),
      ],
    );
  }
}
