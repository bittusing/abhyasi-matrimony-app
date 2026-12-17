import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../models/member_card.dart';
import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
import '../widgets/member_header.dart';

/// "What's New?": interests received, accepted interests and shared contacts, newest first.
class WhatsNewScreen extends StatefulWidget {
  const WhatsNewScreen({super.key});

  @override
  State<WhatsNewScreen> createState() => _WhatsNewScreenState();
}

class _Item {
  final MemberCard m;
  final String text;
  final String cta;
  final bool fresh;
  _Item(this.m, this.text, this.cta, this.fresh);
}

class _WhatsNewScreenState extends State<WhatsNewScreen> {
  final _api = MemberApi.instance;
  List<_Item>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final counts = context.read<MemberProvider>().counts;
      final r = await Future.wait([
        _api.list('interest/getInterests', limit: 30),
        _api.list('dashboard/getAcceptanceProfiles/acceptedMe', limit: 30),
        _api.list('dashboard/contactsSharedWithMe', limit: 30),
      ]);
      String who(MemberCard m) =>
          '${m.displayName} (${[m.labels['caste'], m.age?.toString()].whereType<String>().join(', ')})';
      final items = [
        for (final (i, m) in r[0].items.indexed)
          _Item(m, '${who(m)} has sent you ${m.isSuperReceived ? 'a super interest' : 'an interest'}, tap to know more.',
              'View Profile', i < counts.fresh('interestReceived')),
        for (final (i, m) in r[1].items.indexed)
          _Item(m, '${who(m)} accepted your interest. Start a conversation now!', 'Chat Now',
              i < counts.fresh('accepted')),
        for (final (i, m) in r[2].items.indexed)
          _Item(m, '${who(m)} shared the contact details with you.', 'View Contact',
              i < counts.fresh('contactSharedWithMe')),
      ];
      if (!mounted) return;
      setState(() => _items = items);
      // Opening this page counts as seeing them, as on the website
      await Future.wait([
        _api.markSeen(r[0].items.map((e) => e.id).toList(), 'interestReceived'),
        _api.markSeen(r[1].items.map((e) => e.id).toList(), 'acceptedMe'),
        _api.markSeen(r[2].items.map((e) => e.id).toList(), 'contactSharedWithMe'),
      ]).catchError((_) => <void>[]);
      if (mounted) context.read<MemberProvider>().refreshCounts();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: items == null
          ? Center(child: _error == null ? const CircularProgressIndicator(color: Js.red) : Text(_error!))
          : RefreshIndicator(
              color: Js.red,
              onRefresh: _load,
              child: ListView(children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 18),
                  child: Text("What's New?", style: Js.h1),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text('Recent', style: TextStyle(fontSize: 16, color: Js.text)),
                ),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Text('Nothing new yet. Interests and acceptances will show up here.',
                        textAlign: TextAlign.center, style: Js.body),
                  ),
                for (final it in items) _row(it),
              ]),
            ),
    );
  }

  Widget _row(_Item it) => Container(
        color: it.fresh ? Js.redSoft : null,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(
            onTap: () => context.push('/profile/${it.m.id}'),
            child: MemberAvatar(url: it.m.photoUrl(width: 160), size: 56, name: it.m.displayName),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(it.text, style: const TextStyle(fontSize: 16, color: Js.ink, height: 1.35)),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => it.cta == 'Chat Now'
                    ? context.push('/chat/${it.m.id}?name=${Uri.encodeComponent(it.m.displayName)}')
                    : context.push('/profile/${it.m.id}'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Js.red,
                  side: const BorderSide(color: Js.red),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(it.cta, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ]),
      );
}
