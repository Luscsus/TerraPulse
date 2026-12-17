import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../data/local/plant_profile_box.dart';
import '../../data/models/plant_species.dart';
import '../../data/repositories/plant_repository.dart';
import 'widgets/placement_zone_picker.dart';

/// State and actions of the Edit Plant screen (Issue #28): nickname,
/// placement zone and OpenPlantbook species of an existing plant.
class EditPlantController extends ChangeNotifier {
  EditPlantController({
    required PlantRepository plantRepository,
    required this.plant,
  }) : _plantRepository = plantRepository,
       _nickname = plant.customName,
       _placementZone = plant.placementZone,
       _zones = _zonesWith(
         knownPlacementZones(plantRepository.getPlants()),
         plant.placementZone,
       );

  final PlantRepository _plantRepository;

  /// The plant as it was when editing started.
  final PlantProfile plant;

  String _nickname;
  String get nickname => _nickname;

  String _placementZone;
  String get placementZone => _placementZone;

  final List<String> _zones;
  List<String> get zones => List.unmodifiable(_zones);

  /// Species picked in the search; `null` keeps [PlantProfile.speciesPid].
  PlantSpeciesSummary? _newSpecies;
  PlantSpeciesSummary? get newSpecies => _newSpecies;

  String get speciesPid => _newSpecies?.pid ?? plant.speciesPid;

  bool _isChangingSpecies = false;
  bool get isChangingSpecies => _isChangingSpecies;

  List<PlantSpeciesSummary> _searchResults = const [];
  List<PlantSpeciesSummary> get searchResults => _searchResults;
  bool _isSearching = false;
  bool get isSearching => _isSearching;
  String? _searchError;
  String? get searchError => _searchError;
  int _searchGeneration = 0;

  bool _isSaving = false;
  bool get isSaving => _isSaving;
  String? _saveError;
  String? get saveError => _saveError;

  bool _disposed = false;

  bool get hasChanges =>
      _nickname.trim() != plant.customName ||
      _placementZone != plant.placementZone ||
      speciesPid != plant.speciesPid;

  bool get canSave => hasChanges && !_isSaving && !_isChangingSpecies;

  void setNickname(String value) {
    _nickname = value;
    _notify();
  }

  void setPlacementZone(String zone) {
    _placementZone = zone;
    _notify();
  }

  /// Adds a custom placement zone (unless it already exists) and selects it.
  void addPlacementZone(String zone) {
    final name = canonicalZone(_zones, zone);
    if (name.isEmpty) {
      return;
    }
    if (!containsZone(_zones, name)) {
      _zones.add(name);
    }
    _placementZone = name;
    _notify();
  }

  /// Opens the species search ("Change").
  void startChangingSpecies() {
    _isChangingSpecies = true;
    _searchResults = const [];
    _searchError = null;
    _notify();
  }

  /// Closes the species search and keeps the current species.
  void cancelChangingSpecies() {
    _isChangingSpecies = false;
    _searchGeneration++;
    _isSearching = false;
    _notify();
  }

  void selectSpecies(PlantSpeciesSummary species) {
    _newSpecies = species.pid == plant.speciesPid ? null : species;
    _isChangingSpecies = false;
    _searchResults = const [];
    _notify();
  }

  /// Searches OpenPlantbook. Results of older queries are ignored.
  Future<void> searchSpecies(String query) async {
    final generation = ++_searchGeneration;
    if (query.trim().isEmpty) {
      _searchResults = const [];
      _searchError = null;
      _isSearching = false;
      _notify();
      return;
    }

    _isSearching = true;
    _searchError = null;
    _notify();

    try {
      final results = await _plantRepository.searchSpecies(query);
      if (generation != _searchGeneration) {
        return;
      }
      _searchResults = results;
      _searchError = results.isEmpty ? 'No species found for "$query".' : null;
    } on ApiException catch (e) {
      if (generation != _searchGeneration) {
        return;
      }
      _searchResults = const [];
      _searchError = e.message;
    }
    _isSearching = false;
    _notify();
  }

  /// Saves the changes. A new species also downloads its OpenPlantbook
  /// thresholds. Returns the updated plant, or `null` on error.
  Future<PlantProfile?> save() async {
    if (!canSave) {
      return null;
    }
    _isSaving = true;
    _saveError = null;
    _notify();

    final trimmed = _nickname.trim();
    try {
      final updated = await _plantRepository.updatePlant(
        plant.plantEntityId,
        customName: trimmed.isEmpty ? plant.customName : trimmed,
        placementZone: _placementZone,
        speciesPid: _newSpecies?.pid,
      );
      _isSaving = false;
      _notify();
      return updated;
    } on ApiException catch (e) {
      _isSaving = false;
      _saveError = e.isNetworkError
          ? 'No internet connection. Changing the species needs '
                'OpenPlantbook; try again when you are online.'
          : e.message;
      _notify();
      return null;
    }
  }

  static List<String> _zonesWith(List<String> zones, String zone) =>
      zone.trim().isEmpty || containsZone(zones, zone)
      ? zones
      : [...zones, zone];

  /// Deletes this plant and its cached telemetry from Hive (#31).
  Future<void> deletePlant() async {
    await _plantRepository.deletePlant(plant.plantEntityId);
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
