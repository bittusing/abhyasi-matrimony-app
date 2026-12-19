import 'package:abhyasi_matrimony/utils/sms_otp.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('extractOtp', () {
    test('reads the 6-digit code from the OTP SMS', () {
      expect(extractOtp('Your OTP for Abhyasi Matrimony is 482913. Do not share'), '482913');
      expect(extractOtp('482913 is your code'), '482913');
      expect(extractOtp('Code:123456'), '123456');
    });

    test('takes the first 6-digit number only', () {
      expect(extractOtp('OTP 111222, valid for 10 minutes. Ref 333444'), '111222');
    });

    test('skips longer numbers such as phone numbers', () {
      expect(extractOtp('Call 9000012345 for help. Your OTP is 765432'), '765432');
    });

    test('no code gives null', () {
      expect(extractOtp('Welcome to Abhyasi Matrimony'), isNull);
      expect(extractOtp('Your code is 1234'), isNull);
      expect(extractOtp(''), isNull);
      expect(extractOtp(null), isNull);
    });
  });
}
