import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:terrapulse_app/core/constants/mqtt_constants.dart';
import 'package:terrapulse_app/core/network/api_exception.dart';
import 'package:terrapulse_app/core/network/sensor_provisioning_client.dart';

void main() {
  group('SensorProvisioningClient', () {
    test(
      'isSensorReachable is true when the SoilSens portal answers',
      () async {
        late Uri requested;
        final client = SensorProvisioningClient(
          httpClient: MockClient((request) async {
            requested = request.url;
            return http.Response('<title>SoilSens-V5W Config</title>', 200);
          }),
        );

        expect(await client.isSensorReachable(), isTrue);
        expect(requested.toString(), 'http://192.168.4.1/');
      },
    );

    test('isSensorReachable is false for other pages and errors', () async {
      final otherPage = SensorProvisioningClient(
        httpClient: MockClient((_) async => http.Response('Router', 200)),
      );
      final offline = SensorProvisioningClient(
        httpClient: MockClient(
          (_) async => throw http.ClientException('no route'),
        ),
      );

      expect(await otherPage.isSensorReachable(), isFalse);
      expect(await offline.isSensorReachable(), isFalse);
    });

    test('provision posts Basic-WIFI form with the plant entity id', () async {
      late http.Request sent;
      final client = SensorProvisioningClient(
        httpClient: MockClient((request) async {
          sent = request;
          return http.Response('Configuration Saved', 200);
        }),
      );

      await client.provision(
        const SensorProvisioningConfig(
          plantEntityId: 'usr_1a2b3c4d_s01',
          wifiSsid: 'Botanical_Lab_2.4G',
          wifiPassword: 'secret pass',
        ),
      );

      expect(sent.method, 'POST');
      expect(sent.url.toString(), 'http://192.168.4.1/submit');
      expect(sent.bodyFields['mode'], '2');
      expect(sent.bodyFields['nodeName'], 'usr_1a2b3c4d_s01');
      expect(sent.bodyFields['ssid'], 'Botanical_Lab_2.4G');
      expect(sent.bodyFields['password'], 'secret pass');
      expect(sent.bodyFields['mqttserver'], MqttConstants.sensorBrokerHost);
      expect(sent.bodyFields['mqttport'], '1883');
      expect(sent.bodyFields['mqttusername'], isEmpty);
    });

    test('provision maps failures to ApiException', () async {
      final rejected = SensorProvisioningClient(
        httpClient: MockClient((_) async => http.Response('nope', 405)),
      );
      final unreachable = SensorProvisioningClient(
        httpClient: MockClient(
          (_) async => throw http.ClientException('host down'),
        ),
      );
      const config = SensorProvisioningConfig(
        plantEntityId: 'usr_x_s01',
        wifiSsid: 'Home',
        wifiPassword: '',
      );

      await expectLater(
        rejected.provision(config),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 405),
        ),
      );
      await expectLater(
        unreachable.provision(config),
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
