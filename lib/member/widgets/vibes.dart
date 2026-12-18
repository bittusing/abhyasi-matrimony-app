import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../theme/js.dart';

/// One choice of the "Add interests" list.
class Vibe {
  final String key;
  final String emoji;
  final String label;
  const Vibe(this.key, this.emoji, this.label);
}

/// The interests a member can pick (up to [maxVibes]), in groups. The keys are what the server stores.
const vibeGroups = <String, List<Vibe>>{
  'Spiritual & Wellness': [
    Vibe('meditation', '🧘', 'Meditation'),
    Vibe('satsang', '🙏', 'Satsang'),
    Vibe('volunteering', '🤝', 'Volunteering'),
    Vibe('nature_walks', '🌿', 'Nature walks'),
    Vibe('journaling', '📔', 'Journaling'),
    Vibe('healthy_eating', '🥗', 'Healthy eating'),
  ],
  'Games & Sports': [
    Vibe('gym', '💪', 'Gym'),
    Vibe('yoga', '🧘‍♀️', 'Yoga'),
    Vibe('badminton', '🏸', 'Badminton'),
    Vibe('cricket', '🏏', 'Cricket'),
    Vibe('swimming', '🏊', 'Swimming'),
    Vibe('running', '🏃', 'Running'),
    Vibe('football', '⚽', 'Football'),
    Vibe('cycling', '🚴', 'Cycling'),
    Vibe('chess', '♟️', 'Chess'),
    Vibe('table_tennis', '🏓', 'Table tennis'),
  ],
  'Going out': [
    Vibe('theatre', '🎭', 'Theatre'),
    Vibe('cafe_hopping', '☕', 'Cafe-hopping'),
    Vibe('street_food', '🌮', 'Street food'),
    Vibe('movies', '🎬', 'Movies'),
    Vibe('shopping', '🛍️', 'Shopping'),
    Vibe('concerts', '🎶', 'Concerts'),
    Vibe('museums', '🏛️', 'Museums'),
  ],
  'Staying home': [
    Vibe('cooking', '🍳', 'Cooking'),
    Vibe('reading', '📚', 'Reading'),
    Vibe('binge_watching', '📺', 'Binge watching'),
    Vibe('board_games', '🎲', 'Board games'),
    Vibe('pets', '🐾', 'Pets'),
    Vibe('gardening', '🪴', 'Gardening'),
    Vibe('baking', '🧁', 'Baking'),
  ],
  'Travelling': [
    Vibe('wildlife', '🐘', 'Wildlife'),
    Vibe('road_trips', '🛣️', 'Road trips'),
    Vibe('beaches', '🏖️', 'Beaches'),
    Vibe('mountains', '🏔️', 'Mountains'),
    Vibe('trekking', '🥾', 'Trekking'),
    Vibe('pilgrimage', '🛕', 'Pilgrimage'),
  ],
  'Creativity': [
    Vibe('singing', '🎤', 'Singing'),
    Vibe('art', '🎨', 'Art'),
    Vibe('crafts', '✂️', 'Crafts'),
    Vibe('music', '🎵', 'Music'),
    Vibe('painting', '🖌️', 'Painting'),
    Vibe('dancing', '💃', 'Dancing'),
    Vibe('photography', '📷', 'Photography'),
    Vibe('writing', '✍️', 'Writing'),
  ],
};

const maxVibes = 5;

final Map<String, Vibe> _byKey = {
  for (final list in vibeGroups.values)
    for (final v in list) v.key: v,
};

Vibe? vibeFor(String key) => _byKey[key];

/// Picks saved by the server, in their order, skipping any this version of the app does not know.
List<Vibe> vibesFrom(dynamic keys) => [
      for (final k in (keys is List ? keys : const []))
        if (_byKey['$k'] != null) _byKey['$k']!
    ];

/// Emoji in a soft circle plus the name, in a white pill.
class VibeChip extends StatelessWidget {
  final Vibe vibe;
  final bool selected;
  final VoidCallback? onTap;
  const VibeChip(this.vibe, {super.key, this.selected = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Js.redSoft : Colors.white,
      shape: StadiumBorder(
          side: BorderSide(color: selected ? const Color(0xFFE98A97) : const Color(0x00FFFFFF), width: 1.2)),
      elevation: selected ? 0 : 1.5,
      shadowColor: const Color(0x33000000),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Color(0xFFF2F0EC), shape: BoxShape.circle),
              child: Text(vibe.emoji, style: const TextStyle(fontSize: 17)),
            ),
            const SizedBox(width: 8),
            Text(vibe.label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Js.ink)),
          ]),
        ),
      ),
    );
  }
}

/// "Add interests": pick up to five, then save. Returns the saved keys, or null when closed.
class VibePickerScreen extends StatefulWidget {
  final List<String> initial;
  final Future<void> Function(List<String> keys) onSave;
  const VibePickerScreen({super.key, required this.initial, required this.onSave});

  @override
  State<VibePickerScreen> createState() => _VibePickerScreenState();
}

class _VibePickerScreenState extends State<VibePickerScreen> {
  late final List<String> _picked = [...widget.initial.where((k) => _byKey.containsKey(k))];
  final _open = <String>{};
  bool _saving = false;

  void _toggle(Vibe v) {
    setState(() {
      if (_picked.contains(v.key)) {
        _picked.remove(v.key);
      } else if (_picked.length < maxVibes) {
        _picked.add(v.key);
      } else {
        jsToast(context, 'You can pick up to $maxVibes. Remove one to add another.');
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.onSave(_picked);
      if (mounted) Navigator.pop(context, _picked);
    } on ApiException catch (e) {
      if (mounted) jsToast(context, e.message);
    } catch (_) {
      if (mounted) jsToast(context, 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const shown = 6;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(children: [
        Container(
          height: 190,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF9D3DA), Colors.white],
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 110), children: [
            Align(
              alignment: Alignment.centerRight,
              child: Material(
                color: const Color(0x55000000),
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
            const Text('Add interests',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700, color: Colors.black)),
            const SizedBox(height: 6),
            const Text("Pick any 5 to show what you're into and stand out to the right people.",
                textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, color: Color(0xFF4B5160), height: 1.4)),
            const SizedBox(height: 18),
            for (final group in vibeGroups.entries) ...[
              const SizedBox(height: 14),
              Text(group.key, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Js.ink)),
              const SizedBox(height: 10),
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (final v in (_open.contains(group.key) ? group.value : group.value.take(shown)))
                  VibeChip(v, selected: _picked.contains(v.key), onTap: () => _toggle(v)),
              ]),
              if (group.value.length > shown)
                Center(
                  child: TextButton(
                    onPressed: () =>
                        setState(() => _open.contains(group.key) ? _open.remove(group.key) : _open.add(group.key)),
                    child: Text(_open.contains(group.key) ? 'Show less' : 'Show more',
                        style: const TextStyle(
                            fontSize: 14,
                            color: Js.ink,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.underline)),
                  ),
                ),
            ],
          ]),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.3],
                colors: [Color(0x00FFFFFF), Colors.white],
              ),
            ),
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 14),
              child: SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: Js.red,
                    disabledBackgroundColor: Js.red.withValues(alpha: 0.6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(27)),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(_picked.isEmpty ? 'Save' : 'Continue with ${_picked.length}/$maxVibes',
                          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: Colors.white)),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
