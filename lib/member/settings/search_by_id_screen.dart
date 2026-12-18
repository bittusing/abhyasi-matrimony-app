import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';

/// "Let's find the one for you": open a profile by its ID.
class SearchByIdScreen extends StatefulWidget {
  const SearchByIdScreen({super.key});

  @override
  State<SearchByIdScreen> createState() => _SearchByIdScreenState();
}

class _SearchByIdScreenState extends State<SearchByIdScreen> {
  final _input = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final number = _input.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (number.isEmpty) {
      setState(() => _error = 'Enter a profile ID, for example ABH-100014');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await MemberApi.instance.findByProfileId(number);
      if (!mounted) return;
      if (id == null) {
        setState(() => _error = 'No profile with this ID');
      } else {
        context.push('/profile/$id');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text("Let's find the one for you…",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Js.ink)),
          const SizedBox(height: 10),
          const Text('Search if you know profile id', style: TextStyle(fontSize: 13.5, color: Js.text)),
          const SizedBox(height: 18),
          TextField(
            controller: _input,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              labelText: 'Profile Id',
              hintText: 'ABH-100014',
              errorText: _error,
              focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Js.red, width: 2)),
            ),
          ),
          const SizedBox(height: 36),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Js.red,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
              ),
              onPressed: _busy ? null : _search,
              child: _busy
                  ? const SizedBox(
                      width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('SEARCH',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.3)),
            ),
          ),
        ]),
      ),
    );
  }
}
