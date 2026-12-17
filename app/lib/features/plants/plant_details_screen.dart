import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/di/app_dependencies.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/botanical_colors.dart';
import '../../core/theme/botanical_tokens.dart';
import '../../core/theme/botanical_typography.dart';
import '../../core/widgets/botanical_card.dart';
import '../../core/widgets/telemetry_status_badge.dart';
import '../../data/local/cached_plant_state_box.dart';
import '../../data/local/plant_profile_box.dart';
import '../../data/models/history_point.dart';
import '../../data/models/history_range.dart';
import '../../data/models/streak_summary.dart';
import '../../data/repositories/plant_repository.dart';
import '../../data/repositories/telemetry_repository.dart';
import 'plant_details_presenter.dart';
import 'plant_status_presenter.dart';
import 'widgets/plant_history_chart_card.dart';
import 'widgets/plant_list_card.dart';
import 'widgets/telemetry_metric_card.dart';

/// Detailed telemetry, OpenPlantbook thresholds, and interactive `24h` / `7d` /
/// `30d` historical charts screen (`/plants/:id`, Issue #14).
class PlantDetailsScreen extends StatefulWidget {
  const PlantDetailsScreen({
    required this.plantEntityId,
    super.key,
    this.initialPlant,
    this.initialState,
    this.initialHistory,
    this.initialStreaks,
    this.onLoadHistoryOverride,
  });

  final String plantEntityId;

  /// Optional overrides for isolated widget tests without Hive / HTTP.
  final PlantProfile? initialPlant;
  final CachedPlantState? initialState;
  final List<HistoryPoint>? initialHistory;
  final StreakSummary? initialStreaks;
  final Future<List<HistoryPoint>> Function(HistoryRange range)?
  onLoadHistoryOverride;

  @override
  State<PlantDetailsScreen> createState() => _PlantDetailsScreenState();
}

class _PlantDetailsScreenState extends State<PlantDetailsScreen> {
  PlantRepository? _plantRepo;
  TelemetryRepository? _telemetryRepo;

  PlantProfile? _plant;
  CachedPlantState? _state;
  StreakSummary? _streaks;

  HistoryRange _selectedRange = HistoryRange.hours24;
  DetailChartMetric _selectedMetric = DetailChartMetric.soilMoisture;
  final Map<HistoryRange, List<HistoryPoint>> _historyCache = {};

  bool _initialized = false;
  bool _isRefreshingTelemetry = false;
  bool _isLoadingHistory = false;
  bool _isFromCache = false;
  String? _historyError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;

    final deps = AppScope.maybeOf(context);
    _plantRepo = deps?.plantRepository;
    _telemetryRepo = deps?.telemetryRepository;

    _plant = widget.initialPlant ?? _plantRepo?.getPlant(widget.plantEntityId);
    _state =
        widget.initialState ??
        _telemetryRepo?.getCachedState(widget.plantEntityId);
    _streaks = widget.initialStreaks;

    if (widget.initialHistory != null) {
      _historyCache[_selectedRange] = widget.initialHistory!;
    } else if (_telemetryRepo != null || widget.onLoadHistoryOverride != null) {
      unawaited(_loadAll());
    }
  }

  Future<void> _loadAll({bool forceReloadHistory = false}) async {
    await Future.wait([
      _refreshLatestAndStreaks(),
      _loadHistory(_selectedRange, force: forceReloadHistory),
    ]);
  }

  Future<void> _refreshLatestAndStreaks() async {
    final telemetryRepo = _telemetryRepo;
    if (telemetryRepo == null || widget.plantEntityId.isEmpty) {
      return;
    }

    setState(() => _isRefreshingTelemetry = true);

    try {
      final latestResult = await telemetryRepo.refreshLatestStates([
        widget.plantEntityId,
      ]);
      StreakSummary? streaks;
      try {
        streaks = await telemetryRepo.getStreaks(widget.plantEntityId);
      } on ApiException {
        streaks = _streaks;
      }

      if (!mounted) {
        return;
      }
      setState(() {
        if (latestResult.states.isNotEmpty) {
          _state = latestResult.states.first;
        }
        _isFromCache = latestResult.isFromCache;
        _streaks = streaks ?? _streaks;
        _isRefreshingTelemetry = false;
      });
    } on ApiException {
      if (!mounted) {
        return;
      }
      setState(() {
        _isFromCache = true;
        _isRefreshingTelemetry = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isFromCache = true;
        _isRefreshingTelemetry = false;
      });
    }
  }

  Future<void> _loadHistory(HistoryRange range, {bool force = false}) async {
    if (!force && _historyCache.containsKey(range)) {
      return;
    }
    if (_telemetryRepo == null && widget.onLoadHistoryOverride == null) {
      return;
    }

    setState(() {
      _isLoadingHistory = true;
      _historyError = null;
    });

    try {
      final points = widget.onLoadHistoryOverride != null
          ? await widget.onLoadHistoryOverride!(range)
          : await _telemetryRepo!.getHistory(
              widget.plantEntityId,
              range: range,
            );

      if (!mounted) {
        return;
      }
      setState(() {
        _historyCache[range] = points;
        if (range == _selectedRange) {
          _isLoadingHistory = false;
        }
      });
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        if (range == _selectedRange) {
          _isLoadingHistory = false;
          _historyError = e.isNetworkError
              ? 'Offline — connect to TerraPulse API to view ${range.apiValue} history.'
              : e.message;
        }
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        if (range == _selectedRange) {
          _isLoadingHistory = false;
          _historyError = 'Could not load ${range.apiValue} history.';
        }
      });
    }
  }

  void _onRangeSelected(HistoryRange range) {
    if (_selectedRange == range) {
      return;
    }
    setState(() {
      _selectedRange = range;
      _historyError = null;
    });
    unawaited(_loadHistory(range));
  }

  void _showThresholdsSheet() {
    final plant = _plant;
    final state = _state;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Optimal OpenPlantbook Thresholds',
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  plant != null
                      ? formatSpeciesName(plant.speciesPid)
                      : widget.plantEntityId,
                  style: BotanicalTypography.speciesItalic,
                ),
                const SizedBox(height: 16),
                _ThresholdRow(
                  label: 'Soil Moisture',
                  current: state != null
                      ? '${state.soilMoisture.toStringAsFixed(1)}%'
                      : '—',
                  range: plant != null && plant.maxSoilMoist > 0
                      ? '${plant.minSoilMoist.round()}–${plant.maxSoilMoist.round()}%'
                      : 'Not set',
                ),
                _ThresholdRow(
                  label: 'Temperature',
                  current: state != null
                      ? '${state.temperature.toStringAsFixed(1)} °C'
                      : '—',
                  range: plant != null && plant.maxTemp > 0
                      ? '${plant.minTemp.round()}–${plant.maxTemp.round()} °C'
                      : 'Not set',
                ),
                _ThresholdRow(
                  label: 'Air Humidity',
                  current: state != null
                      ? '${state.airHumidity.round()}%'
                      : '—',
                  range: plant != null && plant.maxEnvHumid > 0
                      ? '${plant.minEnvHumid.round()}–${plant.maxEnvHumid.round()}%'
                      : 'Not set',
                ),
                _ThresholdRow(
                  label: 'Illuminance',
                  current: state != null
                      ? '${formatLuxValue(state.illuminance)} lx'
                      : '—',
                  range: plant != null && plant.maxLightLux > 0
                      ? '${formatLuxValue(plant.minLightLux)}–${formatLuxValue(plant.maxLightLux)} lx'
                      : 'Not set',
                ),
                _ThresholdRow(
                  label: 'Daily Light Integral (DLI)',
                  current: state != null
                      ? '${state.dli.toStringAsFixed(1)} mol/m²/d'
                      : '—',
                  range: plant != null && plant.maxDli > 0
                      ? '${plant.minDli.toStringAsFixed(1)}–${plant.maxDli.toStringAsFixed(1)} DLI'
                      : 'Not set',
                ),
                _ThresholdRow(
                  label: 'Vapour Pressure Deficit (VPD)',
                  current: state != null
                      ? '${state.vpd.toStringAsFixed(2)} kPa'
                      : '—',
                  range: '0.4–1.6 kPa',
                  isLast: true,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Opens Edit Plant (#28) and shows the saved changes on return.
  Future<void> _openEditor() async {
    await context.push<bool>(AppRoutes.editPlantPath(widget.plantEntityId));
    if (!mounted) {
      return;
    }
    final updated = _plantRepo?.getPlant(widget.plantEntityId);
    if (updated != null) {
      setState(() => _plant = updated);
    }
  }

  /// Logs a misting event specifically for this plant (#32).
  Future<void> _logMist() async {
    final plant = _plant;
    if (plant == null) {
      return;
    }
    final now = DateTime.now();
    PlantProfile updated;
    if (_plantRepo != null && _plantRepo!.getPlant(plant.plantEntityId) != null) {
      updated = await _plantRepo!.logMist(plant.plantEntityId, mistedAt: now);
    } else {
      updated = plant.copyWith(
        lastMistedAt: now,
        mistCount: plant.mistCount + 1,
      );
    }
    if (!mounted) {
      return;
    }
    setState(() => _plant = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Misting logged for ${updated.customName}.'),
      ),
    );
  }

  /// Confirms and deletes this plant and its cached telemetry (#31).
  Future<void> _confirmDeletePlant() async {
    final plant = _plant;
    if (plant == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete "${plant.customName}"?'),
        content: const Text(
          'This removes the plant and its cached readings from this device. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('plant_details_confirm_delete_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: BotanicalColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await _plantRepo?.deletePlant(plant.plantEntityId);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${plant.customName} was removed.')),
    );
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.plants);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plant = _plant;
    final state = _state;
    final streaks = _streaks;
    final displayTitle = plant?.customName ?? widget.plantEntityId;
    final speciesText = plant != null
        ? formatSpeciesName(plant.speciesPid)
        : (streaks?.species != null
              ? formatSpeciesName(streaks!.species!)
              : 'Sensor Entity');

    final status = plant != null
        ? evaluatePlantStatus(plant, state)
        : _fallbackStatus(state, streaks);

    final insight = buildConditionInsight(
      plant: plant,
      state: state,
      streaks: streaks,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plant Details'),
        actions: [
          if (plant != null && _plantRepo != null)
            IconButton(
              key: const Key('plant_details_edit_button'),
              tooltip: 'Edit plant',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _openEditor,
            ),
          if (plant != null)
            IconButton(
              key: const Key('plant_details_delete_button'),
              tooltip: 'Delete plant',
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: BotanicalColors.error,
              ),
              onPressed: _confirmDeletePlant,
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Material(
              color: BotanicalColors.primary,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.go(AppRoutes.settings),
                child: const SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: BotanicalColors.onPrimary,
                    size: 19,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: BotanicalColors.primary,
        onRefresh: () => _loadAll(forceReloadHistory: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            BotanicalTokens.screenPadding,
            BotanicalTokens.spaceSm,
            BotanicalTokens.screenPadding,
            BotanicalTokens.spaceXl,
          ),
          children: [
            _PlantHeaderCard(
              plantEntityId: widget.plantEntityId,
              title: displayTitle,
              species: speciesText,
              imageUrl: plant?.imageUrl ?? '',
              avatarStyleId: plant?.avatarStyleId ?? 0,
              batteryPercent: state?.battery,
              status: status,
              streakDays: streaks?.currentStreak,
            ),
            const SizedBox(height: 12),
            _SensorConnectionStrip(
              plantEntityId: widget.plantEntityId,
              isFromCache: _isFromCache,
              isRefreshing: _isRefreshingTelemetry,
              lastUpdated: state?.lastUpdated,
              onRefreshTap: () => _loadAll(forceReloadHistory: true),
            ),
            const SizedBox(height: BotanicalTokens.spaceMd),
            _buildTelemetryGrid(plant, state),
            const SizedBox(height: BotanicalTokens.spaceMd),
            PlantHistoryChartCard(
              selectedRange: _selectedRange,
              selectedMetric: _selectedMetric,
              points: _historyCache[_selectedRange] ?? const [],
              isLoading: _isLoadingHistory,
              plant: plant,
              errorMessage: _historyError,
              onRangeChanged: _onRangeSelected,
              onMetricChanged: (metric) =>
                  setState(() => _selectedMetric = metric),
              onRetry: () => _loadHistory(_selectedRange, force: true),
            ),
            const SizedBox(height: BotanicalTokens.spaceMd),
            _ConditionInsightCard(
              title: insight.title,
              body: insight.body,
              isWarning: insight.isWarning,
            ),
            if (plant != null) ...[
              const SizedBox(height: BotanicalTokens.spaceMd),
              _PlantMistTrackingCard(
                plant: plant,
                onLogMist: _logMist,
              ),
            ],
            const SizedBox(height: BotanicalTokens.spaceMd),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('plant_details_thresholds_button'),
                    onPressed: _showThresholdsSheet,
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: const Text('Thresholds'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('plant_details_sync_button'),
                    onPressed: _isRefreshingTelemetry
                        ? null
                        : () => _loadAll(forceReloadHistory: true),
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('Sync Now'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTelemetryGrid(PlantProfile? plant, CachedPlantState? state) {
    final moistureStatus = plant != null
        ? evaluateMetricRange(
            state?.soilMoisture,
            plant.minSoilMoist,
            plant.maxSoilMoist,
          )
        : MetricRangeStatus.unknown;
    final tempStatus = plant != null
        ? evaluateMetricRange(state?.temperature, plant.minTemp, plant.maxTemp)
        : MetricRangeStatus.unknown;
    final humidityStatus = plant != null
        ? evaluateMetricRange(
            state?.airHumidity,
            plant.minEnvHumid,
            plant.maxEnvHumid,
          )
        : MetricRangeStatus.unknown;
    final dliStatus = plant != null
        ? evaluateMetricRange(state?.dli, plant.minDli, plant.maxDli)
        : MetricRangeStatus.unknown;

    final dliLabel = state != null
        ? '${state.dli.toStringAsFixed(1)} DLI • ${dliStatus == MetricRangeStatus.optimal
              ? 'Optimal'
              : dliStatus == MetricRangeStatus.low
              ? 'Low'
              : dliStatus == MetricRangeStatus.high
              ? 'High'
              : 'Active'}'
        : (plant != null && plant.maxDli > 0
              ? 'Optimal: ${plant.minDli.toStringAsFixed(1)}–${plant.maxDli.toStringAsFixed(1)} DLI'
              : 'Awaiting reading');

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TelemetryMetricCard(
                key: const Key('metric_card_moisture'),
                label: 'Soil Moisture',
                valueText: state != null
                    ? state.soilMoisture.round().toString()
                    : '—',
                unitText: state != null ? '%' : '',
                optimalText: plant != null && plant.maxSoilMoist > 0
                    ? 'Optimal: ${plant.minSoilMoist.round()}–${plant.maxSoilMoist.round()}%'
                    : 'No target set',
                icon: Icons.water_drop_outlined,
                iconBackground: BotanicalColors.mintHighlight,
                iconColor: BotanicalColors.primary,
                status: moistureStatus,
                selected: _selectedMetric == DetailChartMetric.soilMoisture,
                onTap: () => setState(
                  () => _selectedMetric = DetailChartMetric.soilMoisture,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TelemetryMetricCard(
                key: const Key('metric_card_temperature'),
                label: 'Temperature',
                valueText: state != null
                    ? state.temperature.toStringAsFixed(1)
                    : '—',
                unitText: state != null ? '°C' : '',
                optimalText: plant != null && plant.maxTemp > 0
                    ? 'Optimal: ${plant.minTemp.round()}–${plant.maxTemp.round()}°C'
                    : 'No target set',
                icon: Icons.thermostat_outlined,
                iconBackground: BotanicalColors.surfaceContainer,
                iconColor: BotanicalColors.secondary,
                status: tempStatus,
                selected: _selectedMetric == DetailChartMetric.temperature,
                onTap: () => setState(
                  () => _selectedMetric = DetailChartMetric.temperature,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TelemetryMetricCard(
                key: const Key('metric_card_humidity'),
                label: 'Air Humidity',
                valueText: state != null
                    ? state.airHumidity.round().toString()
                    : '—',
                unitText: state != null ? '%' : '',
                optimalText: plant != null && plant.maxEnvHumid > 0
                    ? 'Optimal: ${plant.minEnvHumid.round()}–${plant.maxEnvHumid.round()}%'
                    : 'No target set',
                icon: Icons.opacity_rounded,
                iconBackground: BotanicalColors.surfaceContainer,
                iconColor: BotanicalColors.primary,
                status: humidityStatus,
                selected: _selectedMetric == DetailChartMetric.airHumidity,
                onTap: () => setState(
                  () => _selectedMetric = DetailChartMetric.airHumidity,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TelemetryMetricCard(
                key: const Key('metric_card_light'),
                label: 'Light / DLI',
                valueText: state != null
                    ? formatLuxValue(state.illuminance)
                    : '—',
                unitText: state != null ? 'lx' : '',
                optimalText: dliLabel,
                icon: Icons.wb_sunny_outlined,
                iconBackground: BotanicalColors.alertAmberSurface,
                iconColor: BotanicalColors.tertiary,
                status: dliStatus,
                selected: _selectedMetric == DetailChartMetric.illuminance,
                onTap: () => setState(
                  () => _selectedMetric = DetailChartMetric.illuminance,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  PlantStatusPresentation _fallbackStatus(
    CachedPlantState? state,
    StreakSummary? streaks,
  ) {
    if (state == null && streaks == null) {
      return const PlantStatusPresentation(
        severity: PlantCareSeverity.noData,
        badgeLabel: 'Awaiting Sensor',
        badgeTone: TelemetryBadgeTone.offline,
        badgeIcon: Icons.sensors_off_rounded,
        indicatorColor: BotanicalColors.mutedSlate,
        isLowBattery: false,
      );
    }
    final score =
        streaks?.healthScorePercent ?? state?.healthScorePercent ?? 100;
    return PlantStatusPresentation(
      severity: PlantCareSeverity.healthy,
      badgeLabel: 'Healthy $score%',
      badgeTone: TelemetryBadgeTone.healthy,
      badgeIcon: Icons.eco_outlined,
      indicatorColor: BotanicalColors.primaryContainer,
      isLowBattery: state != null && state.battery > 0 && state.battery < 20,
    );
  }
}

class _PlantHeaderCard extends StatelessWidget {
  const _PlantHeaderCard({
    required this.plantEntityId,
    required this.title,
    required this.species,
    required this.imageUrl,
    required this.avatarStyleId,
    required this.status,
    this.batteryPercent,
    this.streakDays,
  });

  final String plantEntityId;
  final String title;
  final String species;
  final String imageUrl;
  final int avatarStyleId;
  final double? batteryPercent;
  final PlantStatusPresentation status;
  final int? streakDays;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasBattery = batteryPercent != null && batteryPercent! > 0;
    final isLowBattery = hasBattery && batteryPercent! < 20;

    return BotanicalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Hero(
                tag: PlantListCard.avatarHeroTag(plantEntityId),
                child: ClipRRect(
                  borderRadius: BotanicalTokens.borderRadiusLg,
                  child: imageUrl.trim().isNotEmpty
                      ? Image.network(
                          imageUrl,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              _HeaderPlantAvatar(avatarStyleId: avatarStyleId),
                        )
                      : _HeaderPlantAvatar(avatarStyleId: avatarStyleId),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            species,
                            style: BotanicalTypography.speciesItalic,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (hasBattery) ...[
                          const SizedBox(width: 6),
                          const Text(
                            '•',
                            style: TextStyle(color: BotanicalColors.mutedSlate),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            isLowBattery
                                ? Icons.battery_alert_rounded
                                : Icons.battery_charging_full_rounded,
                            size: 14,
                            color: isLowBattery
                                ? BotanicalColors.error
                                : BotanicalColors.primary,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${batteryPercent!.round()}%',
                            style: BotanicalTypography.tabular(
                              textTheme.labelMedium!.copyWith(
                                color: isLowBattery
                                    ? BotanicalColors.error
                                    : BotanicalColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              TelemetryStatusBadge(
                label: status.badgeLabel,
                tone: status.badgeTone,
                showDot: true,
              ),
              if (streakDays != null && streakDays! > 0)
                TelemetryStatusBadge(
                  label: '$streakDays-day streak',
                  tone: TelemetryBadgeTone.warning,
                  icon: Icons.local_fire_department_rounded,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderPlantAvatar extends StatelessWidget {
  const _HeaderPlantAvatar({required this.avatarStyleId});

  final int avatarStyleId;

  static const _gradients = <List<Color>>[
    [Color(0xFFD8F3DC), Color(0xFF95D5B2)],
    [Color(0xFFE9F5DB), Color(0xFFB5E48C)],
    [Color(0xFFD9ED92), Color(0xFF76C893)],
    [Color(0xFFE0F2FE), Color(0xFF99E2B4)],
  ];

  static const _icons = <IconData>[
    Icons.eco_rounded,
    Icons.local_florist_rounded,
    Icons.park_rounded,
    Icons.spa_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final styleIndex = avatarStyleId.abs() % _gradients.length;

    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _gradients[styleIndex],
        ),
      ),
      child: Icon(
        _icons[styleIndex],
        size: 28,
        color: BotanicalColors.deepForest,
      ),
    );
  }
}

class _SensorConnectionStrip extends StatelessWidget {
  const _SensorConnectionStrip({
    required this.plantEntityId,
    required this.isFromCache,
    required this.isRefreshing,
    required this.lastUpdated,
    required this.onRefreshTap,
  });

  final String plantEntityId;
  final bool isFromCache;
  final bool isRefreshing;
  final DateTime? lastUpdated;
  final VoidCallback onRefreshTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BotanicalCard(
      backgroundColor: BotanicalColors.surfaceContainerLow,
      borderColor: BotanicalColors.surfaceContainerHigh,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(
            Icons.sensors_rounded,
            size: 18,
            color: isFromCache
                ? BotanicalColors.alertAmber
                : BotanicalColors.primary,
          ),
          const SizedBox(width: 8),
          Text('SOILSENS-V5W', style: textTheme.labelLarge),
          const SizedBox(width: 8),
          Flexible(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: BotanicalColors.surfaceContainer,
                borderRadius: BotanicalTokens.borderRadiusPill,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  isFromCache ? 'Cached · $plantEntityId' : 'Wi-Fi · MQTT',
                  style: textTheme.labelSmall?.copyWith(
                    color: BotanicalColors.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          const Spacer(),
          InkWell(
            onTap: isRefreshing ? null : onRefreshTap,
            borderRadius: BotanicalTokens.borderRadiusSm,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isRefreshing)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: BotanicalColors.primary,
                      ),
                    )
                  else
                    const Icon(
                      Icons.sync_rounded,
                      size: 15,
                      color: BotanicalColors.primary,
                    ),
                  const SizedBox(width: 4),
                  Text(
                    formatRelativeAge(lastUpdated),
                    style: BotanicalTypography.tabular(
                      textTheme.bodySmall!.copyWith(
                        color: BotanicalColors.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConditionInsightCard extends StatelessWidget {
  const _ConditionInsightCard({
    required this.title,
    required this.body,
    required this.isWarning,
  });

  final String title;
  final String body;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BotanicalCard(
      backgroundColor: isWarning
          ? BotanicalColors.alertAmberSurface
          : BotanicalColors.surfaceContainerLow,
      borderColor: isWarning
          ? BotanicalColors.alertAmber.withValues(alpha: 0.35)
          : BotanicalColors.surfaceContainerHigh,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isWarning
                  ? BotanicalColors.tertiaryFixed
                  : BotanicalColors.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isWarning
                  ? Icons.water_drop_outlined
                  : Icons.psychology_alt_outlined,
              color: isWarning
                  ? BotanicalColors.tertiary
                  : BotanicalColors.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleSmall?.copyWith(
                    color: isWarning
                        ? BotanicalColors.tertiary
                        : BotanicalColors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(body, style: textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThresholdRow extends StatelessWidget {
  const _ThresholdRow({
    required this.label,
    required this.current,
    required this.range,
    this.isLast = false,
  });

  final String label;
  final String current;
  final String range;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(child: Text(label, style: textTheme.bodyMedium)),
              Text(
                current,
                style: BotanicalTypography.tabular(textTheme.labelLarge!),
              ),
              const SizedBox(width: 12),
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: BotanicalColors.mintWash,
                  borderRadius: BotanicalTokens.borderRadiusPill,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Text(
                    range,
                    style: BotanicalTypography.tabular(
                      textTheme.labelSmall!.copyWith(
                        color: BotanicalColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!isLast) const Divider(),
      ],
    );
  }
}

/// Per-plant misting care tracker (#32) replacing the global Quick Mist card.
class _PlantMistTrackingCard extends StatelessWidget {
  const _PlantMistTrackingCard({
    required this.plant,
    required this.onLogMist,
  });

  final PlantProfile plant;
  final VoidCallback onLogMist;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final lastMistedText = plant.lastMistedAt == null
        ? 'Not misted yet'
        : 'Last misted ${formatRelativeAge(plant.lastMistedAt)}';
    final countLabel = plant.mistCount == 1
        ? '1 mist logged'
        : '${plant.mistCount} mists logged';

    return BotanicalCard(
      key: const Key('plant_details_mist_card'),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: BotanicalColors.alertAmberSurface,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.air_rounded,
              color: BotanicalColors.tertiary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mist Care Tracking',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$lastMistedText • $countLabel',
                  key: const Key('plant_details_mist_summary'),
                  style: BotanicalTypography.tabular(
                    textTheme.bodySmall!.copyWith(
                      color: BotanicalColors.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            key: const Key('plant_details_mist_button'),
            onPressed: onLogMist,
            icon: const Icon(Icons.water_drop_outlined, size: 16),
            label: const Text('Mist'),
          ),
        ],
      ),
    );
  }
}
