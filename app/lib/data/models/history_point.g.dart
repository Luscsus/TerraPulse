// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'history_point.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HistoryPoint _$HistoryPointFromJson(Map<String, dynamic> json) => HistoryPoint(
  bucket: DateTime.parse(json['bucket'] as String),
  plantEntityId: json['plant_entity_id'] as String,
  species: json['species'] as String?,
  avgSoilMoisture: (json['avg_soil_moisture'] as num?)?.toDouble(),
  minSoilMoisture: (json['min_soil_moisture'] as num?)?.toDouble(),
  maxSoilMoisture: (json['max_soil_moisture'] as num?)?.toDouble(),
  avgTemperature: (json['avg_temperature'] as num?)?.toDouble(),
  minTemperature: (json['min_temperature'] as num?)?.toDouble(),
  maxTemperature: (json['max_temperature'] as num?)?.toDouble(),
  avgAirHumidity: (json['avg_air_humidity'] as num?)?.toDouble(),
  avgIlluminance: (json['avg_illuminance'] as num?)?.toDouble(),
  dli: (json['dli'] as num?)?.toDouble(),
  avgVpd: (json['avg_vpd'] as num?)?.toDouble(),
  battery: (json['battery'] as num?)?.toDouble(),
  totalSamples: (json['total_samples'] as num?)?.toInt() ?? 0,
  okSamples: (json['ok_samples'] as num?)?.toInt() ?? 0,
);
