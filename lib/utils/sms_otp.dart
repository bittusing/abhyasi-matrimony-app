import 'package:flutter/foundation.dart';
import 'package:smart_auth/smart_auth.dart';

/// The first stand-alone 6-digit number in an SMS, or null when there is none.
/// "Your OTP for Abhyasi Matrimony is 482913. Do not share" gives 482913.
String? extractOtp(String? sms) {
  if (sms == null) return null;
  return RegExp(r'(?<!\d)\d{6}(?!\d)').firstMatch(sms)?.group(0);
}

/// Reads the OTP from the incoming SMS on Android with the SMS User Consent API: Android asks the
/// user once ("Allow ... to read this message?") and then the code is handed to the app. It needs no
/// SMS permission and no app hash in the text, so the DLT template stays as it is.
/// On iOS and the web this does nothing (the keyboard offers the code through autofillHints).
class SmsOtpListener {
  int _run = 0;

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Starts waiting for the next SMS (for up to 5 minutes). Starting again replaces the earlier wait,
  /// so call it before every Send / Resend OTP. [onCode] runs once with the 6-digit code; a Deny tap,
  /// a missing Play services or an SMS without a code is ignored and the user types the code.
  void start(void Function(String code) onCode) {
    if (!supported) return;
    final run = ++_run;
    SmartAuth.instance.getSmsWithUserConsentApi().then((result) {
      if (run != _run || !result.isSuccess) return;
      final code = extractOtp(result.data?.sms);
      if (code == null) return;
      _run++;
      onCode(code);
    }).catchError((Object e) {
      debugPrint('SMS OTP listener: $e');
    });
  }

  /// Stops waiting (screen or step left, code typed by hand).
  void stop() {
    if (!supported) return;
    _run++;
    SmartAuth.instance.removeUserConsentApiListener().catchError((Object e) {
      debugPrint('SMS OTP listener: $e');
      return const SmartAuthResult<void>.canceled();
    });
  }
}
