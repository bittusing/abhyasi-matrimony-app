import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../services/profile_service.dart';
import '../../providers/lookup_provider.dart';
import '../../theme/colors.dart';
import '../../models/profile_models.dart';
import '../../member/widgets/js_form.dart';
import '../../theme/js.dart';

class EditHoroscopePage extends StatefulWidget {
  const EditHoroscopePage({super.key});

  @override
  State<EditHoroscopePage> createState() => _EditHoroscopePageState();
}

class _EditHoroscopePageState extends State<EditHoroscopePage> {
  final ProfileService _profileService = ProfileService();
  final _formKey = GlobalKey<FormState>();
  final _timeOfBirthController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  Map<String, dynamic>? _profileData;
  String? _error;

  String? _rashi;
  String? _nakshatra;
  String? _manglik;
  String? _horoscope;
  String? _countryOfBirth;
  String? _stateOfBirth;
  String? _cityOfBirth;

  // Location options
  List<LookupOption> _stateOptions = [];
  List<LookupOption> _cityOptions = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _timeOfBirthController.dispose();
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
        final horoscope = data['horoscope'] as Map<String, dynamic>? ?? {};

        setState(() {
          _profileData = data;
          _rashi = horoscope['rashi']?.toString();
          _nakshatra = horoscope['nakshatra']?.toString();
          _manglik = horoscope['manglik']?.toString();
          _horoscope = horoscope['horoscope']?.toString();
          _countryOfBirth = horoscope['countryOfBirth']?.toString();
          _stateOfBirth = horoscope['stateOfBirth']?.toString();
          _cityOfBirth = horoscope['cityOfBirth']?.toString();
          _timeOfBirthController.text =
              horoscope['timeOfBirth']?.toString() ?? '';
        });

        // Load states and cities if country/state are available
        if (_countryOfBirth != null && _countryOfBirth!.isNotEmpty) {
          try {
            final states = await lookupProvider.getStates(_countryOfBirth!);
            setState(() => _stateOptions = states);

            if (_stateOfBirth != null && _stateOfBirth!.isNotEmpty) {
              try {
                final cities = await lookupProvider.getCities(_stateOfBirth!);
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
      _countryOfBirth = countryId;
      _stateOfBirth = null;
      _cityOfBirth = null;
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
      _stateOfBirth = stateId;
      _cityOfBirth = null;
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

  /// Reads "14:05", "2:05 PM" or "2.05 pm" back into a time.
  TimeOfDay? _parsedTime() {
    final m = RegExp(r'^\s*(\d{1,2})(?:[:.](\d{1,2}))?\s*([ap]\.?m\.?)?\s*$', caseSensitive: false)
        .firstMatch(_timeOfBirthController.text);
    if (m == null) return null;
    var h = int.parse(m.group(1)!);
    final min = int.tryParse(m.group(2) ?? '0') ?? 0;
    final half = (m.group(3) ?? '').toLowerCase().replaceAll('.', '');
    if (half == 'pm' && h < 12) h += 12;
    if (half == 'am' && h == 12) h = 0;
    if (h > 23 || min > 59) return null;
    return TimeOfDay(hour: h, minute: min);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _parsedTime() ?? const TimeOfDay(hour: 6, minute: 0),
      helpText: 'TIME OF BIRTH',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(primary: Js.red),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    final h12 = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
    setState(() => _timeOfBirthController.text =
        '${h12.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')} ${picked.period == DayPeriod.am ? 'AM' : 'PM'}');
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final payload = <String, dynamic>{
        'section': 'horoscope',
      };

      if (_rashi != null && _rashi!.isNotEmpty) payload['rashi'] = _rashi;
      if (_nakshatra != null && _nakshatra!.isNotEmpty) {
        payload['nakshatra'] = _nakshatra;
      }
      if (_manglik != null && _manglik!.isNotEmpty) {
        payload['manglik'] = _manglik;
      }
      if (_horoscope != null && _horoscope!.isNotEmpty) {
        payload['horoscope'] = _horoscope;
      }
      if (_countryOfBirth != null && _countryOfBirth!.isNotEmpty) {
        payload['countryOfBirth'] = _countryOfBirth;
      }
      if (_stateOfBirth != null && _stateOfBirth!.isNotEmpty) {
        payload['stateOfBirth'] = _stateOfBirth;
      }
      if (_cityOfBirth != null && _cityOfBirth!.isNotEmpty) {
        payload['cityOfBirth'] = _cityOfBirth;
      }
      if (_timeOfBirthController.text.isNotEmpty) {
        payload['timeOfBirth'] = _timeOfBirthController.text;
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
        title: 'Horoscope',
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
      title: 'Horoscope',
      formKey: _formKey,
      loading: _isLoading,
      saving: _isSubmitting,
      onSave: _handleSubmit,
      children: [
        JsSelect(
          label: 'Rashi',
          value: _rashi,
          options: lookupProvider.horoscopes,
          hint: 'Select Rashi',
          onChanged: (value) => setState(() => _rashi = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Nakshatra',
          value: _nakshatra,
          options: (lookupProvider.lookupData['nakshatra'] as List<dynamic>?)
                  ?.cast<LookupOption>() ??
              <LookupOption>[],
          hint: 'Select Nakshatra',
          onChanged: (value) => setState(() => _nakshatra = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Country Of Birth',
          value: _countryOfBirth,
          options: lookupProvider.countries,
          hint: 'Select Country Of Birth',
          onChanged: _handleCountryChange,
        ),
        jsFieldGap,
        JsSelect(
          label: 'State Of Birth',
          value: _stateOfBirth,
          options: _stateOptions,
          hint: 'Select State Of Birth',
          enabled: _countryOfBirth != null && _countryOfBirth!.isNotEmpty,
          onChanged: _handleStateChange,
        ),
        jsFieldGap,
        JsSelect(
          label: 'City Of Birth',
          value: _cityOfBirth,
          options: _cityOptions,
          hint: 'Select City Of Birth',
          enabled: _stateOfBirth != null && _stateOfBirth!.isNotEmpty,
          onChanged: (value) => setState(() => _cityOfBirth = value),
        ),
        jsFieldGap,
        GestureDetector(
          onTap: _pickTime,
          child: AbsorbPointer(
            child: JsTextField(
              controller: _timeOfBirthController,
              label: 'Time Of Birth',
              hint: 'Select Time Of Birth',
              capitalization: TextCapitalization.none,
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Exact time of birth gives an accurate kundli and Kundli Milan.',
              style: TextStyle(fontSize: 12.5, color: Js.muted)),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Horoscope',
          value: _horoscope,
          options: lookupProvider.horoscopes,
          hint: 'Select Horoscope',
          onChanged: (value) => setState(() => _horoscope = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Manglik',
          value: _manglik,
          options: lookupProvider.manglik,
          hint: 'Select Manglik',
          onChanged: (value) => setState(() => _manglik = value),
        ),
      ],
    );
  }
}
