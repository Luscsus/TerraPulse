import 'package:json_annotation/json_annotation.dart';

part 'plant_species.g.dart';

/// Search hit from OpenPlantbook `GET /plant/search`.
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class PlantSpeciesSummary {
  const PlantSpeciesSummary({
    required this.pid,
    required this.displayPid,
    required this.alias,
    this.category,
    this.imageUrl,
  });

  factory PlantSpeciesSummary.fromJson(Map<String, dynamic> json) =>
      _$PlantSpeciesSummaryFromJson(json);

  /// Unique OpenPlantbook plant id (lower-case botanical name).
  final String pid;

  /// Botanical name formatted for display (e.g. `Monstera deliciosa`).
  final String displayPid;

  /// Common name or alias.
  final String alias;

  final String? category;

  /// Optional photo URL of the species.
  final String? imageUrl;
}

/// Species details and optimal thresholds from OpenPlantbook
/// `GET /plant/detail/{pid}/`.
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class PlantSpeciesDetail {
  const PlantSpeciesDetail({
    required this.pid,
    required this.displayPid,
    required this.alias,
    this.category,
    this.minLightMmol,
    this.maxLightMmol,
    this.minLightLux,
    this.maxLightLux,
    this.minTemp,
    this.maxTemp,
    this.minEnvHumid,
    this.maxEnvHumid,
    this.minSoilMoist,
    this.maxSoilMoist,
    this.minSoilEc,
    this.maxSoilEc,
    this.imageUrl,
  });

  factory PlantSpeciesDetail.fromJson(Map<String, dynamic> json) =>
      _$PlantSpeciesDetailFromJson(json);

  /// Factor converting OpenPlantbook `light_mmol` values to DLI
  /// (mol/m²/day), the same conversion used by the Home Assistant plant
  /// integration.
  static const double lightMmolToDli = 0.0036;

  final String pid;
  final String displayPid;
  final String alias;
  final String? category;
  final double? minLightMmol;
  final double? maxLightMmol;
  final double? minLightLux;
  final double? maxLightLux;
  final double? minTemp;
  final double? maxTemp;
  final double? minEnvHumid;
  final double? maxEnvHumid;
  final double? minSoilMoist;
  final double? maxSoilMoist;
  final double? minSoilEc;
  final double? maxSoilEc;
  final String? imageUrl;

  /// Minimum daily light integral in mol/m²/day.
  double? get minDli =>
      minLightMmol == null ? null : minLightMmol! * lightMmolToDli;

  /// Maximum daily light integral in mol/m²/day.
  double? get maxDli =>
      maxLightMmol == null ? null : maxLightMmol! * lightMmolToDli;
}
