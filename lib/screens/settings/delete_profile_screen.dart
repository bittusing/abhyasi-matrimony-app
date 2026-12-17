import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../theme/colors.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../member/widgets/js_form.dart';
import '../../theme/js.dart';

class DeleteProfileScreen extends StatefulWidget {
  const DeleteProfileScreen({super.key});

  @override
  State<DeleteProfileScreen> createState() => _DeleteProfileScreenState();
}

class _DeleteProfileScreenState extends State<DeleteProfileScreen> {
  final _reasonController = TextEditingController();
  final _commentController = TextEditingController();
  bool _isDeleting = false;
  int? _selectedReason;
  bool _confirmed = false;

  final List<Map<String, dynamic>> _reasons = [
    {'id': 1, 'label': 'I found my match on Abhyasi Matrimony'},
    {'id': 2, 'label': 'I found my match elsewhere'},
    {'id': 3, 'label': 'I am unhappy with services'},
    {'id': 4, 'label': 'Marry later / create profile later'},
    {'id': 5, 'label': 'I have to do some changes in my profile'},
    {'id': 6, 'label': 'Privacy issues'},
    {'id': 7, 'label': 'Other reasons'},
  ];

  @override
  void dispose() {
    _reasonController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.error,
      ),
    );
  }

  Future<void> _deleteProfile() async {
    if (!_confirmed) {
      _showError('Please confirm that you want to delete your profile');
      return;
    }

    if (_selectedReason == null) {
      _showError('Please select a reason before continuing');
      return;
    }

    setState(() => _isDeleting = true);

    try {
      final authService = AuthService();
      await authService.deleteProfile(
        reasonForDeletion: _selectedReason!,
        deletionComment: _commentController.text.trim().isNotEmpty
            ? _commentController.text.trim()
            : 'No additional details provided.',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile deleted successfully!'),
            backgroundColor: AppColors.success,
          ),
        );
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        await authProvider.logout();
        if (!mounted) return;
        context.go('/welcome');
      }
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: jsFormTheme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: Js.ink),
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                context.go('/');
              }
            },
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            const Text('Delete Profile', style: Js.h1),
            const SizedBox(height: 10),
            const Text(
              'This action cannot be undone. All your data, matches, and conversations will be permanently deleted.',
              style: TextStyle(fontSize: 15, color: Js.muted, height: 1.4),
            ),
            const SizedBox(height: 28),
            const Text(
              'Why are you deleting your profile?',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Js.ink),
            ),
            const SizedBox(height: 6),
            ..._reasons.map((reason) {
              final on = _selectedReason == reason['id'];
              return InkWell(
                onTap: () => setState(() => _selectedReason = reason['id']),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      Icon(
                        on ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                        color: on ? Js.red : const Color(0xFF9AA1AC),
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          reason['label'],
                          style: TextStyle(
                            fontSize: 16,
                            color: on ? Js.ink : Js.text,
                            fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 22),
            JsTextField(
              controller: _commentController,
              label: 'Additional comments (optional)',
              hint: 'Share any feedback that could help us improve.',
              maxLines: 3,
              maxLength: 300,
            ),
            const SizedBox(height: 14),
            InkWell(
              onTap: () => setState(() => _confirmed = !_confirmed),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: _confirmed,
                      onChanged: (value) => setState(() => _confirmed = value ?? false),
                      activeColor: Js.red,
                      side: const BorderSide(color: Color(0xFF9AA1AC), width: 1.6),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'I understand that this action is irreversible and all my data will be permanently deleted.',
                      style: TextStyle(fontSize: 14, color: Js.text, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
            child: JsButton(
              'Delete My Profile',
              busy: _isDeleting,
              onPressed: _deleteProfile,
            ),
          ),
        ),
      ),
    );
  }
}
