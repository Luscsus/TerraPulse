/// Provisioning settings of the reference `SOILSENS-V5W` sensor
/// (https://github.com/PricelessToolkit/SOILSENS-V5W).
///
/// In configuration mode (hold `CAL`, briefly press `TRG`, keep holding `CAL`
/// for more than 2 s) the sensor starts its own Wi-Fi access point and serves
/// a configuration form on `http://192.168.4.1`.
abstract final class SensorConstants {
  /// Name of the Wi-Fi access point the sensor creates in configuration mode.
  static const String accessPointSsid = 'SoilSens-V5W';

  /// Factory password of the sensor access point.
  static const String accessPointPassword = 'password';

  /// Address of the configuration portal on the sensor access point.
  static const String accessPointBaseUrl = 'http://192.168.4.1';

  /// Firmware connection mode `Basic-WIFI` (DHCP + MQTT, no fixed IP/channel).
  static const String basicWifiMode = '2';

  /// Firmware default gateway key (only used in ESP-NOW mode).
  static const String defaultGatewayKey = 'xy';

  /// Timeout for requests sent to the sensor over its access point.
  static const Duration requestTimeout = Duration(seconds: 10);
}
