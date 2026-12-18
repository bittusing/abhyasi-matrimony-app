import 'package:flutter/material.dart';

import '../../theme/js.dart';
import 'biodata_screen.dart';
import 'biodata_service.dart';

/// The "Biodata" part of Edit Profile: the PDF's name, download and share, and a pencil that opens [BiodataScreen].
class BiodataRow extends StatefulWidget {
  /// Opens the photo page from the biodata screen.
  final Future<void> Function(BuildContext context)? onChangePhoto;

  /// Opens Edit Profile from the biodata screen. Leave null inside Edit Profile: the screen then just closes.
  final Future<void> Function(BuildContext context)? onEditProfile;

  const BiodataRow({super.key, this.onChangePhoto, this.onEditProfile});

  @override
  State<BiodataRow> createState() => _BiodataRowState();
}

class _BiodataRowState extends State<BiodataRow> {
  final _service = BiodataService.instance;
  Map<String, dynamic>? _profile;
  String? _working; // 'download' or 'share'

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = myMemberId(context);
    if (id == null) return;
    try {
      final profile = await _service.loadProfile(id);
      if (mounted) setState(() => _profile = profile);
    } catch (_) {
      // The row still opens the biodata screen, which shows the error.
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          BiodataScreen(onChangePhoto: widget.onChangePhoto, onEditProfile: widget.onEditProfile, profile: _profile),
    ));
    if (mounted) _load();
  }

  Future<void> _make(String what) async {
    if (_working != null) return;
    setState(() => _working = what);
    try {
      var profile = _profile;
      if (profile == null) {
        await _load();
        profile = _profile;
      }
      if (profile == null) throw Exception();
      final biodata = await _service.build(profile, await _service.savedTemplate());
      if (what == 'download') {
        await _service.save(biodata);
        if (mounted) jsToast(context, 'Saved ${biodata.fileName}');
      }
      await _service.share(biodata);
    } catch (_) {
      if (mounted) jsToast(context, 'Could not make your biodata. Please try again.');
    } finally {
      if (mounted) setState(() => _working = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _profile == null ? 'Biodata.pdf' : _service.fileName(_profile!);
    Widget action(String what, IconData icon, String tip) => SizedBox(
          width: 40,
          height: 40,
          child: _working == what
              ? const Padding(
                  padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2, color: Js.red))
              : IconButton(
                  tooltip: tip,
                  onPressed: _working == null ? () => _make(what) : null,
                  icon: Icon(icon, color: const Color(0xFF3A3D45), size: 22),
                ),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(
            child:
                Text('Biodata', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: Color(0xFF16181D)))),
        IconButton(
          tooltip: 'Open biodata',
          onPressed: _open,
          icon: const Icon(Icons.edit_outlined, color: Color(0xFF16181D), size: 24),
        ),
      ]),
      const SizedBox(height: 6),
      Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _open,
          child: Container(
            decoration: Js.card(radius: 14),
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            child: Row(children: [
              Expanded(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Js.ink)),
              ),
              action('download', Icons.file_download_outlined, 'Download'),
              action('share', Icons.share_outlined, 'Share'),
            ]),
          ),
        ),
      ),
    ]);
  }
}
