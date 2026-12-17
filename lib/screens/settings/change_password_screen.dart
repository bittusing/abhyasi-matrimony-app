import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../theme/colors.dart';
import '../../utils/password.dart';
import '../../services/auth_service.dart';
import '../../member/widgets/js_form.dart';
import '../../theme/js.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _showCurrentPassword = false;
  bool _showNewPassword = false;
  bool _showConfirmPassword = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleChangePassword() async {
    if (!_formKey.currentState!.validate()) return;

    if (_newPasswordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New password and confirmation must match.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authService = AuthService();
      final response = await authService.changePassword(
        _currentPasswordController.text,
        _newPasswordController.text,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.message ?? 'Password updated successfully.'),
            backgroundColor: AppColors.success,
          ),
        );
        _currentPasswordController.clear();
        _newPasswordController.clear();
        _confirmPasswordController.clear();
        if (Navigator.canPop(context)) {
          context.pop();
        } else {
          context.go('/');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('API ', '')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _back() {
    if (Navigator.canPop(context)) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    required bool visible,
    required VoidCallback onToggle,
    required FormFieldValidator<String> validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: !visible,
      validator: validator,
      style: const TextStyle(fontSize: 18, color: Js.ink, height: 1.3),
      decoration: InputDecoration(
        labelText: label,

        suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 36),
        suffixIcon: IconButton(
          visualDensity: VisualDensity.compact,
          splashRadius: 20,
          icon: Icon(
            visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            size: 22,
            color: const Color(0xFF8A919C),
          ),
          onPressed: onToggle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return JsEditFrame(
      title: 'Change Password',
      formKey: _formKey,
      onBack: _back,
      onSave: _handleChangePassword,
      saving: _isLoading,
      children: [
        const Text('Enter your current password and new password.', style: Js.body),
        const SizedBox(height: 28),
        _passwordField(
          controller: _currentPasswordController,
          label: 'Current Password',
          visible: _showCurrentPassword,
          onToggle: () => setState(() => _showCurrentPassword = !_showCurrentPassword),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter current password';
            }
            return null;
          },
        ),
        jsFieldGap,
        _passwordField(
          controller: _newPasswordController,
          label: 'New Password',
          visible: _showNewPassword,
          onToggle: () => setState(() => _showNewPassword = !_showNewPassword),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter new password';
            }
            return checkPassword(value);
          },
        ),
        jsFieldGap,
        _passwordField(
          controller: _confirmPasswordController,
          label: 'Confirm New Password',
          visible: _showConfirmPassword,
          onToggle: () => setState(() => _showConfirmPassword = !_showConfirmPassword),
          validator: (value) {
            if (value != _newPasswordController.text) {
              return 'Passwords do not match';
            }
            return null;
          },
        ),
      ],
    );
  }
}
