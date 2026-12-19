import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../navigation/deep_links.dart';
import '../../providers/auth_provider.dart';
import '../../theme/colors.dart';
import '../../theme/js.dart';
import 'auth_ui.dart';
import '../../utils/screen_routes.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final result = await authProvider.login(
      _phoneController.text.replaceAll(RegExp(r'\D'), ''),
      _passwordController.text,
    );

    if (result['success'] == true && mounted) {
      context.go(DeepLinks.landing(routeForScreen(result['screenName'] as String?)));
    } else if (mounted && authProvider.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authProvider.error!),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final ready =
        _phoneController.text.replaceAll(RegExp(r'\D'), '').length >= 5 && _passwordController.text.isNotEmpty;

    return Form(
      key: _formKey,
      child: AuthPage(
        heading: 'Login to your account',
        subtitle: 'Use the mobile number and password you registered with',
        onBack: () => context.canPop() ? context.pop() : context.go('/welcome'),
        buttonLabel: 'Login',
        busy: authProvider.isLoading,
        onButton: ready ? _handleLogin : null,
        footer: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('New here? ', style: TextStyle(fontSize: 15, color: Js.text)),
          GestureDetector(
            onTap: () => context.pushReplacement('/register'),
            child:
                const Text('Register Free', style: TextStyle(fontSize: 15, color: Js.red, fontWeight: FontWeight.w700)),
          ),
        ]),
        children: [
          AuthField(
            controller: _phoneController,
            label: 'Mobile number',
            hint: 'Mobile number',
            keyboardType: TextInputType.phone,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          AuthField(
            controller: _passwordController,
            label: 'Password',
            hint: 'Password',
            obscure: _obscurePassword,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => ready ? _handleLogin() : null,
            suffix: EyeButton(_obscurePassword, () => setState(() => _obscurePassword = !_obscurePassword)),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              onTap: () => context.push('/forgot-password'),
              child: const Text('Forgot password?', style: Js.link),
            ),
          ),
        ],
      ),
    );
  }
}
