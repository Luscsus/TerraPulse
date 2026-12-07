// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'latest_metric.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LatestMetric _$LatestMetricFromJson(Map<String, dynamic> json) => LatestMetric(
  plantEntityId: json['plant_entity_id'] as String,
  time: DateTime.parse(json['time'] as String),
  species: json['species'] as String?,
  plantState: json['plant_state'] as String?,
  soilMoisture: (json['soil_moisture'] as num?)?.toDouble(),
  temperature: (json['temperature'] as num?)?.toDouble(),
  airHumidity: (json['air_humidity'] as num?)?.toDouble(),
  illuminance: (json['illuminance'] as num?)?.toDouble(),
  dli: (json['dli'] as num?)?.toDouble(),
  vapourPressureDeficit: (json['vapour_pressure_deficit'] as num?)?.toDouble(),
  moistureStatus: json['moisture_status'] as String?,
  temperatureStatus: json['temperature_status'] as String?,
  illuminanceStatus: json['illuminance_status'] as String?,
  humidityStatus: json['humidity_status'] as String?,
  dliStatus: json['dli_status'] as String?,
  vpdStatus: json['vpd_status'] as String?,
  battery: (json['battery'] as num?)?.toDouble(),
);
