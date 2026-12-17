// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'plant_species.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlantSpeciesSummary _$PlantSpeciesSummaryFromJson(Map<String, dynamic> json) =>
    PlantSpeciesSummary(
      pid: json['pid'] as String,
      displayPid: json['display_pid'] as String,
      alias: json['alias'] as String,
      category: json['category'] as String?,
      imageUrl: json['image_url'] as String?,
    );

PlantSpeciesDetail _$PlantSpeciesDetailFromJson(Map<String, dynamic> json) =>
    PlantSpeciesDetail(
      pid: json['pid'] as String,
      displayPid: json['display_pid'] as String,
      alias: json['alias'] as String,
      category: json['category'] as String?,
      minLightMmol: (json['min_light_mmol'] as num?)?.toDouble(),
      maxLightMmol: (json['max_light_mmol'] as num?)?.toDouble(),
      minLightLux: (json['min_light_lux'] as num?)?.toDouble(),
      maxLightLux: (json['max_light_lux'] as num?)?.toDouble(),
      minTemp: (json['min_temp'] as num?)?.toDouble(),
      maxTemp: (json['max_temp'] as num?)?.toDouble(),
      minEnvHumid: (json['min_env_humid'] as num?)?.toDouble(),
      maxEnvHumid: (json['max_env_humid'] as num?)?.toDouble(),
      minSoilMoist: (json['min_soil_moist'] as num?)?.toDouble(),
      maxSoilMoist: (json['max_soil_moist'] as num?)?.toDouble(),
      minSoilEc: (json['min_soil_ec'] as num?)?.toDouble(),
      maxSoilEc: (json['max_soil_ec'] as num?)?.toDouble(),
      imageUrl: json['image_url'] as String?,
    );
