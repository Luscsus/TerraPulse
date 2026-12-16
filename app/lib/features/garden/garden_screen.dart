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
import '../../core/widgets/terrapulse_app_bar.dart';
import '../../data/local/cached_plant_state_box.dart';
import '../../data/local/plant_profile_box.dart';
import '../../data/models/streak_summary.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/plant_repository.dart';
import '../../data/repositories/telemetry_repository.dart';
import '../plants/plant_status_presenter.dart';
import 'garden_presenter.dart';
import 'widgets/empty_garden_view.dart';
import 'widgets/virtual_garden_stage.dart';

/// Home screen (`Garden` tab, Issue #12).
///
/// Displays [EmptyGardenView] on first launch when no plants exist, and
/// transitions seamlessly to the interactive 3D Ambient Virtual Garden once
/// at least one plant is stored in Hive.
class GardenScreen extends StatefulWidget {
  const GardenScreen({
    super.key,
    this.initialPlants,
    this.initialStates,
    this.initialStreakDays,
    this.initialDisplayName,
    this.onRefreshOverride,
  });

  /// Optional seed values for isolated widget tests without Hive / HTTP.
  final List<PlantProfile>? initialPlants;
  final List<CachedPlantState>? initialStates;
  final int? initialStreakDays;
  final String? initialDisplayName;
  final Future<PlantStatesResult> Function(List<String> plantIds)?
  onRefreshOverride;

  @override
  State<GardenScreen> createState() => _GardenScreenState();
}

class _GardenScreenState extends State<GardenScreen> {
  AuthRepository? _authRepo;
  PlantRepository? _plantRepo;
  TelemetryRepository? _telemetryRepo;
  StreamSubscription<List<PlantProfile>>? _plantsSubscription;

  List<PlantProfile> _plants = const [];
  Map<String, CachedPlantState> _statesById = const {};

  bool _initialized = false;
  bool _isRefreshing = false;
  bool _isSimulating = false;
  bool _isFromCache = false;
  int _gardenStreakDays = 0;
  int _mistToken = 0;
  String? _selectedZone;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;

    final deps = AppScope.maybeOf(context);
    _authRepo = deps?.authRepository;
    _plantRepo = deps?.plantRepository;
    _telemetryRepo = deps?.telemetryRepository;

    _gardenStreakDays =
        widget.initialStreakDays ??
        _authRepo?.currentProfile?.currentGardenStreak ??
        0;

    if (widget.initialPlants != null) {
      _plants = List<PlantProfile>.unmodifiable(widget.initialPlants!);
      _statesById = {
        for (final s in widget.initialStates ?? const <CachedPlantState>[])
          s.plantEntityId: s,
      };
      return;
    }

    if (_plantRepo != null) {
      _plants = _plantRepo!.getPlants();
      _loadCachedStates();
      _plantsSubscription = _plantRepo!.watchPlants().listen((updated) {
        if (!mounted) {
          return;
        }
        final prevIds = _plants.map((p) => p.plantEntityId).toSet();
        final nextIds = updated.map((p) => p.plantEntityId).toSet();
        setState(() {
          _plants = updated;
          if (_selectedZone != null &&
              !updated.any((p) => p.placementZone == _selectedZone)) {
            _selectedZone = null;
          }
        });
        _loadCachedStates();
        if (updated.isNotEmpty &&
            (nextIds.length != prevIds.length ||
                !nextIds.containsAll(prevIds))) {
          unawaited(_refreshGarden());
        }
      });

      if (_plants.isNotEmpty) {
        unawaited(_refreshGarden());
      }
    }
  }

  @override
  void dispose() {
    _plantsSubscription?.cancel();
    super.dispose();
  }

  void _loadCachedStates() {
    final telemetryRepo = _telemetryRepo;
    if (telemetryRepo == null) {
      return;
    }
    final cached = telemetryRepo.getCachedStates();
    if (!mounted) {
      return;
    }
    setState(() {
      _statesById = {for (final s in cached) s.plantEntityId: s};
    });
  }

  Future<void> _refreshGarden() async {
    if (_plants.isEmpty) {
      return;
    }
    if (_telemetryRepo == null && widget.onRefreshOverride == null) {
      return;
    }

    final plantIds = _plants.map((p) => p.plantEntityId).toList();
    setState(() => _isRefreshing = true);

    try {
      final result = widget.onRefreshOverride != null
          ? await widget.onRefreshOverride!(plantIds)
          : await _telemetryRepo!.refreshLatestStates(plantIds);

      final streakSummaries = <StreakSummary>[];
      if (_telemetryRepo != null && !result.isFromCache) {
        await Future.wait(
          plantIds.map((id) async {
            try {
              final summary = await _telemetryRepo!.getStreaks(id);
              streakSummaries.add(summary);
            } on ApiException {
              // Keep local cached streak if a single request fails.
            }
          }),
        );
      }

      final nextStreak = computeGardenStreak(
        streakSummaries,
        fallbackStreak: _gardenStreakDays,
      );
      if (_authRepo != null && streakSummaries.isNotEmpty) {
        await _authRepo!.updateGardenStreak(
          currentStreak: nextStreak,
          evaluatedAt: DateTime.now(),
        );
      }

      if (!mounted) {
        return;
      }
      setState(() {
        _statesById = {
          ..._statesById,
          for (final s in result.states) s.plantEntityId: s,
        };
        _isFromCache = result.isFromCache;
        _gardenStreakDays = nextStreak;
        _isRefreshing = false;
      });
    } on ApiException {
      if (!mounted) {
        return;
      }
      setState(() {
        _isFromCache = true;
        _isRefreshing = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isFromCache = true;
        _isRefreshing = false;
      });
    }
  }

  Future<void> _simulateDemoGarden() async {
    setState(() => _isSimulating = true);
    final demo = demoPlantProfiles();
    final repo = _plantRepo;
    if (repo != null) {
      for (final plant in demo) {
        await repo.savePlantProfile(plant);
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _plants = repo.getPlants();
        _isSimulating = false;
      });
      await _refreshGarden();
    } else {
      setState(() {
        _plants = demo;
        _isSimulating = false;
      });
      await _refreshGarden();
    }
  }

  void _triggerQuickMist() {
    setState(() => _mistToken++);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Humidity care logged! Your virtual garden is refreshed.',
        ),
      ),
    );
  }

  List<PlantProfile> get _visiblePlants {
    if (_selectedZone == null) {
      return _plants;
    }
    return _plants
        .where((p) => p.placementZone == _selectedZone)
        .toList(growable: false);
  }

  Map<String, int> get _zoneCounts {
    final counts = <String, int>{};
    for (final plant in _plants) {
      final zone = plant.placementZone.trim();
      if (zone.isNotEmpty) {
        counts[zone] = (counts[zone] ?? 0) + 1;
      }
    }
    return counts;
  }

  @override
  Widget build(BuildContext context) {
    final displayName =
        widget.initialDisplayName ??
        _authRepo?.currentProfile?.displayName ??
        'Gardener';

    if (_plants.isEmpty) {
      return Scaffold(
        appBar: TerraPulseAppBar(
          title: 'Garden',
          onNotificationsTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('No active plant alerts.')),
            );
          },
          onProfileTap: () => context.go(AppRoutes.settings),
        ),
        body: EmptyGardenView(
          displayName: displayName,
          isSimulating: _isSimulating,
          onAddFirstPlant: () => context.push(AppRoutes.addPlant),
          onSimulateDemo: _simulateDemoGarden,
        ),
      );
    }

    final visible = _visiblePlants;
    final atmosphere = computeGardenAtmosphere(visible, _statesById);
    final allAtmosphere = computeGardenAtmosphere(_plants, _statesById);
    final zoneCounts = _zoneCounts;
    final textTheme = Theme.of(context).textTheme;
    final hour = DateTime.now().hour;

    final tempPart = atmosphere.averageTemperatureC != null
        ? '${atmosphere.averageTemperatureC!.toStringAsFixed(1)}°C • '
        : '';

    return Scaffold(
      appBar: TerraPulseAppBar(
        title: 'Garden',
        hasUnreadAlert: allAtmosphere.needsAnyCareCount > 0,
        onNotificationsTap: () {
          final msg = allAtmosphere.needsAnyCareCount > 0
              ? '${allAtmosphere.needsAnyCareCount} plant(s) need attention.'
              : 'All ${allAtmosphere.totalPlantCount} plants look healthy!';
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(msg)));
        },
        onProfileTap: () => context.go(AppRoutes.settings),
      ),
      body: RefreshIndicator(
        color: BotanicalColors.primary,
        onRefresh: _refreshGarden,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            BotanicalTokens.screenPadding,
            BotanicalTokens.spaceMd,
            BotanicalTokens.screenPadding,
            BotanicalTokens.spaceXl,
          ),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${greetingForHour(hour)}, $displayName',
                        style: textTheme.headlineLarge?.copyWith(fontSize: 24),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.wb_sunny_outlined,
                            size: 14,
                            color: BotanicalColors.primary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '$tempPart${atmosphere.lightingMood.label}',
                              style: BotanicalTypography.tabular(
                                textTheme.bodySmall!.copyWith(
                                  color: BotanicalColors.onSurfaceVariant,
                                  fontSize: 12.5,
                                ),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TelemetryStatusBadge(
                  key: const Key('garden_streak_badge'),
                  label: '$_gardenStreakDays-day streak',
                  tone: TelemetryBadgeTone.warning,
                  icon: Icons.local_fire_department_rounded,
                ),
              ],
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: Row(
                children: [
                  ChoiceChip(
                    key: const Key('garden_zone_all'),
                    label: Text('All (${_plants.length})'),
                    selected: _selectedZone == null,
                    onSelected: (_) => setState(() => _selectedZone = null),
                  ),
                  for (final entry in zoneCounts.entries) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      key: Key('garden_zone_${entry.key}'),
                      label: Text('${entry.key} (${entry.value})'),
                      selected: _selectedZone == entry.key,
                      onSelected: (_) {
                        setState(() {
                          _selectedZone = _selectedZone == entry.key
                              ? null
                              : entry.key;
                        });
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            VirtualGardenStage(
              plants: visible,
              statesById: _statesById,
              atmosphere: atmosphere,
              mistToken: _mistToken,
              onPlantTap: (id) => context.push(AppRoutes.plantDetailsPath(id)),
            ),
            const SizedBox(height: BotanicalTokens.spaceMd),
            Row(
              children: [
                Expanded(
                  child: _GardenQuickActionCard(
                    key: const Key('garden_hub_card'),
                    icon: Icons.eco_outlined,
                    iconBackground: BotanicalColors.secondaryContainer,
                    iconColor: BotanicalColors.primary,
                    title: 'TerraPulse Hub',
                    subtitle: _isRefreshing
                        ? 'Syncing sensors...'
                        : _isFromCache
                        ? 'Offline cache active'
                        : '${allAtmosphere.onlineSensorCount}/${allAtmosphere.totalPlantCount} sensors online',
                    onTap: _refreshGarden,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _GardenQuickActionCard(
                    key: const Key('garden_quick_mist_card'),
                    icon: Icons.air_rounded,
                    iconBackground: BotanicalColors.alertAmberSurface,
                    iconColor: BotanicalColors.tertiary,
                    title: 'Quick Mist',
                    subtitle: 'Log humidity care',
                    onTap: _triggerQuickMist,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GardenQuickActionCard extends StatelessWidget {
  const _GardenQuickActionCard({
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BotanicalCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBackground,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: BotanicalTypography.tabular(
                    textTheme.bodySmall!.copyWith(
                      color: BotanicalColors.secondary,
                    ),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
