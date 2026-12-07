import 'package:json_annotation/json_annotation.dart';

part 'latest_metric.g.dart';

/// Latest telemetry reading and status of a single plant
/// (`GET /plants/latest`, backend schema `LatestMetric`).
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class LatestMetric {
  const LatestMetric({
    required this.plantEntityId,
    required this.time,
    this.species,
    this.plantState,
    this.soilMoisture,
    this.temperature,
    this.airHumidity,
    this.illuminance,
    this.dli,
    this.vapourPressureDeficit,
    this.moistureStatus,
    this.temperatureStatus,
    this.illuminanceStatus,
    this.humidityStatus,
    this.dliStatus,
    this.vpdStatus,
    this.battery,
  });

  factory LatestMetric.fromJson(Map<String, dynamic> json) =>
      _$LatestMetricFromJson(json);

  final String plantEntityId;
  final DateTime time;
  final String? species;
  final String? plantState;
  final double? soilMoisture;
  final double? temperature;
  final double? airHumidity;
  final double? illuminance;
  final double? dli;
  final double? vapourPressureDeficit;
  final String? moistureStatus;
  final String? temperatureStatus;
  final String? illuminanceStatus;
  final String? humidityStatus;
  final String? dliStatus;
  final String? vpdStatus;
  final double? battery;
}
