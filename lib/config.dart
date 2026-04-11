/// All values are injected at build/run time via --dart-define-from-file=.env.json
/// Never commit .env.json — see .env.json.example for the required keys.
class ClerkConfig {
  static const String domain =
      String.fromEnvironment('CLERK_DOMAIN');

  static const String publishableKey =
      String.fromEnvironment('CLERK_PUBLISHABLE_KEY');

  static String get frontendApiUrl => 'https://$domain';

  static const String backendUrl =
      String.fromEnvironment('BACKEND_URL');
}
