import '../models/profile_models.dart';

/// Choices of the profile fields that have no lookup list on the server.

/// "Whose number is this" (contact details).
const numberOwners = {
  'self': 'Self',
  'parent': 'Parent',
  'sibling': 'Sibling',
  'relative': 'Relative',
  'other': 'Other',
};

/// "Horoscope match" (horoscope).
const horoscopeMatchChoices = {
  'must': 'Must',
  'not_necessary': 'Not necessary',
};

List<LookupOption> optionsOf(Map<String, String> choices) =>
    [for (final e in choices.entries) LookupOption(label: e.value, value: e.key)];
