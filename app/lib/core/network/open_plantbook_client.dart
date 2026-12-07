import 'package:http/http.dart' as http;

import '../../data/models/plant_species.dart';
import '../constants/api_constants.dart';
import 'api_exception.dart';
import 'json_http_client.dart';

/// Client for the OpenPlantbook API (species search and optimal thresholds).
///
/// Authentication uses the OAuth2 client credentials grant
/// (`POST /token/`); the access token is cached until shortly before it
/// expires and refreshed once automatically on `401 Unauthorized`.
class OpenPlantbookClient {
  OpenPlantbookClient({
    http.Client? httpClient,
    String baseUrl = ApiConstants.openPlantbookBaseUrl,
    this._clientId = ApiConstants.openPlantbookClientId,
    this._clientSecret = ApiConstants.openPlantbookClientSecret,
    Duration timeout = ApiConstants.requestTimeout,
    DateTime Function()? clock,
  }) : _client = JsonHttpClient(
         baseUrl: baseUrl,
         timeout: timeout,
         httpClient: httpClient,
       ),
       _clock = clock ?? DateTime.now;

  /// Refresh the token this long before OpenPlantbook says it expires.
  static const Duration _expiryMargin = Duration(minutes: 1);

  final JsonHttpClient _client;
  final String _clientId;
  final String _clientSecret;
  final DateTime Function() _clock;

  String? _accessToken;
  DateTime? _tokenExpiresAt;

  /// Whether API credentials were provided (via `--dart-define`).
  bool get isConfigured => _clientId.isNotEmpty && _clientSecret.isNotEmpty;

  /// `GET /plant/search?alias=...` – species whose name matches [query].
  Future<List<PlantSpeciesSummary>> searchPlants(
    String query, {
    int limit = 10,
    int offset = 0,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const [];
    }
    final uri = _client.buildUri(
      ['plant', 'search'],
      queryParameters: {
        'alias': trimmed,
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final json = await _authorizedGet(uri);
    final results = json is Map<String, dynamic> ? json['results'] : null;
    if (results is! List<dynamic>) {
      throw ApiException('Unexpected search response.', uri: uri);
    }
    return results
        .map((e) => PlantSpeciesSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// `GET /plant/detail/{pid}/` – optimal thresholds for species [pid].
  Future<PlantSpeciesDetail> getPlantDetail(String pid) async {
    final uri = _client.buildUri(['plant', 'detail', pid], trailingSlash: true);
    final json = await _authorizedGet(uri);
    if (json is! Map<String, dynamic>) {
      throw ApiException('Unexpected plant detail response.', uri: uri);
    }
    return PlantSpeciesDetail.fromJson(json);
  }

  /// Closes the underlying HTTP client.
  void close() => _client.close();

  Future<Object?> _authorizedGet(Uri uri) async {
    final token = await _getAccessToken();
    try {
      return await _client.getJson(uri, headers: _authHeader(token));
    } on ApiException catch (e) {
      if (!e.isUnauthorized) {
        rethrow;
      }
      // Token was revoked or expired early: fetch a new one and retry once.
      _accessToken = null;
      final freshToken = await _getAccessToken();
      return _client.getJson(uri, headers: _authHeader(freshToken));
    }
  }

  Future<String> _getAccessToken() async {
    final cached = _accessToken;
    final expiresAt = _tokenExpiresAt;
    if (cached != null &&
        expiresAt != null &&
        _clock().isBefore(expiresAt.subtract(_expiryMargin))) {
      return cached;
    }

    if (!isConfigured) {
      throw const ApiException(
        'OpenPlantbook credentials are missing. Run the app with '
        '--dart-define=OPENPLANTBOOK_CLIENT_ID=... '
        '--dart-define=OPENPLANTBOOK_CLIENT_SECRET=...',
      );
    }

    final uri = _client.buildUri(['token'], trailingSlash: true);
    final json = await _client.postForm(uri, {
      'grant_type': 'client_credentials',
      'client_id': _clientId,
      'client_secret': _clientSecret,
    });
    if (json is! Map<String, dynamic> || json['access_token'] is! String) {
      throw ApiException('Unexpected token response.', uri: uri);
    }

    final expiresIn = (json['expires_in'] as num?)?.toInt() ?? 3600;
    _accessToken = json['access_token'] as String;
    _tokenExpiresAt = _clock().add(Duration(seconds: expiresIn));
    return _accessToken!;
  }

  Map<String, String> _authHeader(String token) => {
    'Authorization': 'Bearer $token',
  };
}
