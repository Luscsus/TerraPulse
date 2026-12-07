import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:terrapulse_app/core/network/api_exception.dart';
import 'package:terrapulse_app/core/network/open_plantbook_client.dart';

void main() {
  const baseUrl = 'https://opb.example.test/api/v1';

  http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  const monsteraDetail = {
    'pid': 'monstera deliciosa',
    'display_pid': 'Monstera deliciosa',
    'alias': 'monstera deliciosa',
    'category': 'Araceae, Monstera',
    'max_light_mmol': 7200,
    'min_light_mmol': 2500,
    'max_light_lux': 30000,
    'min_light_lux': 1500,
    'max_temp': 32,
    'min_temp': 12,
    'max_env_humid': 80,
    'min_env_humid': 30,
    'max_soil_moist': 60,
    'min_soil_moist': 15,
    'max_soil_ec': 2000,
    'min_soil_ec': 350,
    'image_url': 'https://opb-img.plantbook.io/monstera%20deliciosa.jpg',
  };

  group('OpenPlantbookClient', () {
    test('requests a token once and reuses it', () async {
      var tokenRequests = 0;
      final authHeaders = <String?>[];
      final client = OpenPlantbookClient(
        baseUrl: baseUrl,
        clientId: 'id',
        clientSecret: 'secret',
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/token/')) {
            tokenRequests++;
            expect(request.method, 'POST');
            expect(request.bodyFields['grant_type'], 'client_credentials');
            expect(request.bodyFields['client_id'], 'id');
            return jsonResponse({
              'access_token': 'abc',
              'expires_in': 86400,
              'token_type': 'Bearer',
            });
          }
          authHeaders.add(request.headers['Authorization']);
          return jsonResponse({
            'count': 1,
            'results': [
              {
                'pid': 'monstera deliciosa',
                'display_pid': 'Monstera deliciosa',
                'alias': 'monstera deliciosa',
                'category': 'Araceae, Monstera',
              },
            ],
          });
        }),
      );

      final first = await client.searchPlants('monstera');
      await client.searchPlants('monstera');

      expect(tokenRequests, 1);
      expect(authHeaders, ['Bearer abc', 'Bearer abc']);
      expect(first.single.displayPid, 'Monstera deliciosa');
    });

    test(
      'getPlantDetail parses thresholds and converts light to DLI',
      () async {
        late Uri requested;
        final client = OpenPlantbookClient(
          baseUrl: baseUrl,
          clientId: 'id',
          clientSecret: 'secret',
          httpClient: MockClient((request) async {
            if (request.url.path.endsWith('/token/')) {
              return jsonResponse({'access_token': 'abc', 'expires_in': 3600});
            }
            requested = request.url;
            return jsonResponse(monsteraDetail);
          }),
        );

        final detail = await client.getPlantDetail('monstera deliciosa');

        expect(requested.pathSegments, [
          'api',
          'v1',
          'plant',
          'detail',
          'monstera deliciosa',
          '',
        ]);
        expect(detail.minSoilMoist, 15.0);
        expect(detail.maxTemp, 32.0);
        expect(detail.maxDli, closeTo(25.92, 0.001));
        expect(detail.minDli, closeTo(9.0, 0.001));
      },
    );

    test('refreshes the token once after 401', () async {
      var tokenRequests = 0;
      var detailRequests = 0;
      final client = OpenPlantbookClient(
        baseUrl: baseUrl,
        clientId: 'id',
        clientSecret: 'secret',
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/token/')) {
            tokenRequests++;
            return jsonResponse({
              'access_token': 'token$tokenRequests',
              'expires_in': 3600,
            });
          }
          detailRequests++;
          if (request.headers['Authorization'] == 'Bearer token1') {
            return jsonResponse({'detail': 'expired'}, 401);
          }
          return jsonResponse(monsteraDetail);
        }),
      );

      final detail = await client.getPlantDetail('monstera deliciosa');

      expect(detail.pid, 'monstera deliciosa');
      expect(tokenRequests, 2);
      expect(detailRequests, 2);
    });

    test('empty search query does not call the API', () async {
      final client = OpenPlantbookClient(
        baseUrl: baseUrl,
        clientId: 'id',
        clientSecret: 'secret',
        httpClient: MockClient(
          (request) async => fail('unexpected request ${request.url}'),
        ),
      );

      expect(await client.searchPlants('   '), isEmpty);
    });

    test('missing credentials throw ApiException', () async {
      final client = OpenPlantbookClient(
        baseUrl: baseUrl,
        clientId: '',
        clientSecret: '',
        httpClient: MockClient(
          (request) async => fail('unexpected request ${request.url}'),
        ),
      );

      expect(client.isConfigured, isFalse);
      await expectLater(
        client.searchPlants('monstera'),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
