import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../member/widgets/js_form.dart';
import '../../providers/lookup_provider.dart';
import '../../services/profile_service.dart';
import '../../theme/colors.dart';
import '../../theme/js.dart';

/// Marital status and date of birth: "You can edit the following fields only once", as in the reference app.
/// The server keeps count; a field that was changed already is shown locked.
class EditCriticalPage extends StatefulWidget {
  const EditCriticalPage({super.key});

  @override
  State<EditCriticalPage> createState() => _EditCriticalPageState();
}

class _EditCriticalPageState extends State<EditCriticalPage> {
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  final _service = ProfileService();
  bool _loading = true;
  bool _saving = false;
  String? _error;

  String? _gender;
  String? _maritalStatus;
  String? _savedMaritalStatus;
  DateTime? _dob;
  DateTime? _savedDob;
  bool _dobLeft = true;
  bool _maritalLeft = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTime? _date(dynamic v) {
    final d = DateTime.tryParse('${v ?? ''}');
    return d == null ? null : DateTime(d.toLocal().year, d.toLocal().month, d.toLocal().day);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Provider.of<LookupProvider>(context, listen: false).loadLookupData();
      final res = await _service.getUserProfileData();
      final data = (res['data'] as Map?)?.cast<String, dynamic>() ?? const {};
      final critical = (data['critical'] as Map?)?.cast<String, dynamic>() ?? const {};
      final basic = (data['basic'] as Map?)?.cast<String, dynamic>() ?? const {};
      final left = (critical['editsLeft'] as Map?)?.cast<String, dynamic>() ?? const {};
      setState(() {
        _gender = basic['gender']?.toString();
        _maritalStatus = _savedMaritalStatus = critical['maritalStatus']?.toString();
        _dob = _savedDob = _date(critical['dob']);
        _dobLeft = (left['dob'] ?? 1) != 0;
        _maritalLeft = (left['maritalStatus'] ?? 1) != 0;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmt(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final minAge = _gender == 'M' ? 21 : 18;
    final last = DateTime(now.year - minAge, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob != null && _dob!.isBefore(last) ? _dob! : last,
      firstDate: DateTime(now.year - 80),
      lastDate: last,
      helpText: 'Date of birth',
    );
    if (picked != null) setState(() => _dob = picked);
  }

  Future<void> _save() async {
    final dobChanged = _dob != null && _dob != _savedDob;
    final maritalChanged = _maritalStatus != null && _maritalStatus != _savedMaritalStatus;
    if (!dobChanged && !maritalChanged) {
      context.pop();
      return;
    }
    final what = [if (maritalChanged) 'marital status', if (dobChanged) 'date of birth'].join(' and ');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change only once', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
        content: Text('You can change your $what only once. Please check that it is correct before saving.',
            style: const TextStyle(fontSize: 15, height: 1.4)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCEL')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('SAVE', style: TextStyle(color: Js.red, fontWeight: FontWeight.w600))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      final d = _dob!;
      await _service.updateProfileSection({
        'section': 'critical',
        if (maritalChanged) 'maritalStatus': _maritalStatus,
        if (dobChanged) 'dob': '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile updated successfully!'), backgroundColor: Colors.green));
      context.canPop() ? context.pop() : context.go('/my-profile');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error));
      _load();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _lockNote(bool left) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          Icon(left ? Icons.lock_open_outlined : Icons.lock_outline, size: 16, color: const Color(0xFF6B7280)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              left ? 'You can change this only once' : 'Already changed once. Please contact support to change it.',
              style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final lookup = Provider.of<LookupProvider>(context);
    if (!_loading && _error != null) {
      return JsEditFrame(title: 'Marital Status & Date of Birth', children: [
        const SizedBox(height: 80),
        Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.error)),
        Center(child: TextButton(onPressed: _load, child: const Text('Retry', style: TextStyle(color: Js.red)))),
      ]);
    }
    return JsEditFrame(
      title: 'Marital Status & Date of Birth',
      loading: _loading,
      saving: _saving,
      onSave: _save,
      children: [
        const Text('You can edit the following fields only once:',
            style: TextStyle(fontSize: 14.5, fontStyle: FontStyle.italic, color: Color(0xFF4B5563))),
        jsFieldGap,
        JsSelect(
          label: 'Marital Status',
          value: _maritalStatus,
          options: lookup.maritalStatuses,
          hint: 'Select Marital Status',
          enabled: _maritalLeft,
          onChanged: (v) => setState(() => _maritalStatus = v),
        ),
        _lockNote(_maritalLeft),
        jsFieldGap,
        InkWell(
          onTap: _dobLeft ? _pickDob : null,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.only(bottom: 8),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFF9AA1AC)))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Date of Birth', style: TextStyle(fontSize: 13.5, color: Color(0xFF5F6673))),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: Text(_dob == null ? 'Select Date of Birth' : _fmt(_dob!),
                      style: TextStyle(
                          fontSize: 18,
                          height: 1.3,
                          color:
                              _dobLeft ? (_dob == null ? const Color(0xFF8A919C) : Js.ink) : const Color(0xFFA0A6B0))),
                ),
                Icon(Icons.calendar_today_outlined,
                    size: 20, color: _dobLeft ? const Color(0xFF8A919C) : const Color(0xFFC0C4CA)),
              ]),
            ]),
          ),
        ),
        _lockNote(_dobLeft),
      ],
    );
  }
}
