import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../services/profile_service.dart';
import '../../providers/lookup_provider.dart';
import '../../theme/colors.dart';
import '../../models/profile_models.dart';
import '../../member/widgets/js_form.dart';
import '../../theme/js.dart';

class EditFamilyPage extends StatefulWidget {
  const EditFamilyPage({super.key});

  @override
  State<EditFamilyPage> createState() => _EditFamilyPageState();
}

class _EditFamilyPageState extends State<EditFamilyPage> {
  final ProfileService _profileService = ProfileService();
  final _formKey = GlobalKey<FormState>();
  final _aboutMyFamilyController = TextEditingController();
  final _gothraController = TextEditingController();
  final _fatherNameController = TextEditingController();
  final _motherNameController = TextEditingController();
  final _originallyFromController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  Map<String, dynamic>? _profileData;
  String? _error;

  String? _familyStatus;
  String? _familyType;
  String? _familyValues;
  String? _familyIncome;
  String? _fatherOccupation;
  String? _motherOccupation;
  int _brothers = 0;
  int _marriedBrothers = 0;
  int _sisters = 0;
  int _marriedSisters = 0;
  String? _livingWithParents;
  String? _familyBasedOutOf;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _aboutMyFamilyController.dispose();
    _fatherNameController.dispose();
    _motherNameController.dispose();
    _originallyFromController.dispose();
    _gothraController.dispose();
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
        final family = data['family'] as Map<String, dynamic>? ?? {};

        setState(() {
          _profileData = data;
          _aboutMyFamilyController.text =
              family['aboutMyFamily']?.toString() ?? family['aboutFamily']?.toString() ?? '';
          _familyStatus = family['familyStatus']?.toString();
          _familyType = family['familyType']?.toString();
          _familyValues = family['familyValues']?.toString();
          _familyIncome = family['familyIncome']?.toString();
          _fatherOccupation = family['fatherOccupation']?.toString();
          _motherOccupation = family['motherOccupation']?.toString();
          _brothers = int.tryParse(family['brothers']?.toString() ?? '0') ?? 0;
          _marriedBrothers = int.tryParse(family['marriedBrothers']?.toString() ?? '0') ?? 0;
          _sisters = int.tryParse(family['sisters']?.toString() ?? '0') ?? 0;
          _marriedSisters = int.tryParse(family['marriedSisters']?.toString() ?? '0') ?? 0;
          _gothraController.text = family['gothra']?.toString() ?? '';
          _livingWithParents = family['livingWithParents']?.toString();
          _familyBasedOutOf = family['familyBasedOutOf']?.toString();
          _fatherNameController.text = family['fatherName']?.toString() ?? '';
          _motherNameController.text = family['motherName']?.toString() ?? '';
          _originallyFromController.text = family['familyOriginallyFrom']?.toString() ?? '';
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

  List<LookupOption> _countOptions(int max) => List.generate(
        max + 1,
        (i) => LookupOption(label: i == 0 ? 'None' : i.toString(), value: i.toString()),
      );

  Widget _buildCountSelector({
    required String label,
    required int value,
    required Function(int) onChanged,
    int max = 10,
  }) {
    return JsSelect(
      label: label,
      value: value.toString(),
      options: _countOptions(max),
      onChanged: (v) => onChanged(int.tryParse(v ?? '') ?? 0),
    );
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final payload = <String, dynamic>{
        'section': 'family',
      };

      if (_aboutMyFamilyController.text.isNotEmpty) {
        payload['aboutMyFamily'] = _aboutMyFamilyController.text;
      }
      if (_familyStatus != null && _familyStatus!.isNotEmpty) {
        payload['familyStatus'] = _familyStatus;
      }
      if (_familyType != null && _familyType!.isNotEmpty) {
        payload['familyType'] = _familyType;
      }
      if (_familyValues != null && _familyValues!.isNotEmpty) {
        payload['familyValues'] = _familyValues;
      }
      if (_familyIncome != null && _familyIncome!.isNotEmpty) {
        payload['familyIncome'] = int.tryParse(_familyIncome!) ?? _familyIncome;
      }
      if (_fatherOccupation != null && _fatherOccupation!.isNotEmpty) {
        payload['fatherOccupation'] = _fatherOccupation;
      }
      if (_motherOccupation != null && _motherOccupation!.isNotEmpty) {
        payload['motherOccupation'] = _motherOccupation;
      }
      payload['brothers'] = _brothers.toString();
      payload['marriedBrothers'] = _marriedBrothers.toString();
      payload['sisters'] = _sisters.toString();
      payload['marriedSisters'] = _marriedSisters.toString();
      if (_gothraController.text.isNotEmpty) {
        payload['gothra'] = _gothraController.text;
      }
      if (_livingWithParents != null && _livingWithParents!.isNotEmpty) {
        payload['livingWithParents'] = _livingWithParents;
      }
      if (_familyBasedOutOf != null && _familyBasedOutOf!.isNotEmpty) {
        payload['familyBasedOutOf'] = _familyBasedOutOf;
      }
      // Always sent, so that emptying a field clears it.
      payload['fatherName'] = _fatherNameController.text.trim();
      payload['motherName'] = _motherNameController.text.trim();
      payload['familyOriginallyFrom'] = _originallyFromController.text.trim();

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

    final livingWithParentsOptions = <LookupOption>[
      LookupOption(label: 'Yes', value: 'Y'),
      LookupOption(label: 'No', value: 'N'),
    ];

    if (!_isLoading && (_error != null || _profileData == null)) {
      return JsEditFrame(
        title: 'Family',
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
      title: 'Family',
      formKey: _formKey,
      loading: _isLoading,
      saving: _isSubmitting,
      onSave: _handleSubmit,
      children: [
        JsTextField(
          controller: _aboutMyFamilyController,
          label: 'About My Family',
          hint: 'Tell us about your family...',
          maxLines: 6,
          maxLength: maxCharacters,
          onChanged: (_) => setState(() {}),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Family Status',
          value: _familyStatus,
          options: lookupProvider.familyStatusOptions,
          hint: 'Select Family Status',
          onChanged: (value) => setState(() => _familyStatus = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Family Type',
          value: _familyType,
          options: lookupProvider.familyTypeOptions,
          hint: 'Select Family Type',
          onChanged: (value) => setState(() => _familyType = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Family Values',
          value: _familyValues,
          options: lookupProvider.familyValuesOptions,
          hint: 'Select Family Values',
          onChanged: (value) => setState(() => _familyValues = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Family Income',
          value: _familyIncome,
          options: lookupProvider.incomeOptions,
          hint: 'Select Family Income',
          onChanged: (value) => setState(() => _familyIncome = value),
        ),
        jsFieldGap,
        JsTextField(
          controller: _fatherNameController,
          label: "Father's Name",
          hint: "Enter father's name",
          maxLength: 60,
          capitalization: TextCapitalization.words,
          validator: (v) {
            final t = (v ?? '').trim();
            if (t.isEmpty) return null;
            return RegExp(r"^[\p{L}][\p{L} .'-]*$", unicode: true).hasMatch(t) ? null : 'Please use letters only';
          },
        ),
        jsFieldGap,
        JsSelect(
          label: 'Father Occupation',
          value: _fatherOccupation,
          options: (lookupProvider.lookupData['fathersOccupation'] ?? lookupProvider.occupations),
          hint: 'Select Father Occupation',
          onChanged: (value) => setState(() => _fatherOccupation = value),
        ),
        jsFieldGap,
        JsTextField(
          controller: _motherNameController,
          label: "Mother's Name",
          hint: "Enter mother's name",
          maxLength: 60,
          capitalization: TextCapitalization.words,
          validator: (v) {
            final t = (v ?? '').trim();
            if (t.isEmpty) return null;
            return RegExp(r"^[\p{L}][\p{L} .'-]*$", unicode: true).hasMatch(t) ? null : 'Please use letters only';
          },
        ),
        jsFieldGap,
        JsSelect(
          label: 'Mother Occupation',
          value: _motherOccupation,
          options: (lookupProvider.lookupData['mothersOccupation'] ?? lookupProvider.occupations),
          hint: 'Select Mother Occupation',
          onChanged: (value) => setState(() => _motherOccupation = value),
        ),
        jsFieldGap,
        _buildCountSelector(
          label: 'Brothers',
          value: _brothers,
          max: 10,
          onChanged: (value) {
            setState(() {
              _brothers = value;
              if (_marriedBrothers > value) {
                _marriedBrothers = value;
              }
            });
          },
        ),
        if (_brothers > 0) ...[
          jsFieldGap,
          _buildCountSelector(
            label: 'Married Brothers',
            value: _marriedBrothers,
            max: _brothers,
            onChanged: (value) => setState(() => _marriedBrothers = value),
          ),
        ],
        jsFieldGap,
        _buildCountSelector(
          label: 'Sisters',
          value: _sisters,
          max: 10,
          onChanged: (value) {
            setState(() {
              _sisters = value;
              if (_marriedSisters > value) {
                _marriedSisters = value;
              }
            });
          },
        ),
        if (_sisters > 0) ...[
          jsFieldGap,
          _buildCountSelector(
            label: 'Married Sisters',
            value: _marriedSisters,
            max: _sisters,
            onChanged: (value) => setState(() => _marriedSisters = value),
          ),
        ],
        jsFieldGap,
        JsTextField(
          controller: _gothraController,
          label: 'Gothra',
          hint: 'Enter gothra',
        ),
        jsFieldGap,
        JsRadioRow(
          label: 'I am Living with Parents',
          value: _livingWithParents,
          options: livingWithParentsOptions,
          onChanged: (value) => setState(() => _livingWithParents = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'My Family Based Out of',
          value: _familyBasedOutOf,
          options: lookupProvider.countries,
          hint: 'Select Family Based Out of',
          onChanged: (value) => setState(() => _familyBasedOutOf = value),
        ),
        jsFieldGap,
        JsTextField(
          controller: _originallyFromController,
          label: 'Family Originally From',
          hint: 'e.g. Ghazipur, Uttar Pradesh',
          maxLength: 80,
          capitalization: TextCapitalization.words,
        ),
      ],
    );
  }
}
