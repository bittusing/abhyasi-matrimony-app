import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../services/profile_service.dart';
import '../../providers/lookup_provider.dart';
import '../../theme/colors.dart';
import '../../theme/js.dart';
import '../../member/widgets/js_form.dart';

class EditEducationPage extends StatefulWidget {
  const EditEducationPage({super.key});

  @override
  State<EditEducationPage> createState() => _EditEducationPageState();
}

class _EditEducationPageState extends State<EditEducationPage> {
  final ProfileService _profileService = ProfileService();
  final _formKey = GlobalKey<FormState>();
  final _aboutEducationController = TextEditingController();
  final _otherUGDegreeController = TextEditingController();
  final _schoolController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  Map<String, dynamic>? _profileData;
  String? _error;
  String? _qualification;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _aboutEducationController.dispose();
    _otherUGDegreeController.dispose();
    _schoolController.dispose();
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
        final education = data['education'] as Map<String, dynamic>? ?? {};

        setState(() {
          _profileData = data;
          _aboutEducationController.text =
              education['aboutEducation']?.toString() ?? '';
          _qualification = education['qualification']?.toString();
          _otherUGDegreeController.text =
              education['otherUGDegree']?.toString() ?? '';
          _schoolController.text = education['school']?.toString() ?? '';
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
        'section': 'education',
      };

      if (_aboutEducationController.text.isNotEmpty) {
        payload['aboutEducation'] = _aboutEducationController.text;
      }
      if (_qualification != null && _qualification!.isNotEmpty) {
        payload['qualification'] = _qualification;
      }
      if (_otherUGDegreeController.text.isNotEmpty) {
        payload['otherUGDegree'] = _otherUGDegreeController.text;
      }
      if (_schoolController.text.isNotEmpty) {
        payload['school'] = _schoolController.text;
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

    if (!_isLoading && (_error != null || _profileData == null)) {
      return JsEditFrame(
        title: 'Education',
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

    const maxCharacters = 125;

    return JsEditFrame(
      title: 'Education',
      formKey: _formKey,
      loading: _isLoading,
      saving: _isSubmitting,
      onSave: _handleSubmit,
      children: [
        JsTextField(
          controller: _aboutEducationController,
          label: 'About My Education',
          hint: 'Tell us about your education...',
          maxLines: 6,
          maxLength: maxCharacters,
          onChanged: (_) => setState(() {}),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Highest Degree',
          value: _qualification,
          options: lookupProvider.highestEducation,
          hint: 'Select Highest Degree',
          onChanged: (value) => setState(() => _qualification = value),
        ),
        jsFieldGap,
        JsTextField(
          controller: _otherUGDegreeController,
          label: 'Other UG Degree',
          hint: 'Enter other UG degree',
        ),
        jsFieldGap,
        JsTextField(
          controller: _schoolController,
          label: 'School',
          hint: 'Enter school name',
          capitalization: TextCapitalization.words,
        ),
      ],
    );
  }
}
