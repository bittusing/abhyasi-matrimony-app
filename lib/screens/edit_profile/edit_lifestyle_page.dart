import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../services/profile_service.dart';
import '../../providers/lookup_provider.dart';
import '../../theme/colors.dart';
import '../../models/profile_models.dart';
import '../../member/widgets/js_form.dart';
import '../../theme/js.dart';

class EditLifestylePage extends StatefulWidget {
  const EditLifestylePage({super.key});

  @override
  State<EditLifestylePage> createState() => _EditLifestylePageState();
}

class _EditLifestylePageState extends State<EditLifestylePage> {
  final ProfileService _profileService = ProfileService();
  final _formKey = GlobalKey<FormState>();
  final _foodICookController = TextEditingController();
  final _favReadController = TextEditingController();
  final _moviesController = TextEditingController();
  final _favTVShowController = TextEditingController();
  final _vacayDestinationController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  Map<String, dynamic>? _profileData;
  String? _error;

  String? _dietaryHabits;
  String? _drinkingHabits;
  String? _smokingHabits;
  String? _ownAHouse;
  String? _ownACar;
  String? _openToPets;

  List<String> _languages = [];
  List<String> _hobbies = [];
  List<String> _interest = [];
  List<String> _favMusic = [];
  List<String> _dress = [];
  List<String> _sports = [];
  List<String> _books = [];
  List<String> _cuisine = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _foodICookController.dispose();
    _favReadController.dispose();
    _moviesController.dispose();
    _favTVShowController.dispose();
    _vacayDestinationController.dispose();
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
        final lifestyle = data['lifeStyleData'] as Map<String, dynamic>? ?? {};

        setState(() {
          _profileData = data;
          _dietaryHabits = lifestyle['dietaryHabits']?.toString();
          _drinkingHabits = lifestyle['drinkingHabits']?.toString();
          _smokingHabits = lifestyle['smokingHabits']?.toString();
          _ownAHouse = lifestyle['ownAHouse']?.toString();
          _ownACar = lifestyle['ownACar']?.toString();
          _openToPets = lifestyle['openToPets']?.toString();
          _foodICookController.text = lifestyle['foodICook']?.toString() ?? '';
          _favReadController.text = lifestyle['favRead']?.toString() ?? '';
          _moviesController.text = lifestyle['movies']?.toString() ?? '';
          _favTVShowController.text = lifestyle['favTVShow']?.toString() ?? '';
          _vacayDestinationController.text =
              lifestyle['vacayDestination']?.toString() ?? '';

          // Handle arrays
          if (lifestyle['languages'] is List) {
            _languages = (lifestyle['languages'] as List)
                .map((e) => e.toString())
                .toList();
          }
          if (lifestyle['hobbies'] is List) {
            _hobbies = (lifestyle['hobbies'] as List)
                .map((e) => e.toString())
                .toList();
          }
          if (lifestyle['interest'] is List) {
            _interest = (lifestyle['interest'] as List)
                .map((e) => e.toString())
                .toList();
          }
          if (lifestyle['favMusic'] is List) {
            _favMusic = (lifestyle['favMusic'] as List)
                .map((e) => e.toString())
                .toList();
          }
          if (lifestyle['dress'] is List) {
            _dress =
                (lifestyle['dress'] as List).map((e) => e.toString()).toList();
          }
          if (lifestyle['sports'] is List) {
            _sports =
                (lifestyle['sports'] as List).map((e) => e.toString()).toList();
          }
          if (lifestyle['books'] is List) {
            _books =
                (lifestyle['books'] as List).map((e) => e.toString()).toList();
          }
          if (lifestyle['cuisine'] is List) {
            _cuisine = (lifestyle['cuisine'] as List)
                .map((e) => e.toString())
                .toList();
          }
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
        'section': 'lifestyle',
      };

      if (_dietaryHabits != null && _dietaryHabits!.isNotEmpty) {
        payload['dietaryHabits'] = _dietaryHabits;
      }
      if (_drinkingHabits != null && _drinkingHabits!.isNotEmpty) {
        payload['drinkingHabits'] = _drinkingHabits;
      }
      if (_smokingHabits != null && _smokingHabits!.isNotEmpty) {
        payload['smokingHabits'] = _smokingHabits;
      }
      if (_ownAHouse != null && _ownAHouse!.isNotEmpty) {
        payload['ownAHouse'] = _ownAHouse;
      }
      if (_ownACar != null && _ownACar!.isNotEmpty) {
        payload['ownACar'] = _ownACar;
      }
      if (_openToPets != null && _openToPets!.isNotEmpty) {
        payload['openToPets'] = _openToPets;
      }
      if (_languages.isNotEmpty) payload['languages'] = _languages;
      if (_hobbies.isNotEmpty) payload['hobbies'] = _hobbies;
      if (_interest.isNotEmpty) payload['interest'] = _interest;
      if (_foodICookController.text.isNotEmpty) {
        payload['foodICook'] = _foodICookController.text;
      }
      if (_favMusic.isNotEmpty) payload['favMusic'] = _favMusic;
      if (_favReadController.text.isNotEmpty) {
        payload['favRead'] = _favReadController.text;
      }
      if (_dress.isNotEmpty) payload['dress'] = _dress;
      if (_sports.isNotEmpty) payload['sports'] = _sports;
      if (_books.isNotEmpty) payload['books'] = _books;
      if (_cuisine.isNotEmpty) payload['cuisine'] = _cuisine;
      if (_moviesController.text.isNotEmpty) {
        payload['movies'] = _moviesController.text;
      }
      if (_favTVShowController.text.isNotEmpty) {
        payload['favTVShow'] = _favTVShowController.text;
      }
      if (_vacayDestinationController.text.isNotEmpty) {
        payload['vacayDestination'] = _vacayDestinationController.text;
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

    final yesNoOptions = <LookupOption>[
      LookupOption(label: 'Yes', value: 'Y'),
      LookupOption(label: 'No', value: 'N'),
    ];

    // Get lookup options
    final languagesOptions =
        (lookupProvider.lookupData['languages'] as List<dynamic>?)
                ?.cast<LookupOption>() ??
            lookupProvider.motherTongues;
    final hobbiesOptions =
        (lookupProvider.lookupData['hobbies'] as List<dynamic>?)
                ?.cast<LookupOption>() ??
            <LookupOption>[];
    final interestsOptions =
        (lookupProvider.lookupData['interests'] as List<dynamic>?)
                ?.cast<LookupOption>() ??
            <LookupOption>[];
    final musicOptions = (lookupProvider.lookupData['music'] as List<dynamic>?)
            ?.cast<LookupOption>() ??
        <LookupOption>[];
    final dressOptions =
        (lookupProvider.lookupData['dressStyle'] as List<dynamic>?)
                ?.cast<LookupOption>() ??
            <LookupOption>[];
    final sportsOptions =
        (lookupProvider.lookupData['sports'] as List<dynamic>?)
                ?.cast<LookupOption>() ??
            <LookupOption>[];
    final booksOptions = (lookupProvider.lookupData['books'] as List<dynamic>?)
            ?.cast<LookupOption>() ??
        <LookupOption>[];
    final cuisineOptions =
        (lookupProvider.lookupData['cuisines'] as List<dynamic>?)
                ?.cast<LookupOption>() ??
            <LookupOption>[];

    if (!_isLoading && (_error != null || _profileData == null)) {
      return JsEditFrame(
        title: 'Lifestyle',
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
      title: 'Lifestyle',
      formKey: _formKey,
      loading: _isLoading,
      saving: _isSubmitting,
      onSave: _handleSubmit,
      children: [
        // Habits Section
        _caption('Habits', first: true),
        JsSelect(
          label: 'Dietary Habits',
          value: _dietaryHabits,
          options: (lookupProvider.lookupData['dietaryHabits'] as List<dynamic>?)
                  ?.cast<LookupOption>() ??
              <LookupOption>[],
          hint: 'Select Dietary Habits',
          onChanged: (value) => setState(() => _dietaryHabits = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Drinking Habits',
          value: _drinkingHabits,
          options:
              (lookupProvider.lookupData['drinkingHabits'] as List<dynamic>?)
                      ?.cast<LookupOption>() ??
                  <LookupOption>[],
          hint: 'Select Drinking Habits',
          onChanged: (value) => setState(() => _drinkingHabits = value),
        ),
        jsFieldGap,
        JsSelect(
          label: 'Smoking Habits',
          value: _smokingHabits,
          options:
              (lookupProvider.lookupData['smokingHabits'] as List<dynamic>?)
                      ?.cast<LookupOption>() ??
                  <LookupOption>[],
          hint: 'Select Smoking Habits',
          onChanged: (value) => setState(() => _smokingHabits = value),
        ),
        // Assets Section
        _caption('Assets'),
        JsRadioRow(
          label: 'Own a House?',
          value: _ownAHouse,
          options: yesNoOptions,
          onChanged: (value) => setState(() => _ownAHouse = value),
        ),
        jsFieldGap,
        JsRadioRow(
          label: 'Own A Car?',
          value: _ownACar,
          options: yesNoOptions,
          onChanged: (value) => setState(() => _ownACar = value),
        ),
        jsFieldGap,
        JsRadioRow(
          label: 'Open To Pets?',
          value: _openToPets,
          options: yesNoOptions,
          onChanged: (value) => setState(() => _openToPets = value),
        ),
        // Other Life Style Preferences
        _caption('Other Life Style Preferences'),
        JsMultiSelect(
          label: 'Language Known',
          values: _languages,
          options: languagesOptions,
          hint: 'Select languages',
          onChanged: (values) => setState(() => _languages = values),
        ),
        jsFieldGap,
        JsMultiSelect(
          label: 'Hobbies',
          values: _hobbies,
          options: hobbiesOptions,
          hint: 'Select hobbies',
          onChanged: (values) => setState(() => _hobbies = values),
        ),
        jsFieldGap,
        JsMultiSelect(
          label: 'Interests',
          values: _interest,
          options: interestsOptions,
          hint: 'Select interests',
          onChanged: (values) => setState(() => _interest = values),
        ),
        jsFieldGap,
        JsTextField(
          controller: _foodICookController,
          label: 'Food I Cook',
          hint: 'Enter food you cook',
        ),
        jsFieldGap,
        JsMultiSelect(
          label: 'Favourite Music',
          values: _favMusic,
          options: musicOptions,
          hint: 'Select favourite music',
          onChanged: (values) => setState(() => _favMusic = values),
        ),
        jsFieldGap,
        JsTextField(
          controller: _favReadController,
          label: 'Favourite Read',
          hint: 'Enter favourite read',
        ),
        jsFieldGap,
        JsMultiSelect(
          label: 'Dress Style',
          values: _dress,
          options: dressOptions,
          hint: 'Select dress style',
          onChanged: (values) => setState(() => _dress = values),
        ),
        jsFieldGap,
        JsMultiSelect(
          label: 'Sports',
          values: _sports,
          options: sportsOptions,
          hint: 'Select sports',
          onChanged: (values) => setState(() => _sports = values),
        ),
        jsFieldGap,
        JsMultiSelect(
          label: 'Favourite Books',
          values: _books,
          options: booksOptions,
          hint: 'Select favourite books',
          onChanged: (values) => setState(() => _books = values),
        ),
        jsFieldGap,
        JsMultiSelect(
          label: 'Favourite Cuisine',
          values: _cuisine,
          options: cuisineOptions,
          hint: 'Select favourite cuisine',
          onChanged: (values) => setState(() => _cuisine = values),
        ),
        jsFieldGap,
        JsTextField(
          controller: _moviesController,
          label: 'Favourite Movies',
          hint: 'Enter favourite movies',
        ),
        jsFieldGap,
        JsTextField(
          controller: _favTVShowController,
          label: 'Favourite TV Show',
          hint: 'Enter favourite TV show',
        ),
        jsFieldGap,
        JsTextField(
          controller: _vacayDestinationController,
          label: 'Vacation Destination',
          hint: 'Enter vacation destination',
        ),
      ],
    );
  }

  /// Small grey caption between groups of fields.
  Widget _caption(String text, {bool first = false}) => Padding(
        padding: EdgeInsets.only(top: first ? 0 : 34, bottom: 18),
        child: Text(
          text.toUpperCase(),
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: Js.muted,
          ),
        ),
      );
}
