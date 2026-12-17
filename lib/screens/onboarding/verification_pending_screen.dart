import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../theme/js.dart';
import '../../providers/auth_provider.dart';

class VerificationPendingScreen extends StatelessWidget {
  const VerificationPendingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: const BoxDecoration(color: Js.redSoft, shape: BoxShape.circle),
                    child: const Icon(Icons.verified_user_outlined, size: 56, color: Js.red),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Verification Pending',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Js.ink, height: 1.2),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Your ID is under verification. It might take 15 to 20 days for verification. You can use the services once it is verified.',
                    style: TextStyle(fontSize: 16, color: Js.muted, height: 1.4),
                    textAlign: TextAlign.center,
                  ),
                ]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: JsButton(
              'Back to Login',
              onPressed: () async {
                // Logout user first
                final authProvider = Provider.of<AuthProvider>(context, listen: false);
                await authProvider.logout();
                // Then navigate to login
                if (context.mounted) {
                  context.go('/login');
                }
              },
            ),
          ),
        ]),
      ),
    );
  }
}
