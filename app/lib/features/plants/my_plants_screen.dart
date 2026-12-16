import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/di/app_dependencies.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/botanical_colors.dart';
import '../../core/theme/botanical_icons.dart';
import '../../core/theme/botanical_motion.dart';
import '../../core/theme/botanical_tokens.dart';
import '../../core/theme/botanical_typography.dart';
import '../../core/widgets/botanical_card.dart';
import '../../core/widgets/staggered_entrance.dart';
import '../../core/widgets/telemetry_status_badge.dart';
import '../../core/widgets/terrapulse_app_bar.dart';
import '../../data/local/cached_plant_state_box.dart';
import '../../data/local/plant_profile_box.dart';
import '../../data/repositories/plant_repository.dart';
import '../../data/repositories/telemetry_repository.dart';
import 'plant_status_presenter.dart';
import 'widgets/plant_list_card.dart';

enum _PlantFilter { all, needsCare, healthy }

/// Plant list screen (`Plants` tab, Issue #13).
///
/// Displays all locally stored plants from [PlantRepository] alongside live or
/// cached sensor telemetry from [TelemetryRepository], quick health badges,
/// search/room filtering, and pull-to-refresh.
class MyPlantsScreen extends StatefulWidget {
  const MyPlantsScreen({
    super.key,
    this.initialPlants,
    this.initialStates,
    this.onRefreshOverride,
  });

  /// Optional seed data for isolated widget tests without Hive boxes.
  final List<PlantProfile>? initialPlants;
  final List<CachedPlantState>? initialStates;
  final Future<PlantStatesResult> Function(List<String> plantIds)?
  onRefreshOverride;

  @override
  State<MyPlantsScreen> createState() => _MyPlantsScreenState();
}

class _MyPlantsScreenState extends State<MyPlantsScreen> {
  final TextEditingController _searchController = TextEditingController();

  PlantRepository? _plantRepo;
  TelemetryRepository? _telemetryRepo;
  StreamSubscription<List<PlantProfile>>? _plantsSubscription;

  List<PlantProfile> _plants = const [];
  Map<String, CachedPlantState> _statesById = const {};

  bool _initialized = false;
  bool _isRefreshing = false;
  bool _isFromCache = false;
  String? _syncError;
  DateTime? _lastSyncedAt;

  bool _searchExpanded = false;
  bool _filtersExpanded = false;
  String _searchQuery = '';
  _PlantFilter _activeFilter = _PlantFilter.all;
  String? _selectedZone;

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
      _plantsSubscription = _plantRepo!.watchPlants().listen((updatedPlants) {
        if (!mounted) {
          return;
        }
        final prevIds = _plants.map((p) => p.plantEntityId).toSet();
        final nextIds = updatedPlants.map((p) => p.plantEntityId).toSet();
        setState(() {
          _plants = updatedPlants;
          if (_selectedZone != null &&
              !updatedPlants.any((p) => p.placementZone == _selectedZone)) {
            _selectedZone = null;
          }
        });
        _loadCachedStates();
        if (updatedPlants.isNotEmpty &&
            (nextIds.length != prevIds.length ||
                !nextIds.containsAll(prevIds))) {
          unawaited(_refreshTelemetry());
        }
      });

      if (_plants.isNotEmpty) {
        unawaited(_refreshTelemetry());
      }
    }
  }

  @override
  void dispose() {
    _plantsSubscription?.cancel();
    _searchController.dispose();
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

  Future<void> _refreshTelemetry() async {
    if (_plants.isEmpty) {
      return;
    }
    final plantIds = _plants.map((p) => p.plantEntityId).toList();
    if (_telemetryRepo == null && widget.onRefreshOverride == null) {
      return;
    }

    setState(() {
      _isRefreshing = true;
      _syncError = null;
    });

    try {
      final result = widget.onRefreshOverride != null
          ? await widget.onRefreshOverride!(plantIds)
          : await _telemetryRepo!.refreshLatestStates(plantIds);

      if (!mounted) {
        return;
      }
      setState(() {
        _statesById = {
          ..._statesById,
          for (final s in result.states) s.plantEntityId: s,
        };
        _isFromCache = result.isFromCache;
        _lastSyncedAt = DateTime.now();
        _isRefreshing = false;
      });
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isRefreshing = false;
        _isFromCache = true;
        _syncError = e.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isRefreshing = false;
        _isFromCache = true;
        _syncError = 'Could not reach TerraPulse API. Showing cached data.';
      });
    }
  }

  Future<void> _loadDemoGarden() async {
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
      });
      await _refreshTelemetry();
    } else {
      setState(() {
        _plants = demo;
      });
      await _refreshTelemetry();
    }
  }

  List<String> get _availableZones {
    final zones = <String>{};
    for (final plant in _plants) {
      final trimmed = plant.placementZone.trim();
      if (trimmed.isNotEmpty) {
        zones.add(trimmed);
      }
    }
    return zones.toList()..sort();
  }

  List<PlantProfile> get _filteredPlants {
    final query = _searchQuery.trim().toLowerCase();
    return _plants.where((plant) {
      if (_selectedZone != null && plant.placementZone != _selectedZone) {
        return false;
      }
      final status = evaluatePlantStatus(
        plant,
        _statesById[plant.plantEntityId],
      );
      if (_activeFilter == _PlantFilter.needsCare && !status.needsAction) {
        return false;
      }
      if (_activeFilter == _PlantFilter.healthy &&
          status.severity != PlantCareSeverity.healthy) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      return plant.customName.toLowerCase().contains(query) ||
          plant.speciesPid.toLowerCase().contains(query) ||
          plant.placementZone.toLowerCase().contains(query);
    }).toList();
  }

  int get _needsActionCount {
    var count = 0;
    for (final plant in _plants) {
      final status = evaluatePlantStatus(
        plant,
        _statesById[plant.plantEntityId],
      );
      if (status.needsAction || status.isLowBattery) {
        count++;
      }
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final filtered = _filteredPlants;
    final needsActionCount = _needsActionCount;
    final diagnosticSummary = buildDiagnosticSummary(_plants, _statesById);

    return Scaffold(
      appBar: TerraPulseAppBar(
        title: 'Plants',
        hasUnreadAlert: needsActionCount > 0,
        onNotificationsTap: () {
          final message = needsActionCount > 0
              ? '$needsActionCount plant(s) need attention.'
              : 'All plants look healthy!';
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        },
        onProfileTap: () => context.go(AppRoutes.settings),
      ),
      body: RefreshIndicator(
        color: BotanicalColors.primary,
        onRefresh: _refreshTelemetry,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            BotanicalTokens.screenPadding,
            BotanicalTokens.spaceMd,
            BotanicalTokens.screenPadding,
            BotanicalTokens.spaceXl,
          ),
          children: [
            _buildHeaderRow(textTheme),
            _CollapsibleSection(
              key: const Key('my_plants_search_section'),
              expanded: _searchExpanded,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _buildSearchField(),
              ),
            ),
            _CollapsibleSection(
              key: const Key('my_plants_filter_section'),
              expanded: _filtersExpanded && _plants.isNotEmpty,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _buildFilterBar(),
              ),
            ),
            const SizedBox(height: BotanicalTokens.spaceMd),
            _DiagnosticBanner(
              summary: diagnosticSummary,
              hasAlert: needsActionCount > 0,
              isFromCache: _isFromCache,
            ),
            if (_syncError != null) ...[
              const SizedBox(height: 10),
              _SyncNoticeBanner(message: _syncError!),
            ],
            const SizedBox(height: BotanicalTokens.spaceMd),
            if (_plants.isEmpty)
              _EmptyPlantsCard(
                onAddPlant: () => context.push(AppRoutes.addPlant),
                onLoadDemo: _loadDemoGarden,
              )
            else if (filtered.isEmpty)
              _NoMatchingPlantsCard(
                onResetFilters: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                    _activeFilter = _PlantFilter.all;
                    _selectedZone = null;
                  });
                },
              )
            else ...[
              for (var i = 0; i < filtered.length; i++) ...[
                StaggeredEntrance(
                  key: ValueKey('stagger_plant_${filtered[i].plantEntityId}'),
                  index: i,
                  child: PlantListCard(
                    plant: filtered[i],
                    cachedState: _statesById[filtered[i].plantEntityId],
                    status: evaluatePlantStatus(
                      filtered[i],
                      _statesById[filtered[i].plantEntityId],
                    ),
                    onTap: () => context.push(
                      AppRoutes.plantDetailsPath(filtered[i].plantEntityId),
                    ),
                  ),
                ),
                if (i < filtered.length - 1) const SizedBox(height: 12),
              ],
              const SizedBox(height: BotanicalTokens.spaceMd),
              _SensorSyncFooterCard(
                totalPlants: _plants.length,
                syncedCount: _plants
                    .where((p) => _statesById.containsKey(p.plantEntityId))
                    .length,
                isRefreshing: _isRefreshing,
                isFromCache: _isFromCache,
                lastSyncedAt: _lastSyncedAt,
                onRefreshTap: _refreshTelemetry,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderRow(TextTheme textTheme) {
    final hasActiveFilters =
        _activeFilter != _PlantFilter.all || _selectedZone != null;

    return Row(
      children: [
        Text('My Plants', style: textTheme.headlineLarge),
        const SizedBox(width: 10),
        TelemetryStatusBadge(
          label: '${_plants.length}',
          tone: TelemetryBadgeTone.healthy,
        ),
        const Spacer(),
        _CircleActionButton(
          key: const Key('my_plants_search_toggle'),
          glyph: _searchExpanded ? BotanicalGlyph.close : BotanicalGlyph.search,
          active: _searchExpanded || _searchQuery.isNotEmpty,
          tooltip: 'Search plants',
          onTap: () {
            setState(() {
              _searchExpanded = !_searchExpanded;
              if (!_searchExpanded) {
                _searchController.clear();
                _searchQuery = '';
              }
            });
          },
        ),
        const SizedBox(width: 8),
        _CircleActionButton(
          key: const Key('my_plants_filter_toggle'),
          glyph: BotanicalGlyph.filter,
          active: _filtersExpanded || hasActiveFilters,
          tooltip: 'Filter plants',
          onTap: () {
            setState(() {
              _filtersExpanded = !_filtersExpanded;
            });
          },
        ),
      ],
    );
  }

  Widget _buildSearchField() {
    return TextField(
      key: const Key('my_plants_search_field'),
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: (value) => setState(() => _searchQuery = value),
      decoration: InputDecoration(
        hintText: 'Search by name, species, or room...',
        prefixIcon: const Padding(
          padding: EdgeInsets.all(13),
          child: BotanicalIcon(
            BotanicalGlyph.search,
            color: BotanicalColors.mutedSlate,
            size: 18,
          ),
        ),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
                icon: const BotanicalIcon(BotanicalGlyph.close, size: 16),
              )
            : null,
      ),
    );
  }

  Widget _buildFilterBar() {
    final zones = _availableZones;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('filter_chip_all'),
            label: const Text('All'),
            selected:
                _activeFilter == _PlantFilter.all && _selectedZone == null,
            onSelected: (_) {
              setState(() {
                _activeFilter = _PlantFilter.all;
                _selectedZone = null;
              });
            },
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            key: const Key('filter_chip_needs_care'),
            label: const Text('Needs Care'),
            selected: _activeFilter == _PlantFilter.needsCare,
            onSelected: (_) {
              setState(() {
                _activeFilter = _activeFilter == _PlantFilter.needsCare
                    ? _PlantFilter.all
                    : _PlantFilter.needsCare;
              });
            },
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            key: const Key('filter_chip_healthy'),
            label: const Text('Healthy'),
            selected: _activeFilter == _PlantFilter.healthy,
            onSelected: (_) {
              setState(() {
                _activeFilter = _activeFilter == _PlantFilter.healthy
                    ? _PlantFilter.all
                    : _PlantFilter.healthy;
              });
            },
          ),
          for (final zone in zones) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(zone),
              selected: _selectedZone == zone,
              onSelected: (_) {
                setState(() {
                  _selectedZone = _selectedZone == zone ? null : zone;
                });
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _CollapsibleSection extends StatelessWidget {
  const _CollapsibleSection({
    required this.expanded,
    required this.child,
    super.key,
  });

  final bool expanded;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sizeDuration = BotanicalMotion.duration(
      context,
      BotanicalMotion.medium,
    );
    final fadeDuration = BotanicalMotion.duration(
      context,
      BotanicalMotion.fast,
    );

    return ClipRect(
      child: AnimatedSize(
        duration: sizeDuration,
        curve: BotanicalMotion.emphasizedDecelerate,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: fadeDuration,
          switchInCurve: BotanicalMotion.emphasizedDecelerate,
          switchOutCurve: BotanicalMotion.emphasizedAccelerate,
          child: expanded
              ? KeyedSubtree(key: const ValueKey('expanded'), child: child)
              : const SizedBox.shrink(key: ValueKey('collapsed')),
        ),
      ),
    );
  }
}

class _CircleActionButton extends StatelessWidget {
  const _CircleActionButton({
    required this.glyph,
    required this.active,
    required this.tooltip,
    required this.onTap,
    super.key,
  });

  final BotanicalGlyph glyph;
  final bool active;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? BotanicalColors.secondaryContainer
            : BotanicalColors.surfaceContainerLow,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: BotanicalIcon(
                glyph,
                size: 19,
                fillProgress: active ? 1.0 : 0.0,
                color: active
                    ? BotanicalColors.primary
                    : BotanicalColors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DiagnosticBanner extends StatelessWidget {
  const _DiagnosticBanner({
    required this.summary,
    required this.hasAlert,
    required this.isFromCache,
  });

  final String summary;
  final bool hasAlert;
  final bool isFromCache;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BotanicalCard.mint(
      child: Row(
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: BotanicalColors.secondaryContainer,
                    borderRadius: BotanicalTokens.borderRadiusMd,
                  ),
                  child: const Center(
                    child: BotanicalIcon(
                      BotanicalGlyph.brandLeaf,
                      color: BotanicalColors.primary,
                      size: 22,
                      fillProgress: 1.0,
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: hasAlert
                          ? BotanicalColors.alertAmber
                          : BotanicalColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: BotanicalIcon(
                        hasAlert
                            ? BotanicalGlyph.waterDrop
                            : BotanicalGlyph.sparkle,
                        size: 11,
                        color: BotanicalColors.onPrimary,
                        fillProgress: 1.0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Botanical Diagnostic',
                      style: textTheme.titleSmall?.copyWith(
                        color: BotanicalColors.deepForest,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (isFromCache) ...[
                      const SizedBox(width: 8),
                      const TelemetryStatusBadge(
                        label: 'Offline',
                        tone: TelemetryBadgeTone.offline,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  summary,
                  style: textTheme.bodySmall?.copyWith(
                    color: BotanicalColors.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncNoticeBanner extends StatelessWidget {
  const _SyncNoticeBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return BotanicalCard(
      backgroundColor: BotanicalColors.alertAmberSurface,
      borderColor: BotanicalColors.alertAmber.withValues(alpha: 0.35),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: BotanicalColors.tertiary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: BotanicalColors.tertiary),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPlantsCard extends StatelessWidget {
  const _EmptyPlantsCard({required this.onAddPlant, required this.onLoadDemo});

  final VoidCallback onAddPlant;
  final VoidCallback onLoadDemo;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BotanicalCard(
      padding: const EdgeInsets.all(BotanicalTokens.cardPaddingLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('No plants added yet', style: textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            'Pair a SOILSENS-V5W sensor to track soil moisture, light, and health scores, or load the 3 simulated demo plants to preview live API telemetry.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: BotanicalTokens.spaceMd),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                key: const Key('my_plants_add_button'),
                onPressed: onAddPlant,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Plant'),
              ),
              OutlinedButton.icon(
                key: const Key('my_plants_load_demo_button'),
                onPressed: onLoadDemo,
                icon: const Icon(Icons.science_outlined),
                label: const Text('Load Demo Garden'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoMatchingPlantsCard extends StatelessWidget {
  const _NoMatchingPlantsCard({required this.onResetFilters});

  final VoidCallback onResetFilters;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BotanicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('No matching plants', style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Try clearing your search query or switching back to all plants.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            key: const Key('my_plants_reset_filters_button'),
            onPressed: onResetFilters,
            child: const Text('Reset Filters'),
          ),
        ],
      ),
    );
  }
}

class _SensorSyncFooterCard extends StatelessWidget {
  const _SensorSyncFooterCard({
    required this.totalPlants,
    required this.syncedCount,
    required this.isRefreshing,
    required this.isFromCache,
    required this.lastSyncedAt,
    required this.onRefreshTap,
  });

  final int totalPlants;
  final int syncedCount;
  final bool isRefreshing;
  final bool isFromCache;
  final DateTime? lastSyncedAt;
  final VoidCallback onRefreshTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final title = isFromCache
        ? 'Offline cache active'
        : syncedCount == totalPlants
        ? 'All sensors online'
        : '$syncedCount/$totalPlants sensors reporting';

    final subtitle = isRefreshing
        ? 'Syncing latest readings...'
        : lastSyncedAt != null
        ? 'Last synced at ${_formatTime(lastSyncedAt!)}'
        : 'Pull down or tap sync to refresh telemetry';

    return BotanicalCard(
      backgroundColor: BotanicalColors.surfaceContainerLow,
      borderColor: BotanicalColors.surfaceContainerHigh,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: BotanicalColors.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.sensors_rounded,
                  color: BotanicalColors.primary,
                  size: 20,
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: isFromCache
                        ? BotanicalColors.alertAmber
                        : BotanicalColors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: BotanicalColors.surfaceContainerLow,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: BotanicalTypography.tabular(
                    textTheme.bodySmall!.copyWith(
                      color: BotanicalColors.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: BotanicalColors.surfaceContainer,
            borderRadius: BotanicalTokens.borderRadiusMd,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('my_plants_sync_button'),
              onTap: isRefreshing ? null : onRefreshTap,
              child: SizedBox(
                width: 40,
                height: 40,
                child: isRefreshing
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: BotanicalColors.primary,
                        ),
                      )
                    : const Icon(
                        Icons.sync_rounded,
                        color: BotanicalColors.onSurface,
                        size: 20,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
