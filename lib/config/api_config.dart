class ApiConfig {
  /// The live server. For a local server build with
  /// --dart-define=API_ORIGIN=http://10.0.2.2:3856
  static const String backendBaseUrl = String.fromEnvironment(
    'API_ORIGIN',
    defaultValue: 'https://api.abhyasimatrimony.com',
  );
  static const String apiBaseUrl = '$backendBaseUrl/api';

  /// [width] is 160, 480 or 960: the server sends a smaller file, which loads much faster.
  static String buildImageUrl(String clientId, String imageId,
      {int width = 960}) {
    return '$apiBaseUrl/profile/file/$clientId/$imageId?w=$width';
  }
}
