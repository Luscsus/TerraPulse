import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/di/app_dependencies.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/theme/botanical_colors.dart';
import '../../core/theme/botanical_tokens.dart';
import '../../core/widgets/botanical_card.dart';
import '../../core/widgets/telemetry_status_badge.dart';
import '../../core/widgets/terrapulse_app_bar.dart';

/// Plant list screen (`Plants` tab).
///
/// Full plant cards, live health diagnostics, and offline refresh will be
/// implemented in Issue #13.
class MyPlantsScreen extends StatelessWidget {
  const MyPlantsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final plantCount =
        AppScope.maybeOf(context)?.plantRepository.getPlants().length ?? 0;

    return Scaffold(
      appBar: TerraPulseAppBar(
        title: 'Plants',
        onNotificationsTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No active plant alerts.')),
          );
        },
        onProfileTap: () => context.go(AppRoutes.settings),
      ),
      body: ListView(
        padding: const EdgeInsets.all(BotanicalTokens.screenPadding),
        children: [
          Row(
            children: [
              Text('My Plants', style: textTheme.headlineLarge),
              const SizedBox(width: 10),
              TelemetryStatusBadge(
                label: '$plantCount',
                tone: TelemetryBadgeTone.healthy,
              ),
            ],
          ),
          const SizedBox(height: BotanicalTokens.spaceMd),
          BotanicalCard.mint(
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: BotanicalColors.secondaryContainer,
                    borderRadius: BotanicalTokens.borderRadiusMd,
                  ),
                  child: const Icon(
                    Icons.spa_outlined,
                    color: BotanicalColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Botanical Diagnostic',
                        style: textTheme.titleSmall?.copyWith(
                          color: BotanicalColors.deepForest,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        plantCount == 0
                            ? 'Add your first sensor to monitor soil moisture and plant vigor.'
                            : '$plantCount plants stored locally in Hive.',
                        style: textTheme.bodySmall?.copyWith(
                          color: BotanicalColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: BotanicalTokens.spaceMd),
          BotanicalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No plants added yet', style: textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'Pair a SOILSENS-V5W sensor to see live health percentages and watering alerts here.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: BotanicalTokens.spaceMd),
                OutlinedButton.icon(
                  onPressed: () => context.push(AppRoutes.addPlant),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Plant'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
