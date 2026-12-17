import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/sensor_provisioning_client.dart';
import '../../data/local/plant_profile_box.dart';
import '../../data/models/known_plant_species.dart';
import '../../data/models/plant_species.dart';
import '../../data/repositories/plant_repository.dart';
import '../plants/widgets/placement_zone_picker.dart';

/// The three steps of the Add Sensor & Plant wizard.
enum WizardStep { hardwareSync, network, plantProfile }

/// Whether the phone currently reaches the sensor configuration portal.
enum SensorLinkStatus { unknown, checking, connected, notFound }

/// Progress of sending Wi-Fi + MQTT settings to the sensor.
enum ProvisioningStatus { idle, sending, success, failed }

/// Builds the next `plant_entity_id` for [localUserId], e.g. `usr_9f8a_s01`.
///
/// Numbers continue after the highest existing `_sNN` suffix so an id is not
/// reused while older telemetry for it may still exist in TimescaleDB.
String nextPlantEntityId(String localUserId, Iterable<String> existingIds) {
  final prefix = '${localUserId}_s';
  var highest = 0;
  for (final id in existingIds) {
    if (!id.startsWith(prefix)) {
      continue;
    }
    final number = int.tryParse(id.substring(prefix.length));
    if (number != null && number > highest) {
      highest = number;
    }
  }
  return '$prefix${(highest + 1).toString().padLeft(2, '0')}';
}

/// State and actions of the 3-step Add Sensor & Plant wizard (Issue #15).
///
/// 1. The user puts the `SOILSENS-V5W` into configuration mode and joins its
///    access point; [checkSensorLink] confirms the portal answers.
/// 2. [provisionSensor] sends the home Wi-Fi and the TerraPulse MQTT broker to
///    the sensor, with the generated [plantEntityId] as its node name.
/// 3. The user picks an OpenPlantbook species, nickname and placement zone;
///    [savePlant] stores the plant with its thresholds in Hive.
class AddPlantWizardController extends ChangeNotifier {
  AddPlantWizardController({
    required this._provisioningClient,
    required PlantRepository plantRepository,
    required String localUserId,
    String? reconfigurePlantEntityId,
  }) : _plantRepository = plantRepository,
       isReconfiguringSensor = reconfigurePlantEntityId != null,
       plantEntityId =
           reconfigurePlantEntityId ??
           nextPlantEntityId(
             localUserId,
             plantRepository.getPlants().map((p) => p.plantEntityId),
           ),
       _avatarStyleId = plantRepository.getPlants().length % 3,
       _zones = knownPlacementZones(plantRepository.getPlants());

  final SensorProvisioningClient _provisioningClient;
  final PlantRepository _plantRepository;
  final int _avatarStyleId;

  /// Id given to the sensor and used as the Hive / TimescaleDB key.
  final String plantEntityId;

  /// Steps 1–2 only, for an existing plant's new sensor or Wi-Fi (#28). The
  /// sensor gets the plant's existing id, so its history continues.
  final bool isReconfiguringSensor;

  /// Number of steps shown in the progress header.
  int get stepCount => isReconfiguringSensor ? 2 : 3;

  WizardStep _step = WizardStep.hardwareSync;
  WizardStep get step => _step;

  // Step 1
  SensorLinkStatus _linkStatus = SensorLinkStatus.unknown;
  SensorLinkStatus get linkStatus => _linkStatus;

  // Step 2
  ProvisioningStatus _provisioningStatus = ProvisioningStatus.idle;
  ProvisioningStatus get provisioningStatus => _provisioningStatus;
  String? _provisioningError;
  String? get provisioningError => _provisioningError;
  String? _provisionedSsid;
  String? get provisionedSsid => _provisionedSsid;
  bool _skippedProvisioning = false;
  bool get skippedProvisioning => _skippedProvisioning;

  // Step 3
  String _searchQuery = '';
  String get searchQuery => _searchQuery;
  List<PlantSpeciesSummary> _searchResults = const [];
  List<PlantSpeciesSummary> get searchResults => _searchResults;
  bool _isSearching = false;
  bool get isSearching => _isSearching;
  String? _searchError;
  String? get searchError => _searchError;
  int _searchGeneration = 0;

  PlantSpeciesSummary? _selectedSpecies;
  PlantSpeciesSummary? get selectedSpecies => _selectedSpecies;
  PlantSpeciesDetail? _selectedSpeciesDetail;
  PlantSpeciesDetail? get selectedSpeciesDetail => _selectedSpeciesDetail;
  int _detailGeneration = 0;
  String _nickname = '';
  String get nickname => _nickname;
  final List<String> _zones;

  /// Default zones, zones already used in the garden and zones created in
  /// this wizard (Issue #29).
  List<String> get zones => List.unmodifiable(_zones);
  String _placementZone = defaultPlacementZones.first;
  String get placementZone => _placementZone;

  /// Curated known houseplants with OpenPlantbook optimal thresholds.
  List<PlantSpeciesSummary> get popularSpecies =>
      _plantRepository.popularSpecies;

  /// Interactive species list shown in Step 3 (#38): filters known species
  /// immediately as the user types and merges live OpenPlantbook API results.
  List<PlantSpeciesSummary> get interactiveSpeciesList {
    final trimmed = _searchQuery.trim();
    if (trimmed.isEmpty && _searchResults.isEmpty) {
      return popularSpecies;
    }

    final merged = <String, PlantSpeciesSummary>{};
    for (final hit in _searchResults) {
      merged[hit.pid.toLowerCase()] = hit;
    }
    if (trimmed.isNotEmpty) {
      for (final local in searchKnownPlantSpecies(trimmed)) {
        merged.putIfAbsent(local.pid.toLowerCase(), () => local);
      }
    }
    return merged.values.toList(growable: false);
  }

  /// Updates the search text immediately on every keystroke so the interactive
  /// species list filters live while remote search debounces (#38).
  void updateSearchQuery(String query) {
    _searchQuery = query;
    if (query.trim().isEmpty) {
      _searchResults = const [];
      _searchError = null;
      _isSearching = false;
    }
    _notify();
  }

  /// Whether live OpenPlantbook API credentials are active.
  bool get isOpenPlantbookLive => _plantRepository.isOpenPlantbookConfigured;

  bool _isSaving = false;
  bool get isSaving => _isSaving;
  String? _saveError;
  String? get saveError => _saveError;

  bool _disposed = false;

  bool get canSave => _selectedSpecies != null && !_isSaving;

  /// Step 1: checks that the sensor portal on `192.168.4.1` answers.
  Future<void> checkSensorLink() async {
    _linkStatus = SensorLinkStatus.checking;
    _notify();
    final reachable = await _provisioningClient.isSensorReachable();
    _linkStatus = reachable
        ? SensorLinkStatus.connected
        : SensorLinkStatus.notFound;
    _notify();
  }

  /// Step 1 → 2, once the sensor access point is connected.
  void continueToNetwork() {
    if (_linkStatus != SensorLinkStatus.connected) {
      return;
    }
    _step = WizardStep.network;
    _notify();
  }

  /// Step 2: sends Wi-Fi and MQTT settings to the sensor.
  Future<bool> provisionSensor({
    required String ssid,
    required String password,
  }) async {
    final trimmedSsid = ssid.trim();
    if (trimmedSsid.isEmpty) {
      _provisioningStatus = ProvisioningStatus.failed;
      _provisioningError = 'Enter the name of your Wi-Fi network.';
      _notify();
      return false;
    }

    _provisioningStatus = ProvisioningStatus.sending;
    _provisioningError = null;
    _notify();

    try {
      await _provisioningClient.provision(
        SensorProvisioningConfig(
          plantEntityId: plantEntityId,
          wifiSsid: trimmedSsid,
          wifiPassword: password,
        ),
      );
    } on ApiException catch (e) {
      _provisioningStatus = ProvisioningStatus.failed;
      _provisioningError = e.message;
      _notify();
      return false;
    }

    _provisioningStatus = ProvisioningStatus.success;
    _provisionedSsid = trimmedSsid;
    _notify();
    return true;
  }

  /// Step 2 → 3 after a successful provisioning.
  void continueToPlantProfile() {
    if (_provisioningStatus != ProvisioningStatus.success) {
      return;
    }
    _step = WizardStep.plantProfile;
    _notify();
  }

  /// Jumps to step 3 for a sensor that already publishes to TerraPulse.
  void skipProvisioning() {
    _skippedProvisioning = true;
    _step = WizardStep.plantProfile;
    _notify();
  }

  /// Step 3: searches OpenPlantbook. Results of older queries are ignored.
  Future<void> searchSpecies(String query) async {
    _searchQuery = query;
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
      _searchError = results.isEmpty && searchKnownPlantSpecies(query).isEmpty
          ? 'No species found for "$query".'
          : null;
    } on ApiException catch (e) {
      if (generation != _searchGeneration) {
        return;
      }
      _searchResults = const [];
      _searchError = searchKnownPlantSpecies(query).isEmpty ? e.message : null;
    }
    _isSearching = false;
    _notify();
  }

  void selectSpecies(PlantSpeciesSummary species) {
    _selectedSpecies = species;
    _selectedSpeciesDetail = null;
    _searchQuery = '';
    _searchResults = const [];
    _searchError = null;
    _notify();
    unawaited(_loadSelectedSpeciesDetail(species.pid));
  }

  Future<void> _loadSelectedSpeciesDetail(String pid) async {
    final generation = ++_detailGeneration;
    try {
      final detail = await _plantRepository.getSpeciesDetail(pid);
      if (generation != _detailGeneration || _selectedSpecies?.pid != pid) {
        return;
      }
      _selectedSpeciesDetail = detail;
      _notify();
    } on ApiException {
      // Threshold preview is best-effort; savePlant() will surface errors.
    }
  }

  /// Returns to the species search ("Change").
  void clearSpecies() {
    _detailGeneration++;
    _selectedSpecies = null;
    _selectedSpeciesDetail = null;
    _notify();
  }

  void setNickname(String value) {
    _nickname = value;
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

  /// Saves the plant with OpenPlantbook thresholds. Returns `null` on error.
  Future<PlantProfile?> savePlant() async {
    final species = _selectedSpecies;
    if (species == null || _isSaving) {
      return null;
    }

    _isSaving = true;
    _saveError = null;
    _notify();

    try {
      final plant = await _plantRepository.savePlant(
        plantEntityId: plantEntityId,
        customName: _nickname,
        placementZone: _placementZone,
        speciesPid: species.pid,
        avatarStyleId: _avatarStyleId,
      );
      _isSaving = false;
      _notify();
      return plant;
    } on ApiException catch (e) {
      _isSaving = false;
      _saveError = e.isNetworkError
          ? 'No internet connection. Reconnect your phone to your home '
                'Wi-Fi and try again.'
          : e.message;
      _notify();
      return null;
    }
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
