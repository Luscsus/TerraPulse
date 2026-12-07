/// MQTT settings provisioned to sensors (see the shared data contract in
/// `AGENTS.md`: sensors publish JSON to `terrapulse/sensors/<plant_entity_id>`).
abstract final class MqttConstants {
  /// Public broker host exposed through Cloudflare Tunnel (WSS on port 443).
  static const String brokerHost = 'mqtt.lukadev.de';

  /// Secure WebSocket port of the public broker.
  static const int brokerWssPort = 443;

  /// Plain TCP port of Mosquitto inside the LAN.
  static const int brokerTcpPort = 1883;

  /// Topic prefix; the full topic is `terrapulse/sensors/<plant_entity_id>`.
  static const String sensorTopicPrefix = 'terrapulse/sensors';

  /// QoS level used by sensors when publishing telemetry.
  static const int qos = 1;

  /// Builds the telemetry topic for a single plant/sensor.
  static String sensorTopic(String plantEntityId) =>
      '$sensorTopicPrefix/$plantEntityId';
}
