/// Base URLs and request settings for the TerraPulse backend and OpenPlantbook.
///
/// Values can be overridden at build time with `--dart-define`, e.g.
/// `flutter run --dart-define=TERRAPULSE_API_BASE_URL=http://192.168.1.105:8000`.
abstract final class ApiConstants {
  /// Production FastAPI backend hosted on Railway.
  static const String backendBaseUrl = String.fromEnvironment(
    'TERRAPULSE_API_BASE_URL',
    defaultValue: 'https://backend-production-ff593b05.up.railway.app',
  );

  /// OpenPlantbook REST API (OAuth2 client credentials).
  static const String openPlantbookBaseUrl = String.fromEnvironment(
    'OPENPLANTBOOK_BASE_URL',
    defaultValue: 'https://open.plantbook.io/api/v1',
  );

  /// OpenPlantbook API credentials generated at https://open.plantbook.io.
  ///
  /// Never commit real credentials; pass them with `--dart-define`.
  static const String openPlantbookClientId = String.fromEnvironment(
    'OPENPLANTBOOK_CLIENT_ID',
  );
  static const String openPlantbookClientSecret = String.fromEnvironment(
    'OPENPLANTBOOK_CLIENT_SECRET',
  );

  /// Timeout applied to every HTTP request.
  static const Duration requestTimeout = Duration(seconds: 15);

  /// Default number of past days evaluated by `GET /plants/{id}/streaks`.
  static const int defaultStreakDays = 90;
}
