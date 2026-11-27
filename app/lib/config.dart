/// Configurazione passata in fase di build con
/// `--dart-define-from-file=env/local.json` (locale) o `--dart-define` (CI).
/// L'app non contiene chiavi API: APP_TOKEN serve solo a identificare l'app
/// presso il Worker.
class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const appToken = String.fromEnvironment('APP_TOKEN');

  static bool get isConfigured =>
      apiBaseUrl.isNotEmpty &&
      appToken.isNotEmpty &&
      !apiBaseUrl.contains('INSERISCI_QUI') &&
      !appToken.contains('INSERISCI_QUI');
}
