import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../services/settings_service.dart';
import '../../utils/password.dart';
import '../../utils/sms_otp.dart';
import '../../theme/colors.dart';
import '../../theme/js.dart';
import 'auth_ui.dart';

class CountryCode {
  final String code;
  final String dialCode;
  final String name;

  CountryCode({
    required this.code,
    required this.dialCode,
    required this.name,
  });
}

// Match webapp country codes list
final List<CountryCode> countryCodes = [
  CountryCode(code: 'IN', dialCode: '+91', name: 'India'),
  CountryCode(code: 'US', dialCode: '+1', name: 'United States'),
  CountryCode(code: 'GB', dialCode: '+44', name: 'United Kingdom'),
  CountryCode(code: 'CA', dialCode: '+1', name: 'Canada'),
  CountryCode(code: 'AU', dialCode: '+61', name: 'Australia'),
  CountryCode(code: 'DE', dialCode: '+49', name: 'Germany'),
  CountryCode(code: 'FR', dialCode: '+33', name: 'France'),
  CountryCode(code: 'IT', dialCode: '+39', name: 'Italy'),
  CountryCode(code: 'ES', dialCode: '+34', name: 'Spain'),
  CountryCode(code: 'NL', dialCode: '+31', name: 'Netherlands'),
  CountryCode(code: 'BE', dialCode: '+32', name: 'Belgium'),
  CountryCode(code: 'CH', dialCode: '+41', name: 'Switzerland'),
  CountryCode(code: 'AT', dialCode: '+43', name: 'Austria'),
  CountryCode(code: 'SE', dialCode: '+46', name: 'Sweden'),
  CountryCode(code: 'NO', dialCode: '+47', name: 'Norway'),
  CountryCode(code: 'DK', dialCode: '+45', name: 'Denmark'),
  CountryCode(code: 'FI', dialCode: '+358', name: 'Finland'),
  CountryCode(code: 'PL', dialCode: '+48', name: 'Poland'),
  CountryCode(code: 'PT', dialCode: '+351', name: 'Portugal'),
  CountryCode(code: 'GR', dialCode: '+30', name: 'Greece'),
  CountryCode(code: 'IE', dialCode: '+353', name: 'Ireland'),
  CountryCode(code: 'NZ', dialCode: '+64', name: 'New Zealand'),
  CountryCode(code: 'SG', dialCode: '+65', name: 'Singapore'),
  CountryCode(code: 'MY', dialCode: '+60', name: 'Malaysia'),
  CountryCode(code: 'AE', dialCode: '+971', name: 'UAE'),
  CountryCode(code: 'SA', dialCode: '+966', name: 'Saudi Arabia'),
  CountryCode(code: 'QA', dialCode: '+974', name: 'Qatar'),
  CountryCode(code: 'KW', dialCode: '+965', name: 'Kuwait'),
  CountryCode(code: 'BH', dialCode: '+973', name: 'Bahrain'),
  CountryCode(code: 'OM', dialCode: '+968', name: 'Oman'),
  CountryCode(code: 'JP', dialCode: '+81', name: 'Japan'),
  CountryCode(code: 'KR', dialCode: '+82', name: 'South Korea'),
  CountryCode(code: 'CN', dialCode: '+86', name: 'China'),
  CountryCode(code: 'HK', dialCode: '+852', name: 'Hong Kong'),
  CountryCode(code: 'TW', dialCode: '+886', name: 'Taiwan'),
  CountryCode(code: 'TH', dialCode: '+66', name: 'Thailand'),
  CountryCode(code: 'ID', dialCode: '+62', name: 'Indonesia'),
  CountryCode(code: 'PH', dialCode: '+63', name: 'Philippines'),
  CountryCode(code: 'VN', dialCode: '+84', name: 'Vietnam'),
  CountryCode(code: 'BD', dialCode: '+880', name: 'Bangladesh'),
  CountryCode(code: 'PK', dialCode: '+92', name: 'Pakistan'),
  CountryCode(code: 'LK', dialCode: '+94', name: 'Sri Lanka'),
  CountryCode(code: 'NP', dialCode: '+977', name: 'Nepal'),
  CountryCode(code: 'BT', dialCode: '+975', name: 'Bhutan'),
  CountryCode(code: 'MV', dialCode: '+960', name: 'Maldives'),
  CountryCode(code: 'AF', dialCode: '+93', name: 'Afghanistan'),
  CountryCode(code: 'MM', dialCode: '+95', name: 'Myanmar'),
  CountryCode(code: 'KH', dialCode: '+855', name: 'Cambodia'),
  CountryCode(code: 'LA', dialCode: '+856', name: 'Laos'),
  CountryCode(code: 'MN', dialCode: '+976', name: 'Mongolia'),
  CountryCode(code: 'RU', dialCode: '+7', name: 'Russia'),
  CountryCode(code: 'TR', dialCode: '+90', name: 'Turkey'),
  CountryCode(code: 'IL', dialCode: '+972', name: 'Israel'),
  CountryCode(code: 'EG', dialCode: '+20', name: 'Egypt'),
  CountryCode(code: 'ZA', dialCode: '+27', name: 'South Africa'),
  CountryCode(code: 'BR', dialCode: '+55', name: 'Brazil'),
  CountryCode(code: 'MX', dialCode: '+52', name: 'Mexico'),
  CountryCode(code: 'AR', dialCode: '+54', name: 'Argentina'),
  CountryCode(code: 'CL', dialCode: '+56', name: 'Chile'),
  CountryCode(code: 'CO', dialCode: '+57', name: 'Colombia'),
  CountryCode(code: 'PE', dialCode: '+51', name: 'Peru'),
  CountryCode(code: 'VE', dialCode: '+58', name: 'Venezuela'),
];

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _otpController = TextEditingController();

  String _selectedCountryCode = '+91';
  String _autoOtp = ''; // Auto-fill OTP for non-+91 country codes
  bool _showPassword = false;
  bool _showConfirmPassword = false;
  bool _agreeToTerms = false;
  // Set once the phone number is verified
  String? _verifiedPhone;
  String? _verifiedToken;
  String? _verifiedId;
  bool _isSubmitting = false;
  bool _isVerifying = false;
  final AuthService _authService = AuthService();
  final SmsOtpListener _smsOtp = SmsOtpListener();
  String? _earlySmsCode; // read from the SMS before the OTP request finished

  @override
  void dispose() {
    _smsOtp.stop();
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  bool _validateForm() {
    if (_fullNameController.text.trim().isEmpty) {
      _showError('Please enter your full name');
      return false;
    }
    if (_emailController.text.trim().isEmpty || !_emailController.text.contains('@')) {
      _showError('Please enter a valid email');
      return false;
    }
    // Validate country code (required)
    if (_selectedCountryCode.isEmpty) {
      _showError('Please select a country code');
      return false;
    }
    final digits = _phoneController.text.replaceAll(RegExp(r'\D'), '').length;
    if (_selectedCountryCode == '+91' ? digits != 10 : digits < 5 || digits > 15) {
      _showError('Please enter a valid mobile number');
      return false;
    }
    final passwordError = checkPassword(_passwordController.text);
    if (passwordError != null) {
      _showError(passwordError);
      return false;
    }
    if (_passwordController.text != _confirmPasswordController.text) {
      _showError('Passwords do not match');
      return false;
    }
    if (!_agreeToTerms) {
      _showError('Please agree to the Privacy Policy and Terms & Conditions');
      return false;
    }
    return true;
  }

  /// Opens the policy inside the app (the same text as the website, edited in the admin panel).
  void _openLegal(String route) => context.push(route);

  void _showError(String message) {
    if (!mounted) return;

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      // If context is invalid, just print the error
      print('Error showing snackbar: $e');
      print('Error message: $message');
    }
  }

  Future<void> _handleRegister() async {
    if (!_validateForm()) return;

    // Extract phone number (remove non-digits)
    final phoneNumber = _phoneController.text.trim().replaceAll(RegExp(r'\D'), '');
    if (_verifiedPhone == phoneNumber) return _handleVerifyOtp();

    setState(() => _isSubmitting = true);
    _earlySmsCode = null;
    // Listen before asking for the code so a quick SMS is not missed (Android only).
    _smsOtp.start(_onSmsCode);

    try {
      // Match webapp: generateOtp with extension (not countryCode)
      final response = await _authService.generateOtp(phoneNumber, _selectedCountryCode);

      if (response.success && mounted) {
        // Auto-fill OTP if country code is not +91 and OTP is returned in response (like webapp)
        if (_selectedCountryCode != '+91' && response.data != null) {
          // Check if response.data contains otp field
          final responseData = response.data;
          if (responseData is Map<String, dynamic> && responseData['otp'] != null) {
            setState(() {
              _autoOtp = responseData['otp'].toString();
            });
          } else {
            setState(() {
              _autoOtp = '';
            });
          }
        } else {
          setState(() {
            _autoOtp = '';
          });
        }

        // The code came back in the response, no SMS to wait for
        if (_autoOtp.isNotEmpty) _smsOtp.stop();

        // Show alert with WhatsApp number (like webapp)
        _showSuccess('OTP sent to your mobile number');
        _showAlertDialog();
      } else {
        if (_step != 3) _smsOtp.stop(); // a failed Resend keeps waiting for the earlier SMS
        _showError(response.message ?? 'Failed to send OTP');
      }
    } catch (e) {
      if (_step != 3) _smsOtp.stop();
      // Extract error message (remove "API 400: " prefix like webapp)
      String errorMsg = e.toString().replaceAll(RegExp(r'^Exception:\s*'), '');
      errorMsg = errorMsg.replaceAll(RegExp(r'^API\s+\d+:\s*'), '').trim();
      if (errorMsg.isEmpty || errorMsg == 'Bad Request' || errorMsg == 'Unknown error') {
        errorMsg = 'Failed to send OTP';
      }
      _showError(errorMsg);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
    final early = _earlySmsCode;
    _earlySmsCode = null;
    if (early != null) _onSmsCode(early);
  }

  void _handleAlertConfirm() {
    // Open OTP modal after alert is confirmed (like webapp)
    // Auto-fill OTP if available (for non-+91 country codes)
    if (_autoOtp.isNotEmpty) {
      _otpController.text = _autoOtp;
    }
    _displayOtpDialog();
  }

  /// The code read from the SMS fills the OTP box and verifies, as if Verify & Continue was pressed.
  void _onSmsCode(String code) {
    if (!mounted) return;
    if (_isSubmitting) {
      _earlySmsCode = code;
      return;
    }
    if (_step != 3 || _isVerifying) return;
    setState(() => _otpController.text = code);
    _handleVerifyOtp();
  }

  Future<void> _handleVerifyOtp() async {
    if (_otpController.text.length != 6) {
      _showError('Please enter a valid 6-digit OTP');
      return;
    }

    final phoneNumber = _phoneController.text.trim().replaceAll(RegExp(r'\D'), '');
    setState(() => _isVerifying = true);

    try {
      // A verified code works only once. If creating the account failed (for example because of the
      // email address), the next try continues with the same verification.
      if (_verifiedPhone != phoneNumber) {
        final response = await _authService.verifyOtp(phoneNumber, _otpController.text);
        if (response.token == null) {
          throw ApiException(response.message ?? 'OTP verification failed');
        }
        _verifiedPhone = phoneNumber;
        _verifiedToken = response.token;
        _verifiedId = response.userId;
      }
      if (!mounted) return;
      await context.read<AuthProvider>().signUp(
            token: _verifiedToken!,
            userId: _verifiedId,
            name: _fullNameController.text.trim(),
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      if (mounted) context.go('/personal-details');
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _showCountryCodePicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Select Country Code',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      shrinkWrap: true,
                      itemCount: countryCodes.length,
                      itemBuilder: (context, index) {
                        final country = countryCodes[index];
                        return ListTile(
                          title: Text('${country.name} (${country.dialCode})'),
                          trailing: _selectedCountryCode == country.dialCode
                              ? const Icon(Icons.check, color: AppColors.primary)
                              : null,
                          onTap: () {
                            setState(() => _selectedCountryCode = country.dialCode);
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Step 0 mobile, 1 name and email, 2 password, 3 OTP.
  int _step = 0;

  bool _stepValid(int step, {bool report = false}) {
    void err(String m) {
      if (report) _showError(m);
    }

    if (step == 0) {
      final digits = _phoneController.text.replaceAll(RegExp(r'\D'), '').length;
      final ok = _selectedCountryCode == '+91' ? digits == 10 : digits >= 5 && digits <= 15;
      if (!ok) err('Please enter a valid mobile number');
      return ok;
    }
    if (step == 1) {
      if (_fullNameController.text.trim().isEmpty) {
        err('Please enter your full name');
        return false;
      }
      if (_emailController.text.trim().isEmpty || !_emailController.text.contains('@')) {
        err('Please enter a valid email');
        return false;
      }
      return true;
    }
    if (step == 2) {
      final pe = checkPassword(_passwordController.text);
      if (pe != null) {
        err(pe);
        return false;
      }
      if (_passwordController.text != _confirmPasswordController.text) {
        err('Passwords do not match');
        return false;
      }
      if (!_agreeToTerms) {
        err('Please agree to the Privacy Policy and Terms & Conditions');
        return false;
      }
      return true;
    }
    return _otpController.text.trim().length == 6;
  }

  /// The button turns on once the page is filled in; the checks run when it is pressed.
  bool _filled() {
    switch (_step) {
      case 0:
        return _phoneController.text.replaceAll(RegExp(r'\D'), '').length >= 5;
      case 1:
        return _fullNameController.text.trim().isNotEmpty && _emailController.text.trim().isNotEmpty;
      case 2:
        return _passwordController.text.isNotEmpty && _confirmPasswordController.text.isNotEmpty;
      default:
        return _otpController.text.trim().length == 6;
    }
  }

  void _next() {
    if (!_stepValid(_step, report: true)) return;
    if (_step < 2) {
      setState(() => _step++);
    } else if (_step == 2) {
      _handleRegister();
    } else {
      _handleVerifyOtp();
    }
  }

  void _back() {
    if (_step == 0) {
      context.canPop() ? context.pop() : context.go('/welcome');
    } else {
      if (_step == 3) _smsOtp.stop();
      setState(() => _step--);
    }
  }

  @override
  Widget build(BuildContext context) {
    void refresh(_) => setState(() {});
    final busy = _isSubmitting || _isVerifying;
    final pages = <Widget>[];
    late String heading;
    String? subtitle;
    String button = 'Continue';

    switch (_step) {
      case 0:
        heading = "What's your mobile number?";
        subtitle = 'We verify phone numbers to keep our platform secure and ensure genuine connections';
        pages.addAll([
          Row(children: [
            CountryBox(_selectedCountryCode, onTap: _showCountryCodePicker),
            const SizedBox(width: 10),
            Expanded(
              child: AuthField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                autofocus: true,
                onChanged: refresh,
                onSubmitted: (_) => _next(),
              ),
            ),
          ]),
          const SizedBox(height: 18),
          const Text("We'll send you a 6 digit OTP", style: TextStyle(fontSize: 15.5, color: Js.text)),
        ]);
        break;
      case 1:
        heading = 'Tell us about yourself';
        subtitle = 'Your name is shown on your profile. Your email stays private.';
        pages.addAll([
          AuthField(
            controller: _fullNameController,
            label: 'Full name',
            hint: 'Full name',
            capitalization: TextCapitalization.words,
            autofocus: true,
            onChanged: refresh,
          ),
          const SizedBox(height: 18),
          AuthField(
            controller: _emailController,
            label: 'Email ID',
            hint: 'Email ID',
            keyboardType: TextInputType.emailAddress,
            onChanged: refresh,
            onSubmitted: (_) => _next(),
          ),
        ]);
        break;
      case 2:
        heading = 'Create a password';
        subtitle = 'You will log in with your mobile number and this password';
        button = 'Get OTP';
        pages.addAll([
          AuthField(
            controller: _passwordController,
            label: 'Password',
            hint: 'Password',
            obscure: !_showPassword,
            onChanged: refresh,
            suffix: EyeButton(!_showPassword, () => setState(() => _showPassword = !_showPassword)),
          ),
          const SizedBox(height: 8),
          const Text('At least 8 characters, with a letter and a number', style: Js.small),
          const SizedBox(height: 18),
          AuthField(
            controller: _confirmPasswordController,
            label: 'Confirm password',
            hint: 'Confirm password',
            obscure: !_showConfirmPassword,
            onChanged: refresh,
            suffix:
                EyeButton(!_showConfirmPassword, () => setState(() => _showConfirmPassword = !_showConfirmPassword)),
          ),
          const SizedBox(height: 18),
          InkWell(
            onTap: () => setState(() => _agreeToTerms = !_agreeToTerms),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Checkbox(
                value: _agreeToTerms,
                activeColor: Js.red,
                visualDensity: VisualDensity.compact,
                onChanged: (v) => setState(() => _agreeToTerms = v ?? false),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text.rich(TextSpan(style: const TextStyle(fontSize: 14.5, color: Js.text), children: [
                    const TextSpan(text: 'I agree to the '),
                    WidgetSpan(
                        child: GestureDetector(
                            onTap: () => _openLegal('/privacy'),
                            child: const Text('Privacy Policy',
                                style: TextStyle(fontSize: 14.5, color: Js.red, fontWeight: FontWeight.w600)))),
                    const TextSpan(text: ' and '),
                    WidgetSpan(
                        child: GestureDetector(
                            onTap: () => _openLegal('/terms'),
                            child: const Text('Terms & Conditions',
                                style: TextStyle(fontSize: 14.5, color: Js.red, fontWeight: FontWeight.w600)))),
                  ])),
                ),
              ),
            ]),
          ),
        ]);
        break;
      default:
        heading = 'Enter the OTP';
        subtitle = 'Sent to $_selectedCountryCode ${_phoneController.text.trim()}';
        button = 'Verify & Continue';
        pages.addAll([
          AuthField(
            controller: _otpController,
            hint: '••••••',
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: 6,
            autofocus: true,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, letterSpacing: 14, fontWeight: FontWeight.w700, color: Js.ink),
            onChanged: refresh,
            onSubmitted: (_) => _next(),
          ),
          const SizedBox(height: 18),
          Row(children: [
            GestureDetector(
              onTap: busy
                  ? null
                  : () {
                      _smsOtp.stop();
                      setState(() => _step = 0);
                    },
              child: const Text('Change number', style: Js.link),
            ),
            const Spacer(),
            GestureDetector(
              onTap: busy ? null : _handleRegister,
              child: const Text('Resend OTP', style: Js.link),
            ),
          ]),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Js.greyBg, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Icon(Icons.support_agent, color: Js.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Need help? WhatsApp or call ${SettingsService.settings.value.supportPhone}',
                    style: const TextStyle(fontSize: 14, color: Js.text)),
              ),
            ]),
          ),
        ]);
    }

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AuthPage(
        heading: heading,
        subtitle: subtitle,
        progress: StepBar(_step + 1, 4),
        onBack: _back,
        buttonLabel: button,
        busy: busy,
        onButton: _filled() ? _next : null,
        footer: _step == 0
            ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('Already have an account? ', style: TextStyle(fontSize: 15, color: Js.text)),
                GestureDetector(
                  onTap: () => context.pushReplacement('/login'),
                  child:
                      const Text('Login', style: TextStyle(fontSize: 15, color: Js.red, fontWeight: FontWeight.w700)),
                ),
              ])
            : null,
        children: pages,
      ),
    );
  }

  /// After the OTP is sent the OTP page opens (the website shows the same help number first).
  void _showAlertDialog() => _handleAlertConfirm();

  void _displayOtpDialog() => setState(() => _step = 3);
}
