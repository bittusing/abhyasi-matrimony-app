import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/profile_service.dart';
import '../../theme/colors.dart';
import '../../member/widgets/js_form.dart';
import '../../theme/js.dart';
import '../../member/profile_fields.dart';

class EditContactPage extends StatefulWidget {
  const EditContactPage({super.key});

  @override
  State<EditContactPage> createState() => _EditContactPageState();
}

class _EditContactPageState extends State<EditContactPage> {
  final ProfileService _profileService = ProfileService();
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _phoneNumberController = TextEditingController();
  final _alternateEmailController = TextEditingController();
  final _altMobileNumberController = TextEditingController();
  final _landlineController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  Map<String, dynamic>? _profileData;
  String? _error;
  String? _numberBelongsTo;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _phoneNumberController.dispose();
    _alternateEmailController.dispose();
    _altMobileNumberController.dispose();
    _landlineController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final response = await _profileService.getUserProfileData();
      if (response['status'] == 'success' && response['data'] != null) {
        final data = response['data'] as Map<String, dynamic>;
        final contact = data['contact'] as Map<String, dynamic>? ?? {};

        setState(() {
          _profileData = data;
          _emailController.text = contact['email']?.toString() ?? '';
          _phoneNumberController.text = contact['phoneNumber']?.toString() ?? '';
          _alternateEmailController.text =
              contact['alternateEmail']?.toString() ?? contact['alternateEmailId']?.toString() ?? '';
          _altMobileNumberController.text =
              contact['altMobileNumber']?.toString() ?? contact['alternateMobileNo']?.toString() ?? '';
          _landlineController.text = contact['landline']?.toString() ?? '';
          _numberBelongsTo = contact['numberBelongsTo']?.toString();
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
        'section': 'contact',
      };

      if (_emailController.text.isNotEmpty) {
        payload['email'] = _emailController.text;
      }
      if (_phoneNumberController.text.isNotEmpty) {
        payload['phoneNumber'] = _phoneNumberController.text;
      }
      if (_alternateEmailController.text.isNotEmpty) {
        payload['alternateEmail'] = _alternateEmailController.text;
      }
      if (_altMobileNumberController.text.isNotEmpty) {
        payload['altMobileNumber'] = _altMobileNumberController.text;
      }
      if (_landlineController.text.isNotEmpty) {
        payload['landline'] = _landlineController.text;
      }
      if (_numberBelongsTo != null && _numberBelongsTo!.isNotEmpty) {
        payload['numberBelongsTo'] = _numberBelongsTo;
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
    if (!_isLoading && (_error != null || _profileData == null)) {
      return JsEditFrame(
        title: 'Contact Details',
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

    return JsEditFrame(
      title: 'Contact Details',
      formKey: _formKey,
      loading: _isLoading,
      saving: _isSubmitting,
      onSave: _handleSubmit,
      children: [
        JsTextField(
          controller: _emailController,
          label: 'Email Id',
          hint: 'Enter Email Id',
          keyboardType: TextInputType.emailAddress,
          capitalization: TextCapitalization.none,
          validator: (value) {
            if (value != null && value.isNotEmpty) {
              if (!value.contains('@')) {
                return 'Please enter a valid email';
              }
            }
            return null;
          },
        ),
        jsFieldGap,
        JsTextField(
          controller: _phoneNumberController,
          label: 'Phone Number',
          hint: 'Enter Phone Number',
          keyboardType: TextInputType.phone,
          capitalization: TextCapitalization.none,
        ),
        jsFieldGap,
        JsSelect(
          label: 'Whose Number Is This',
          value: _numberBelongsTo,
          options: optionsOf(numberOwners),
          hint: 'Select',
          onChanged: (value) => setState(() => _numberBelongsTo = value),
        ),
        jsFieldGap,
        JsTextField(
          controller: _altMobileNumberController,
          label: 'Alternate Mobile Number',
          hint: 'Enter Mobile Number',
          keyboardType: TextInputType.phone,
          capitalization: TextCapitalization.none,
        ),
        jsFieldGap,
        JsTextField(
          controller: _alternateEmailController,
          label: 'Alternate Email Id',
          hint: 'Enter Email Id',
          keyboardType: TextInputType.emailAddress,
          capitalization: TextCapitalization.none,
        ),
        jsFieldGap,
        JsTextField(
          controller: _landlineController,
          label: 'Landline No',
          hint: 'Enter Landline No',
          keyboardType: TextInputType.phone,
          capitalization: TextCapitalization.none,
        ),
      ],
    );
  }
}
