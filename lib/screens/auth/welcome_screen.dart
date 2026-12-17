import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../theme/js.dart';

/// First screen for members who are not signed in: brand colour, name, and two choices.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final white = FilledButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: Js.ink,
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Js.red,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 56),
                  Center(
                    child: Container(
                      width: 132,
                      height: 132,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(colors: [Color(0xFFFFF7E0), Color(0xFFF6DCA6)]),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6)),
                        ],
                      ),
                      child: Image.asset('assets/images/brand/emblem.png'),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Abhyasi Matrimony',
                            style: TextStyle(
                                fontFamily: 'serif',
                                fontSize: 32,
                                color: Colors.white,
                                fontWeight: FontWeight.w600)),
                        SizedBox(width: 4),
                        Icon(Icons.favorite, color: Colors.white, size: 18),
                      ]),
                  const SizedBox(height: 14),
                  const Text('A MATRIMONY FOR\nHEARTFULNESS ABHYASIS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          letterSpacing: 3,
                          height: 1.4,
                          fontWeight: FontWeight.w500)),
                  const Spacer(),
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                        style: white,
                        onPressed: () => context.push('/login'),
                        child: const Text('Login with Mobile Number')),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 56,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white, width: 1.6),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      onPressed: () => context.push('/register'),
                      child: const Text('Register Free'),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Center(
                    child: GestureDetector(
                      onTap: () => context.push('/forgot-password'),
                      child: const Text('Forgot password?',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                              decorationColor: Colors.white)),
                    ),
                  ),
                  const SizedBox(height: 40),
                  Text.rich(
                    TextSpan(
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12.5, height: 1.4),
                        children: [
                          const TextSpan(
                              text: 'By continuing, you agree to our '),
                          _link(context, 'Terms & Conditions', '/terms'),
                          const TextSpan(text: ' and '),
                          _link(context, 'Privacy Policy', '/privacy'),
                        ]),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                ]),
          ),
        ),
      ),
    );
  }

  TextSpan _link(BuildContext context, String text, String path) => TextSpan(
        text: text,
        recognizer: TapGestureRecognizer()..onTap = () => context.push(path),
        style: const TextStyle(
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.underline,
            decorationColor: Colors.white),
      );
}
