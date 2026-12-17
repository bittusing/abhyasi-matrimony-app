import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_client.dart';

/// Support contact details. They are set in the admin panel.
class SiteSettings {
  final String supportEmail;
  final String supportPhone;

  const SiteSettings({
    this.supportEmail = 'connectinghearts.helpdesk@gmail.com',
    this.supportPhone = '+91-9450312512',
  });

  Uri get emailUri => Uri(scheme: 'mailto', path: supportEmail);
  Uri get phoneUri =>
      Uri(scheme: 'tel', path: supportPhone.replaceAll(RegExp(r'[^\d+]'), ''));
}

class SettingsService {
  static const _emailKey = 'supportEmail';
  static const _phoneKey = 'supportPhone';

  /// Widgets listen to this, so a change in the admin panel shows up everywhere.
  static final ValueNotifier<SiteSettings> settings =
      ValueNotifier(const SiteSettings());

  /// Shows the details from the last visit at once, then asks the server for new ones.
  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString(_emailKey);
      final phone = prefs.getString(_phoneKey);
      if (email != null && phone != null) {
        settings.value = SiteSettings(supportEmail: email, supportPhone: phone);
      }
      final response = await ApiClient().get<Map<String, dynamic>>('/settings');
      final data = (response['data'] ?? response) as Map<String, dynamic>;
      final fresh = SiteSettings(
        supportEmail: data['supportEmail'] ?? settings.value.supportEmail,
        supportPhone: data['supportPhone'] ?? settings.value.supportPhone,
      );
      settings.value = fresh;
      await prefs.setString(_emailKey, fresh.supportEmail);
      await prefs.setString(_phoneKey, fresh.supportPhone);
    } catch (_) {
      // The saved or built-in details stay in place
    }
  }
}
