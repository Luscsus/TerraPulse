import 'package:http/http.dart' as http;

import '../../data/models/history_point.dart';
import '../../data/models/history_range.dart';
import '../../data/models/latest_metric.dart';
import '../../data/models/streak_summary.dart';
import '../constants/api_constants.dart';
import 'api_exception.dart';
import 'json_http_client.dart';

/// REST client for the TerraPulse FastAPI backend (`api.lukadev.de`).
///
/// All reads of sensor telemetry go through this client; the app never talks
/// to TimescaleDB directly.
class TerraPulseApiClient {
  TerraPulseApiClient({
    http.Client? httpClient,
    String baseUrl = ApiConstants.backendBaseUrl,
    Duration timeout = ApiConstants.requestTimeout,
  }) : _client = JsonHttpClient(
         baseUrl: baseUrl,
         timeout: timeout,
         httpClient: httpClient,
       );

  final JsonHttpClient _client;

  /// `GET /health` – returns `true` when the backend reports `status: ok`.
  Future<bool> checkHealth() async {
    final json = await _client.getJson(_client.buildUri(['health']));
    return json is Map<String, dynamic> && json['status'] == 'ok';
  }

  /// `GET /plants/latest` – latest reading for each of [plantIds].
  ///
  /// Readings older than [maxAgeHours] (backend default: 24) are skipped
  /// unless [includeStale] is `true`.
  Future<List<LatestMetric>> getLatestMetrics(
    List<String> plantIds, {
    int? maxAgeHours,
    bool includeStale = false,
  }) async {
    if (plantIds.isEmpty) {
      return const [];
    }
    final uri = _client.buildUri(
      ['plants', 'latest'],
      queryParameters: {
        'plant_ids': plantIds.join(','),
        if (maxAgeHours != null) 'max_age_hours': '$maxAgeHours',
        if (includeStale) 'include_stale': 'true',
      },
    );
    final json = await _client.getJson(uri);
    return _asList(
      json,
      uri,
    ).map((e) => LatestMetric.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// `GET /plants/{plant_entity_id}/history?range=24h|7d|30d`.
  Future<List<HistoryPoint>> getHistory(
    String plantEntityId, {
    HistoryRange range = HistoryRange.hours24,
  }) async {
    final uri = _client.buildUri(
      ['plants', plantEntityId, 'history'],
      queryParameters: {'range': range.apiValue},
    );
    final json = await _client.getJson(uri);
    return _asList(
      json,
      uri,
    ).map((e) => HistoryPoint.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// `GET /plants/{plant_entity_id}/streaks?days=N`.
  Future<StreakSummary> getStreaks(
    String plantEntityId, {
    int days = ApiConstants.defaultStreakDays,
  }) async {
    final uri = _client.buildUri(
      ['plants', plantEntityId, 'streaks'],
      queryParameters: {'days': '$days'},
    );
    final json = await _client.getJson(uri);
    if (json is! Map<String, dynamic>) {
      throw ApiException('Unexpected streaks response.', uri: uri);
    }
    return StreakSummary.fromJson(json);
  }

  /// Closes the underlying HTTP client.
  void close() => _client.close();

  List<dynamic> _asList(Object? json, Uri uri) {
    if (json is List<dynamic>) {
      return json;
    }
    throw ApiException('Expected a JSON list.', uri: uri);
  }
}
