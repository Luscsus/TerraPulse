import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../constants/mqtt_constants.dart';
import '../constants/sensor_constants.dart';
import 'api_exception.dart';

/// Wi-Fi and MQTT settings sent to a `SOILSENS-V5W` sensor.
class SensorProvisioningConfig {
  const SensorProvisioningConfig({
    required this.plantEntityId,
    required this.wifiSsid,
    required this.wifiPassword,
    this.mqttHost = MqttConstants.sensorBrokerHost,
    this.mqttPort = MqttConstants.brokerTcpPort,
  });

  /// Becomes the sensor `nodeName`, which the firmware uses as MQTT client id
  /// and topic segment, so readings arrive under this plant.
  final String plantEntityId;

  /// Home 2.4 GHz Wi-Fi network the sensor joins after restarting.
  final String wifiSsid;
  final String wifiPassword;

  final String mqttHost;
  final int mqttPort;

  /// Form fields of the firmware `POST /submit` endpoint (`Basic-WIFI` mode).
  ///
  /// The broker accepts anonymous clients, so MQTT credentials stay empty.
  /// Fixed-IP fields are sent with the firmware defaults because they are
  /// only used in `Fast-WIFI` mode.
  Map<String, String> toFormFields() => {
    'mode': SensorConstants.basicWifiMode,
    'nodeName': plantEntityId,
    'gatewayKey': SensorConstants.defaultGatewayKey,
    'ssid': wifiSsid,
    'password': wifiPassword,
    'mqttserver': mqttHost,
    'mqttport': '$mqttPort',
    'mqttusername': '',
    'mqttpassword': '',
    'localIP': '192.168.1.100',
    'gateway': '192.168.1.1',
    'subnet': '255.255.255.0',
    'macAddress': '',
    'wifiChannel': '6',
  };
}

/// Talks to the configuration portal of a `SOILSENS-V5W` sensor while the
/// phone is connected to the sensor access point ([SensorConstants]).
class SensorProvisioningClient {
  SensorProvisioningClient({
    http.Client? httpClient,
    String baseUrl = SensorConstants.accessPointBaseUrl,
    this._timeout = SensorConstants.requestTimeout,
  }) : _http = httpClient ?? http.Client(),
       _baseUri = Uri.parse(baseUrl);

  final http.Client _http;
  final Uri _baseUri;
  final Duration _timeout;

  /// Whether the sensor configuration portal answers, i.e. the phone is
  /// connected to the sensor access point and the sensor is in setup mode.
  Future<bool> isSensorReachable() async {
    try {
      final response = await _http
          .get(_baseUri.replace(path: '/'))
          .timeout(_timeout);
      return response.statusCode == 200 &&
          response.body.toLowerCase().contains('soilsens');
    } on Exception {
      return false;
    }
  }

  /// Stores [config] on the sensor. The sensor restarts afterwards and joins
  /// the home network, so the phone loses the access point connection.
  Future<void> provision(SensorProvisioningConfig config) async {
    final uri = _baseUri.replace(path: '/submit');
    final http.Response response;
    try {
      response = await _http
          .post(uri, body: config.toFormFields())
          .timeout(_timeout);
    } on TimeoutException {
      throw ApiException('The sensor did not respond in time.', uri: uri);
    } on SocketException {
      throw ApiException(
        'Cannot reach the sensor. Is the phone connected to '
        '${SensorConstants.accessPointSsid}?',
        uri: uri,
      );
    } on http.ClientException catch (e) {
      throw ApiException('Cannot reach the sensor: ${e.message}', uri: uri);
    }

    if (response.statusCode != 200) {
      throw ApiException(
        'The sensor rejected the configuration.',
        statusCode: response.statusCode,
        uri: uri,
      );
    }
  }

  void close() => _http.close();
}
