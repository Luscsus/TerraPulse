import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:terrapulse_app/core/network/api_exception.dart';
import 'package:terrapulse_app/core/network/terrapulse_api_client.dart';
import 'package:terrapulse_app/data/models/history_range.dart';

void main() {
  const baseUrl = 'https://api.example.test';

  http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  group('TerraPulseApiClient', () {
    test('getLatestMetrics sends plant_ids and parses readings', () async {
      late Uri requested;
      final client = TerraPulseApiClient(
        baseUrl: baseUrl,
        httpClient: MockClient((request) async {
          requested = request.url;
          return jsonResponse([
            {
              'plant_entity_id': 'zlati_potos',
              'time': '2026-12-07T10:00:00+00:00',
              'species': 'Epipremnum aureum',
              'plant_state': 'ok',
              'soil_moisture': 42.5,
              'temperature': 23,
              'air_humidity': 58.0,
              'illuminance': 850.0,
              'dli': 12.4,
              'vapour_pressure_deficit': 1.18,
              'battery': 95,
              'moisture_status': 'ok',
            },
          ]);
        }),
      );

      final metrics = await client.getLatestMetrics([
        'zlati_potos',
        'monstera_01',
      ], includeStale: true);

      expect(requested.path, '/plants/latest');
      expect(requested.queryParameters['plant_ids'], 'zlati_potos,monstera_01');
      expect(requested.queryParameters['include_stale'], 'true');
      expect(metrics, hasLength(1));
      final metric = metrics.single;
      expect(metric.plantEntityId, 'zlati_potos');
      expect(metric.time, DateTime.utc(2026, 12, 7, 10));
      expect(metric.temperature, 23.0);
      expect(metric.vapourPressureDeficit, 1.18);
      expect(metric.battery, 95.0);
      expect(metric.vpdStatus, isNull);
    });

    test('getLatestMetrics returns an empty list without a request', () async {
      var called = false;
      final client = TerraPulseApiClient(
        baseUrl: baseUrl,
        httpClient: MockClient((request) async {
          called = true;
          return jsonResponse([]);
        }),
      );

      expect(await client.getLatestMetrics([]), isEmpty);
      expect(called, isFalse);
    });

    test('getHistory encodes the plant id and range', () async {
      late Uri requested;
      final client = TerraPulseApiClient(
        baseUrl: baseUrl,
        httpClient: MockClient((request) async {
          requested = request.url;
          return jsonResponse([
            {
              'bucket': '2026-12-06T00:00:00+00:00',
              'plant_entity_id': 'living room 1',
              'avg_soil_moisture': 40,
              'total_samples': 12,
              'ok_samples': 11,
            },
          ]);
        }),
      );

      final points = await client.getHistory(
        'living room 1',
        range: HistoryRange.days7,
      );

      expect(requested.pathSegments, ['plants', 'living room 1', 'history']);
      expect(requested.queryParameters['range'], '7d');
      expect(points.single.avgSoilMoisture, 40.0);
      expect(points.single.totalSamples, 12);
      expect(points.single.okSamples, 11);
    });

    test('getStreaks parses the summary and daily breakdown', () async {
      final client = TerraPulseApiClient(
        baseUrl: baseUrl,
        httpClient: MockClient(
          (request) async => jsonResponse({
            'plant_entity_id': 'zlati_potos',
            'species': 'Epipremnum aureum',
            'current_streak': 4,
            'longest_streak': 9,
            'health_score_percent': 92,
            'health_status': 'excellent',
            'healthy_days': 20,
            'total_days_evaluated': 25,
            'last_evaluated_date': '2026-12-06',
            'daily_breakdown': [
              {
                'day': '2026-12-06',
                'total_samples': 96,
                'ok_samples': 95,
                'moisture_violation_samples': 1,
                'health_score_percent': 99,
                'is_healthy': true,
              },
            ],
          }),
        ),
      );

      final summary = await client.getStreaks('zlati_potos');

      expect(summary.currentStreak, 4);
      expect(summary.healthScorePercent, 92);
      expect(summary.lastEvaluatedDate, DateTime(2026, 12, 6));
      expect(summary.dailyBreakdown.single.isHealthy, isTrue);
    });

    test('checkHealth returns true for status ok', () async {
      final client = TerraPulseApiClient(
        baseUrl: baseUrl,
        httpClient: MockClient(
          (request) async =>
              jsonResponse({'status': 'ok', 'service': 'terrapulse-api'}),
        ),
      );

      expect(await client.checkHealth(), isTrue);
    });

    test('error responses become ApiException with FastAPI detail', () async {
      final client = TerraPulseApiClient(
        baseUrl: baseUrl,
        httpClient: MockClient(
          (request) async => jsonResponse({
            'detail': 'plant_entity_id must not be empty.',
          }, 422),
        ),
      );

      await expectLater(
        client.getHistory(' '),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having(
                (e) => e.message,
                'message',
                'plant_entity_id must not be empty.',
              ),
        ),
      );
    });

    test('connection failures become network ApiException', () async {
      final client = TerraPulseApiClient(
        baseUrl: baseUrl,
        httpClient: MockClient(
          (request) async => throw http.ClientException('offline'),
        ),
      );

      await expectLater(
        client.getLatestMetrics(['zlati_potos']),
        throwsA(
          isA<ApiException>().having(
            (e) => e.isNetworkError,
            'isNetworkError',
            isTrue,
          ),
        ),
      );
    });
  });
}
