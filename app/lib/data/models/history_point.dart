import 'package:json_annotation/json_annotation.dart';

part 'history_point.g.dart';

/// One aggregated time bucket for the `24h` / `7d` / `30d` charts
/// (`GET /plants/{plant_entity_id}/history`, backend schema `HistoryPoint`).
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class HistoryPoint {
  const HistoryPoint({
    required this.bucket,
    required this.plantEntityId,
    this.species,
    this.avgSoilMoisture,
    this.minSoilMoisture,
    this.maxSoilMoisture,
    this.avgTemperature,
    this.minTemperature,
    this.maxTemperature,
    this.avgAirHumidity,
    this.avgIlluminance,
    this.dli,
    this.avgVpd,
    this.battery,
    this.totalSamples = 0,
    this.okSamples = 0,
  });

  factory HistoryPoint.fromJson(Map<String, dynamic> json) =>
      _$HistoryPointFromJson(json);

  final DateTime bucket;
  final String plantEntityId;
  final String? species;
  final double? avgSoilMoisture;
  final double? minSoilMoisture;
  final double? maxSoilMoisture;
  final double? avgTemperature;
  final double? minTemperature;
  final double? maxTemperature;
  final double? avgAirHumidity;
  final double? avgIlluminance;
  final double? dli;
  final double? avgVpd;
  final double? battery;
  final int totalSamples;
  final int okSamples;
}
