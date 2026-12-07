import '../../core/network/api_exception.dart';
import '../../core/network/terrapulse_api_client.dart';
import '../local/cached_plant_state_box.dart';
import '../models/history_point.dart';
import '../models/history_range.dart';
import '../models/latest_metric.dart';
import '../models/streak_summary.dart';

/// Result of [TelemetryRepository.refreshLatestStates].
class PlantStatesResult {
  const PlantStatesResult({required this.states, required this.isFromCache});

  /// Latest known state for each requested plant that has data.
  final List<CachedPlantState> states;

  /// `true` when the backend was unreachable and [states] come from
  /// `CachedPlantStateBox`.
  final bool isFromCache;
}

/// Reads telemetry from the FastAPI backend and keeps the last state of every
/// plant in `CachedPlantStateBox`, so the app keeps working offline.
class TelemetryRepository {
  TelemetryRepository({
    required TerraPulseApiClient apiClient,
    required this._stateBox,
  }) : _api = apiClient;

  final TerraPulseApiClient _api;
  final CachedPlantStateBox _stateBox;

  /// Cached state of one plant (shown immediately, before any refresh).
  CachedPlantState? getCachedState(String plantEntityId) =>
      _stateBox.get(plantEntityId);

  /// Cached states of all plants.
  List<CachedPlantState> getCachedStates() => _stateBox.getAll();

  /// Fetches the latest readings and health scores for [plantEntityIds] and
  /// updates the cache. When the device is offline, cached states are
  /// returned instead with [PlantStatesResult.isFromCache] set.
  Future<PlantStatesResult> refreshLatestStates(
    List<String> plantEntityIds,
  ) async {
    if (plantEntityIds.isEmpty) {
      return const PlantStatesResult(states: [], isFromCache: false);
    }

    final List<LatestMetric> metrics;
    try {
      metrics = await _api.getLatestMetrics(plantEntityIds, includeStale: true);
    } on ApiException catch (e) {
      if (!e.isNetworkError) {
        rethrow;
      }
      return PlantStatesResult(
        states: _cachedFor(plantEntityIds),
        isFromCache: true,
      );
    }

    final scores = await _healthScores(metrics.map((m) => m.plantEntityId));
    final states = [
      for (final metric in metrics)
        _toCachedState(
          metric,
          previous: _stateBox.get(metric.plantEntityId),
          healthScorePercent: scores[metric.plantEntityId],
        ),
    ];
    await _stateBox.putAll(states);
    return PlantStatesResult(states: states, isFromCache: false);
  }

  /// Aggregated history for the `24h` / `7d` / `30d` charts.
  Future<List<HistoryPoint>> getHistory(
    String plantEntityId, {
    HistoryRange range = HistoryRange.hours24,
  }) => _api.getHistory(plantEntityId, range: range);

  /// Daily health streak and health score of one plant.
  Future<StreakSummary> getStreaks(String plantEntityId) =>
      _api.getStreaks(plantEntityId);

  /// Loads the backend health score of each plant; plants whose request
  /// fails are left out (their previous cached score is kept).
  Future<Map<String, int>> _healthScores(Iterable<String> plantIds) async {
    final entries = await Future.wait(
      plantIds.map((id) async {
        try {
          final summary = await _api.getStreaks(id);
          return MapEntry(id, summary.healthScorePercent);
        } on ApiException {
          return null;
        }
      }),
    );
    return {
      for (final entry in entries)
        if (entry != null) entry.key: entry.value,
    };
  }

  List<CachedPlantState> _cachedFor(List<String> plantIds) =>
      plantIds.map(_stateBox.get).whereType<CachedPlantState>().toList();

  /// Converts a backend reading into the cached Hive representation.
  /// Missing values keep the previously cached value (or 0 if none).
  static CachedPlantState _toCachedState(
    LatestMetric metric, {
    CachedPlantState? previous,
    int? healthScorePercent,
  }) {
    return CachedPlantState(
      plantEntityId: metric.plantEntityId,
      lastUpdated: metric.time,
      plantState: metric.plantState ?? previous?.plantState ?? 'unknown',
      soilMoisture: metric.soilMoisture ?? previous?.soilMoisture ?? 0,
      temperature: metric.temperature ?? previous?.temperature ?? 0,
      airHumidity: metric.airHumidity ?? previous?.airHumidity ?? 0,
      illuminance: metric.illuminance ?? previous?.illuminance ?? 0,
      dli: metric.dli ?? previous?.dli ?? 0,
      vpd: metric.vapourPressureDeficit ?? previous?.vpd ?? 0,
      battery: metric.battery ?? previous?.battery ?? 0,
      healthScorePercent:
          healthScorePercent ?? previous?.healthScorePercent ?? 0,
    );
  }
}
