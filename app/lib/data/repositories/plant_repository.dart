import '../../core/network/api_exception.dart';
import '../../core/network/open_plantbook_client.dart';
import '../local/cached_plant_state_box.dart';
import '../local/plant_profile_box.dart';
import '../models/known_plant_species.dart';
import '../models/plant_species.dart';

/// Manages the plants of the garden stored in `PlantProfileBox` and the
/// species thresholds fetched from OpenPlantbook.
class PlantRepository {
  PlantRepository({
    required this._plantBox,
    required this._stateBox,
    required OpenPlantbookClient openPlantbookClient,
  }) : _openPlantbook = openPlantbookClient;

  final PlantProfileBox _plantBox;
  final CachedPlantStateBox _stateBox;
  final OpenPlantbookClient _openPlantbook;

  /// All plants in the garden (empty list = "Empty Garden" screen).
  List<PlantProfile> getPlants() => _plantBox.getAll();

  PlantProfile? getPlant(String plantEntityId) => _plantBox.get(plantEntityId);

  bool get hasPlants => !_plantBox.isEmpty;

  /// Emits the full plant list after every change.
  Stream<List<PlantProfile>> watchPlants() =>
      _plantBox.watch().map((_) => _plantBox.getAll());

  /// Whether live OpenPlantbook API credentials are configured.
  bool get isOpenPlantbookConfigured => _openPlantbook.isConfigured;

  /// Curated popular indoor species with OpenPlantbook-aligned thresholds.
  List<PlantSpeciesSummary> get popularSpecies =>
      knownPlantSpeciesCatalog.map(summaryFromDetail).toList();

  /// Searches OpenPlantbook species by common or botanical name, falling back
  /// to the curated OpenPlantbook catalog when API credentials are not set.
  Future<List<PlantSpeciesSummary>> searchSpecies(String query) async {
    if (!_openPlantbook.isConfigured) {
      return searchKnownPlantSpecies(query);
    }
    return _openPlantbook.searchPlants(query);
  }

  /// Loads species details (thresholds) from OpenPlantbook, falling back to
  /// the curated catalog when API credentials are not set or when offline for
  /// a known species.
  Future<PlantSpeciesDetail> getSpeciesDetail(String speciesPid) async {
    if (!_openPlantbook.isConfigured) {
      final fallback = findKnownPlantSpecies(speciesPid);
      if (fallback != null) {
        return fallback;
      }
      throw ApiException(
        'Species "$speciesPid" is not in the offline catalog and OpenPlantbook '
        'credentials are not configured.',
      );
    }
    try {
      return await _openPlantbook.getPlantDetail(speciesPid);
    } on ApiException {
      final fallback = findKnownPlantSpecies(speciesPid);
      if (fallback != null) {
        return fallback;
      }
      rethrow;
    }
  }

  /// Saves a new plant (or replaces one with the same [plantEntityId]) using
  /// the optimal thresholds of [speciesPid] from OpenPlantbook (or the curated
  /// catalog when unconfigured/offline).
  Future<PlantProfile> savePlant({
    required String plantEntityId,
    required String customName,
    required String placementZone,
    required String speciesPid,
    int avatarStyleId = 0,
  }) async {
    final species = await getSpeciesDetail(speciesPid);
    final plant = plantProfileFromSpecies(
      plantEntityId: plantEntityId,
      customName: customName,
      placementZone: placementZone,
      avatarStyleId: avatarStyleId,
      species: species,
    );
    await _plantBox.put(plant);
    return plant;
  }

  /// Removes every plant and its cached telemetry (account deletion).
  Future<void> clearGarden() async {
    await _plantBox.clear();
    await _stateBox.clear();
  }

  /// Saves a pre-built [PlantProfile] directly into Hive (e.g. demo mode or
  /// offline creation without querying OpenPlantbook).
  Future<void> savePlantProfile(PlantProfile plant) => _plantBox.put(plant);

  /// Changes name, placement zone, species or avatar of an existing plant.
  Future<PlantProfile> updatePlant(
    String plantEntityId, {
    String? customName,
    String? placementZone,
    String? speciesPid,
    int? avatarStyleId,
  }) async {
    final existing = _plantBox.get(plantEntityId);
    if (existing == null) {
      throw StateError('Plant $plantEntityId does not exist.');
    }

    // A new species brings new OpenPlantbook thresholds and image (#28).
    if (speciesPid != null && speciesPid != existing.speciesPid) {
      final species = await getSpeciesDetail(speciesPid);
      final updated = plantProfileFromSpecies(
        plantEntityId: plantEntityId,
        customName: customName ?? existing.customName,
        placementZone: placementZone ?? existing.placementZone,
        avatarStyleId: avatarStyleId ?? existing.avatarStyleId,
        species: species,
      );
      await _plantBox.put(updated);
      return updated;
    }

    final updated = existing.copyWith(
      customName: customName,
      placementZone: placementZone,
      avatarStyleId: avatarStyleId,
    );
    await _plantBox.put(updated);
    return updated;
  }

  /// Re-downloads thresholds for a plant (e.g. after the species was updated
  /// in OpenPlantbook).
  Future<PlantProfile> refreshThresholds(String plantEntityId) async {
    final existing = _plantBox.get(plantEntityId);
    if (existing == null) {
      throw StateError('Plant $plantEntityId does not exist.');
    }
    final species = await _openPlantbook.getPlantDetail(existing.speciesPid);
    final updated = plantProfileFromSpecies(
      plantEntityId: existing.plantEntityId,
      customName: existing.customName,
      placementZone: existing.placementZone,
      avatarStyleId: existing.avatarStyleId,
      species: species,
    );
    await _plantBox.put(updated);
    return updated;
  }

  /// Logs a misting event for [plantEntityId] and persists the timestamp and
  /// count in Hive (#32).
  Future<PlantProfile> logMist(
    String plantEntityId, {
    DateTime? mistedAt,
  }) async {
    final existing = _plantBox.get(plantEntityId);
    if (existing == null) {
      throw StateError('Plant $plantEntityId does not exist.');
    }
    final updated = existing.copyWith(
      lastMistedAt: mistedAt ?? DateTime.now(),
      mistCount: existing.mistCount + 1,
    );
    await _plantBox.put(updated);
    return updated;
  }

  /// Removes a plant together with its cached state.
  Future<void> deletePlant(String plantEntityId) async {
    await _plantBox.delete(plantEntityId);
    await _stateBox.delete(plantEntityId);
  }

  /// Maps OpenPlantbook [species] thresholds onto a [PlantProfile].
  static PlantProfile plantProfileFromSpecies({
    required String plantEntityId,
    required String customName,
    required String placementZone,
    required int avatarStyleId,
    required PlantSpeciesDetail species,
  }) {
    return PlantProfile(
      plantEntityId: plantEntityId,
      customName: customName.trim().isEmpty
          ? species.displayPid
          : customName.trim(),
      placementZone: placementZone,
      speciesPid: species.pid,
      imageUrl: species.imageUrl ?? '',
      avatarStyleId: avatarStyleId,
      minSoilMoist: species.minSoilMoist ?? 0,
      maxSoilMoist: species.maxSoilMoist ?? 0,
      minTemp: species.minTemp ?? 0,
      maxTemp: species.maxTemp ?? 0,
      minEnvHumid: species.minEnvHumid ?? 0,
      maxEnvHumid: species.maxEnvHumid ?? 0,
      minLightLux: species.minLightLux ?? 0,
      maxLightLux: species.maxLightLux ?? 0,
      minDli: species.minDli ?? 0,
      maxDli: species.maxDli ?? 0,
    );
  }
}
