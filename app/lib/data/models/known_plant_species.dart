import 'plant_species.dart';

/// Curated catalog of popular indoor plants with OpenPlantbook-aligned optimal
/// growth thresholds (`min/max_soil_moist`, `min/max_temp`, `min/max_env_humid`,
/// `min/max_light_lux`, and `min/max_light_mmol` -> DLI).
///
/// Used to offer instant one-tap plant selection in the Add Sensor & Plant
/// wizard and as a graceful offline/unconfigured fallback when live
/// OpenPlantbook API credentials are not provided.
const List<PlantSpeciesDetail> knownPlantSpeciesCatalog = [
  PlantSpeciesDetail(
    pid: 'monstera deliciosa',
    displayPid: 'Monstera deliciosa',
    alias: 'Swiss Cheese Plant',
    category: 'Tropical Foliage',
    minSoilMoist: 20,
    maxSoilMoist: 60,
    minTemp: 15,
    maxTemp: 30,
    minEnvHumid: 40,
    maxEnvHumid: 80,
    minLightLux: 800,
    maxLightLux: 20000,
    minLightMmol: 1500,
    maxLightMmol: 5500,
    imageUrl:
        'https://opb-img.plantbook.io/monstera%20deliciosa.jpg',
  ),
  PlantSpeciesDetail(
    pid: 'epipremnum aureum',
    displayPid: 'Epipremnum aureum',
    alias: 'Golden Pothos (Zlati potos)',
    category: 'Trailing Vine',
    minSoilMoist: 20,
    maxSoilMoist: 60,
    minTemp: 15,
    maxTemp: 30,
    minEnvHumid: 35,
    maxEnvHumid: 80,
    minLightLux: 500,
    maxLightLux: 18000,
    minLightMmol: 1000,
    maxLightMmol: 4500,
    imageUrl:
        'https://opb-img.plantbook.io/epipremnum%20aureum.jpg',
  ),
  PlantSpeciesDetail(
    pid: 'ficus lyrata',
    displayPid: 'Ficus lyrata',
    alias: 'Fiddle Leaf Fig',
    category: 'Indoor Tree',
    minSoilMoist: 20,
    maxSoilMoist: 60,
    minTemp: 16,
    maxTemp: 29,
    minEnvHumid: 40,
    maxEnvHumid: 75,
    minLightLux: 1200,
    maxLightLux: 25000,
    minLightMmol: 2000,
    maxLightMmol: 6000,
    imageUrl:
        'https://opb-img.plantbook.io/ficus%20lyrata.jpg',
  ),
  PlantSpeciesDetail(
    pid: 'sansevieria trifasciata',
    displayPid: 'Sansevieria trifasciata',
    alias: 'Snake Plant (Taščin jezik)',
    category: 'Succulent',
    minSoilMoist: 10,
    maxSoilMoist: 45,
    minTemp: 13,
    maxTemp: 32,
    minEnvHumid: 25,
    maxEnvHumid: 65,
    minLightLux: 500,
    maxLightLux: 25000,
    minLightMmol: 1200,
    maxLightMmol: 6000,
    imageUrl:
        'https://opb-img.plantbook.io/sansevieria%20trifasciata.jpg',
  ),
  PlantSpeciesDetail(
    pid: 'spathiphyllum wallisii',
    displayPid: 'Spathiphyllum wallisii',
    alias: 'Peace Lily (Spatifil)',
    category: 'Flowering Foliage',
    minSoilMoist: 30,
    maxSoilMoist: 70,
    minTemp: 16,
    maxTemp: 28,
    minEnvHumid: 45,
    maxEnvHumid: 85,
    minLightLux: 600,
    maxLightLux: 15000,
    minLightMmol: 1200,
    maxLightMmol: 4000,
    imageUrl:
        'https://opb-img.plantbook.io/spathiphyllum%20wallisii.jpg',
  ),
  PlantSpeciesDetail(
    pid: 'zamioculcas zamiifolia',
    displayPid: 'Zamioculcas zamiifolia',
    alias: 'ZZ Plant (Zamija)',
    category: 'Low-Light Foliage',
    minSoilMoist: 15,
    maxSoilMoist: 50,
    minTemp: 15,
    maxTemp: 30,
    minEnvHumid: 30,
    maxEnvHumid: 70,
    minLightLux: 400,
    maxLightLux: 18000,
    minLightMmol: 1000,
    maxLightMmol: 4500,
    imageUrl:
        'https://opb-img.plantbook.io/zamioculcas%20zamiifolia.jpg',
  ),
  PlantSpeciesDetail(
    pid: 'calathea orbifolia',
    displayPid: 'Calathea orbifolia',
    alias: 'Prayer Plant (Kalateja)',
    category: 'Humidity-Loving',
    minSoilMoist: 30,
    maxSoilMoist: 65,
    minTemp: 18,
    maxTemp: 27,
    minEnvHumid: 50,
    maxEnvHumid: 85,
    minLightLux: 600,
    maxLightLux: 12000,
    minLightMmol: 1200,
    maxLightMmol: 3500,
    imageUrl:
        'https://opb-img.plantbook.io/calathea%20orbifolia.jpg',
  ),
  PlantSpeciesDetail(
    pid: 'aloe vera',
    displayPid: 'Aloe vera',
    alias: 'Aloe Vera',
    category: 'Succulent',
    minSoilMoist: 10,
    maxSoilMoist: 40,
    minTemp: 13,
    maxTemp: 35,
    minEnvHumid: 20,
    maxEnvHumid: 60,
    minLightLux: 2000,
    maxLightLux: 35000,
    minLightMmol: 2500,
    maxLightMmol: 8000,
    imageUrl:
        'https://opb-img.plantbook.io/aloe%20vera.jpg',
  ),
  PlantSpeciesDetail(
    pid: 'chlorophytum comosum',
    displayPid: 'Chlorophytum comosum',
    alias: 'Spider Plant (Čopasta zelenčica)',
    category: 'Hanging Plant',
    minSoilMoist: 20,
    maxSoilMoist: 60,
    minTemp: 13,
    maxTemp: 29,
    minEnvHumid: 35,
    maxEnvHumid: 75,
    minLightLux: 800,
    maxLightLux: 20000,
    minLightMmol: 1500,
    maxLightMmol: 5000,
    imageUrl:
        'https://opb-img.plantbook.io/chlorophytum%20comosum.jpg',
  ),
  PlantSpeciesDetail(
    pid: 'ocimum basilicum',
    displayPid: 'Ocimum basilicum',
    alias: 'Sweet Basil (Bazilika)',
    category: 'Kitchen Herb',
    minSoilMoist: 30,
    maxSoilMoist: 70,
    minTemp: 16,
    maxTemp: 32,
    minEnvHumid: 40,
    maxEnvHumid: 75,
    minLightLux: 2500,
    maxLightLux: 35000,
    minLightMmol: 3000,
    maxLightMmol: 8500,
    imageUrl:
        'https://opb-img.plantbook.io/ocimum%20basilicum.jpg',
  ),
];

/// Converts a curated [PlantSpeciesDetail] to a [PlantSpeciesSummary] for
/// search lists and quick-pick tiles.
PlantSpeciesSummary summaryFromDetail(PlantSpeciesDetail detail) =>
    PlantSpeciesSummary(
      pid: detail.pid,
      displayPid: detail.displayPid,
      alias: detail.alias,
      category: detail.category,
      imageUrl: detail.imageUrl,
    );

/// Builds the official OpenPlantbook CDN photo URL for any species [pid].
String openPlantbookPhotoUrl(String pid) =>
    'https://opb-img.plantbook.io/${Uri.encodeComponent(pid.trim().toLowerCase())}.jpg';

/// Searches [knownPlantSpeciesCatalog] by botanical name, common alias, or
/// category.
List<PlantSpeciesSummary> searchKnownPlantSpecies(String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) {
    return knownPlantSpeciesCatalog.map(summaryFromDetail).toList();
  }
  return knownPlantSpeciesCatalog
      .where(
        (species) =>
            species.pid.toLowerCase().contains(needle) ||
            species.displayPid.toLowerCase().contains(needle) ||
            species.alias.toLowerCase().contains(needle) ||
            (species.category?.toLowerCase().contains(needle) ?? false),
      )
      .map(summaryFromDetail)
      .toList();
}

/// Looks up a species in [knownPlantSpeciesCatalog] by exact [pid].
PlantSpeciesDetail? findKnownPlantSpecies(String pid) {
  final normalized = pid.trim().toLowerCase();
  for (final species in knownPlantSpeciesCatalog) {
    if (species.pid.toLowerCase() == normalized) {
      return species;
    }
  }
  return null;
}
