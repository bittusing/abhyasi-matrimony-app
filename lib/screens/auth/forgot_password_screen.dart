import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/auth_service.dart';
import '../../theme/colors.dart';
import '../../theme/js.dart';
import 'auth_ui.dart';
import '../../utils/password.dart';
import '../../utils/sms_otp.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  int _currentStep = 0; // 0: Phone, 1: OTP, 2: New Password
  bool _isLoading = false;
  bool _showPassword = false;
  String? _sentTo; // "OTP sent to your mobile number." or the masked email address
  String? _forgotPasswordToken;
  final AuthService _authService = AuthService();
  final SmsOtpListener _smsOtp = SmsOtpListener();
  String? _earlySmsCode; // read from the SMS before the OTP request finished

  @override
  void dispose() {
    _smsOtp.stop();
    _phoneController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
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

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.success,
      ),
    );
  }

  Future<void> _sendOtp() async {
    if (_phoneController.text.trim().isEmpty) {
      _showError('Please enter your mobile number');
      return;
    }

    final phoneNumber = _phoneController.text.trim().replaceAll(RegExp(r'\D'), '');
    if (phoneNumber.length < 5) {
      _showError('Please enter a valid mobile number');
      return;
    }

    setState(() => _isLoading = true);
    _earlySmsCode = null;
    // Listen before asking for the code so a quick SMS is not missed (Android only).
    _smsOtp.start(_onSmsCode);

    try {
      // Match webapp: GET /auth/forgetPassword/{phoneNumber}
      final response = await _authService.forgetPassword(phoneNumber);

      if (response.success && mounted) {
        setState(() {
          _isLoading = false;
          _currentStep = 1;
          _sentTo = response.message;
        });
        _showSuccess(response.message ?? 'OTP sent successfully!');
      } else {
        if (_currentStep != 1) _smsOtp.stop(); // a failed Resend keeps waiting for the earlier SMS
        setState(() => _isLoading = false);
        _showError(response.message ?? 'Failed to send OTP. Please try again.');
      }
    } catch (e) {
      if (_currentStep != 1) _smsOtp.stop();
      setState(() => _isLoading = false);
      String errorMsg = e.toString().replaceAll(RegExp(r'^Exception:\s*'), '');
      _showError(errorMsg.isNotEmpty ? errorMsg : 'Failed to send OTP. Please try again.');
    }
    final early = _earlySmsCode;
    _earlySmsCode = null;
    if (early != null) _onSmsCode(early);
  }

  /// The code read from the SMS fills the OTP box and verifies, as if Verify OTP was pressed.
  void _onSmsCode(String code) {
    if (!mounted) return;
    if (_isLoading) {
      _earlySmsCode = code;
      return;
    }
    if (_currentStep != 1 || _isLoading) return;
    setState(() => _otpController.text = code);
    _verifyOtp();
  }

  Future<void> _verifyOtp() async {
    if (_otpController.text.length != 6) {
      _showError('Please enter a valid 6-digit OTP');
      return;
    }

    final phoneNumber = _phoneController.text.trim().replaceAll(RegExp(r'\D'), '');
    setState(() => _isLoading = true);

    try {
      // Match webapp: POST /auth/verifyForgottenOTP
      final response = await _authService.verifyForgottenOtp(phoneNumber, _otpController.text);

      // Response structure: { code, status, message, token }
      final status = response['status']?.toString() ?? '';
      final token = response['token']?.toString();

      if (status == 'success' && token != null && token.isNotEmpty) {
        // Store the token temporarily (like webapp)
        _forgotPasswordToken = token;
        _smsOtp.stop();

        setState(() {
          _isLoading = false;
          _currentStep = 2;
        });
        _showSuccess(response['message']?.toString() ?? 'OTP verified successfully!');
      } else {
        setState(() => _isLoading = false);
        _showError(response['message']?.toString() ?? 'Invalid OTP. Please try again.');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      String errorMsg = e.toString().replaceAll(RegExp(r'^Exception:\s*'), '');
      _showError(errorMsg.isNotEmpty ? errorMsg : 'Invalid OTP. Please try again.');
    }
  }

  Future<void> _resetPassword() async {
    final passwordError = checkPassword(_newPasswordController.text);
    if (passwordError != null) {
      _showError(passwordError);
      return;
    }
    if (_newPasswordController.text != _confirmPasswordController.text) {
      _showError('Passwords do not match');
      return;
    }

    if (_forgotPasswordToken == null) {
      _showError('Session expired. Please start again.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await _authService.updateForgottenPassword(_newPasswordController.text, _forgotPasswordToken!);
      if (!mounted) return;
      _forgotPasswordToken = null;
      _showSuccess(response.message ?? 'Password updated successfully!');
      context.go('/login');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError(e.toString());
    }
  }

  void _back() {
    if (_currentStep == 0) {
      context.canPop() ? context.pop() : context.go('/login');
    } else {
      // From the OTP page go back to the number; from the password page start again.
      _smsOtp.stop();
      setState(() => _currentStep = 0);
    }
  }

  void _onButton() {
    if (_currentStep == 0) {
      _sendOtp();
    } else if (_currentStep == 1) {
      _verifyOtp();
    } else {
      _resetPassword();
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> fields;
    switch (_currentStep) {
      case 0:
        fields = [
          AuthField(
            controller: _phoneController,
            label: 'Mobile number',
            hint: '90000 00000',
            keyboardType: TextInputType.phone,
            autofocus: true,
            onSubmitted: (_) => _isLoading ? null : _sendOtp(),
          ),
          const SizedBox(height: 18),
          const Text("We'll send you a 6 digit OTP", style: TextStyle(fontSize: 15.5, color: Js.text)),
        ];
        break;
      case 1:
        fields = [
          AuthField(
            controller: _otpController,
            hint: '••••••',
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: 6,
            autofocus: true,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, letterSpacing: 14, fontWeight: FontWeight.w700, color: Js.ink),
            onSubmitted: (_) => _isLoading ? null : _verifyOtp(),
          ),
          const SizedBox(height: 18),
          Row(children: [
            GestureDetector(
              onTap: _isLoading
                  ? null
                  : () {
                      _smsOtp.stop();
                      setState(() => _currentStep = 0);
                    },
              child: const Text('Change number', style: Js.link),
            ),
            const Spacer(),
            GestureDetector(
              onTap: _isLoading ? null : _sendOtp,
              child: const Text('Resend OTP', style: Js.link),
            ),
          ]),
        ];
        break;
      default:
        fields = [
          AuthField(
            controller: _newPasswordController,
            label: 'New password',
            hint: 'New password',
            obscure: !_showPassword,
            autofocus: true,
            suffix: EyeButton(!_showPassword, () => setState(() => _showPassword = !_showPassword)),
          ),
          const SizedBox(height: 8),
          const Text('At least 8 characters, with a letter and a number', style: Js.small),
          const SizedBox(height: 18),
          AuthField(
            controller: _confirmPasswordController,
            label: 'Confirm password',
            hint: 'Confirm password',
            obscure: !_showPassword,
            onSubmitted: (_) => _isLoading ? null : _resetPassword(),
          ),
        ];
    }

    return PopScope(
      canPop: _currentStep == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AuthPage(
        heading: _getStepTitle(),
        subtitle: _getStepSubtitle(),
        progress: StepBar(_currentStep + 1, 3),
        onBack: _back,
        buttonLabel: _getButtonText(),
        busy: _isLoading,
        onButton: _onButton,
        footer: _currentStep == 0
            ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('Remember your password? ', style: TextStyle(fontSize: 15, color: Js.text)),
                GestureDetector(
                  onTap: () => context.go('/login'),
                  child:
                      const Text('Login', style: TextStyle(fontSize: 15, color: Js.red, fontWeight: FontWeight.w700)),
                ),
              ])
            : null,
        children: fields,
      ),
    );
  }

  String _getStepTitle() {
    switch (_currentStep) {
      case 0:
        return 'Forgot your password?';
      case 1:
        return 'Enter the OTP';
      case 2:
        return 'Set a new password';
      default:
        return '';
    }
  }

  String _getStepSubtitle() {
    switch (_currentStep) {
      case 0:
        return 'Enter your registered mobile number. We will send you an OTP to verify it is you.';
      case 1:
        return '${_sentTo ?? 'OTP sent to your mobile number.'} Enter the 6-digit code. It is valid for 10 minutes.';
      case 2:
        return 'You will log in with your mobile number and this new password.';
      default:
        return '';
    }
  }

  String _getButtonText() {
    switch (_currentStep) {
      case 0:
        return 'Send OTP';
      case 1:
        return 'Verify OTP';
      case 2:
        return 'Reset password';
      default:
        return '';
    }
  }
}
