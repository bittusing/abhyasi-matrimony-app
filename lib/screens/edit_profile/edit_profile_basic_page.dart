import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../services/profile_service.dart';
import '../../providers/lookup_provider.dart';
import '../../theme/colors.dart';
import '../../theme/js.dart';
import '../../member/widgets/js_form.dart';
import '../../models/profile_models.dart';

class EditProfileBasicPage extends StatefulWidget {
  const EditProfileBasicPage({super.key});

  @override
  State<EditProfileBasicPage> createState() => _EditProfileBasicPageState();
}

class _EditProfileBasicPageState extends State<EditProfileBasicPage> {
  final ProfileService _profileService = ProfileService();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = true;
  bool _isSubmitting = false;
  Map<String, dynamic>? _profileData;
  String? _error;

  // Form fields
  String? _religion;
  String? _residentialStatus;
  String? _motherTongue;
  String? _country;
  String? _state;
  String? _city;
  String? _income;
  String? _caste;
  String? _height;

  // Location options
  List<LookupOption> _stateOptions = [];
  List<LookupOption> _cityOptions = [];

  @override
  void initState() {
    super.initState();
    _loadData();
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
        final basic = data['basic'] as Map<String, dynamic>? ?? {};
        final misc = data['miscellaneous'] as Map<String, dynamic>? ?? {};

        setState(() {
          _profileData = data;
          _religion = basic['religion']?.toString();
          _residentialStatus = misc['residentialStatus']?.toString() ??
              basic['residentialStatus']?.toString();
          _motherTongue = basic['motherTongue']?.toString();
          _country =
              misc['country']?.toString() ?? basic['country']?.toString();
          _income = basic['income']?.toString();
          _caste = basic['cast']?.toString();
          _height = basic['height']?.toString();
          _state = misc['state']?.toString() ?? basic['state']?.toString();
          _city = misc['city']?.toString() ?? basic['city']?.toString();
        });

        // Load states and cities if country/state are available
        if (_country != null && _country!.isNotEmpty) {
          try {
            final states = await lookupProvider.getStates(_country!);
            setState(() => _stateOptions = states);

            if (_state != null && _state!.isNotEmpty) {
              try {
                final cities = await lookupProvider.getCities(_state!);
                setState(() => _cityOptions = cities);
              } catch (_) {}
            }
          } catch (_) {}
        }
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleCountryChange(String? countryId) async {
    setState(() {
      _country = countryId;
      _state = null;
      _city = null;
      _stateOptions = [];
      _cityOptions = [];
    });

    if (countryId != null && countryId.isNotEmpty) {
      try {
        final lookupProvider =
            Provider.of<LookupProvider>(context, listen: false);
        final states = await lookupProvider.getStates(countryId);
        setState(() => _stateOptions = states);
      } catch (_) {}
    }
  }

  Future<void> _handleStateChange(String? stateId) async {
    setState(() {
      _state = stateId;
      _city = null;
      _cityOptions = [];
    });

    if (stateId != null && stateId.isNotEmpty) {
      try {
        final lookupProvider =
            Provider.of<LookupProvider>(context, listen: false);
        final cities = await lookupProvider.getCities(stateId);
        setState(() => _cityOptions = cities);
      } catch (_) {}
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final payload = <String, dynamic>{
        'section': 'basic',
      };

      if (_religion != null && _religion!.isNotEmpty)
        payload['religion'] = _religion;
      if (_residentialStatus != null && _residentialStatus!.isNotEmpty) {
        payload['residentialStatus'] = _residentialStatus;
      }
      if (_motherTongue != null && _motherTongue!.isNotEmpty) {
        payload['motherTongue'] = _motherTongue;
      }
      if (_country != null && _country!.isNotEmpty)
        payload['country'] = _country;
      if (_state != null && _state!.isNotEmpty) payload['state'] = _state;
      if (_city != null && _city!.isNotEmpty) payload['city'] = _city;
      if (_income != null && _income!.isNotEmpty) {
        payload['income'] = int.tryParse(_income!) ?? _income;
      }
      if (_caste != null && _caste!.isNotEmpty) payload['cast'] = _caste;
      if (_height != null && _height!.isNotEmpty) {
        payload['height'] = int.tryParse(_height!) ?? _height;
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
        title: 'Basic Details',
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

    return JsEditFrame(
      title: 'Basic Details',
      formKey: _formKey,
      loading: _isLoading,
      saving: _isSubmitting,
      onSave: _handleSubmit,
      children: [
        JsSelect(
          label: 'Religion',
          value: _religion,
          options: lookupProvider.religions,
          hint: 'Select Religion',
          onChanged: (value) => setState(() => _religion = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Residential Status',
          value: _residentialStatus,
          options: lookupProvider.residentialStatuses,
          hint: 'Select Residential Status',
          onChanged: (value) => setState(() => _residentialStatus = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Mother Tongue',
          value: _motherTongue,
          options: lookupProvider.motherTongues,
          hint: 'Select Mother Tongue',
          onChanged: (value) => setState(() => _motherTongue = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Country',
          value: _country,
          options: lookupProvider.countries,
          hint: 'Select Country',
          onChanged: _handleCountryChange,
        ),
        jsFieldGap,
        JsSelect(
          label: 'State',
          value: _state,
          options: _stateOptions,
          hint: 'Select State',
          enabled: _country != null && _country!.isNotEmpty,
          onChanged: _handleStateChange,
        ),
        jsFieldGap,
        JsSelect(
          label: 'City',
          value: _city,
          options: _cityOptions,
          hint: 'Select City',
          enabled: _state != null && _state!.isNotEmpty,
          onChanged: (value) => setState(() => _city = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Income',
          value: _income,
          options: lookupProvider.incomeOptions,
          hint: 'Select Income',
          onChanged: (value) => setState(() => _income = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Caste',
          value: _caste,
          options: lookupProvider.castes,
          hint: 'Select Caste',
          onChanged: (value) => setState(() => _caste = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Height',
          value: _height,
          options: lookupProvider.heightOptions,
          hint: 'Select Height',
          onChanged: (value) => setState(() => _height = value),
        ),
      ],
    );
  }
}
