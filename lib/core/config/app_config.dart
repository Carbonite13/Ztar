/// Central configuration constants for API endpoints, timeouts, and storage keys.
class AppConfig {
  AppConfig._();

  static const String themeConfigPath = 'assets/theme/dark_monochrome.json';
  static const String settingsIconPath = 'assets/common/settings-ico.svg';

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:10245/api/v1',
  );

  static const Duration connectTimeout = Duration(seconds: 45);

  // Encrypted local storage keys
  static const String keyApiToken = 'ztar_token';
  static const String keyUsername = 'ztar_username';
  static const String keyUserId = 'ztar_user_id';
}
