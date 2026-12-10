import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/di/app_dependencies.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/theme/botanical_colors.dart';
import '../../core/theme/botanical_tokens.dart';
import '../../core/widgets/botanical_card.dart';
import '../../core/widgets/telemetry_status_badge.dart';
import '../../core/widgets/terrapulse_app_bar.dart';

/// Home screen (`Garden` tab).
///
/// Renders the Botanical Precision empty-garden shell when no plants exist.
/// Full Empty Garden illustration, demo mode, and 3D Ambient Virtual Garden
/// will be implemented in Issue #12.
class GardenScreen extends StatelessWidget {
  const GardenScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final deps = AppScope.maybeOf(context);
    final displayName = deps?.authRepository.currentProfile?.displayName;
    final greetingName =
        (displayName != null &&
            displayName.isNotEmpty &&
            displayName != 'Gardener')
        ? displayName
        : 'Botanist';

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
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          BotanicalTokens.screenPadding,
          BotanicalTokens.spaceMd,
          BotanicalTokens.screenPadding,
          BotanicalTokens.spaceXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.wb_sunny_outlined,
                            size: 14,
                            color: BotanicalColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'BOTANICAL SANCTUARY',
                            style: textTheme.labelSmall?.copyWith(
                              color: BotanicalColors.primary,
                              letterSpacing: 1.0,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Welcome, $greetingName',
                        style: textTheme.headlineLarge,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const TelemetryStatusBadge(
                  label: 'Wi-Fi Ready',
                  tone: TelemetryBadgeTone.online,
                  showDot: true,
                ),
              ],
            ),
            const SizedBox(height: BotanicalTokens.spaceLg),
            BotanicalCard(
              elevated: true,
              padding: const EdgeInsets.all(BotanicalTokens.cardPaddingLarge),
              child: Column(
                children: [
                  Container(
                    width: 144,
                    height: 144,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          BotanicalColors.mintWash,
                          BotanicalColors.mintHighlight,
                        ],
                      ),
                      borderRadius: BotanicalTokens.borderRadiusXl,
                      border: Border.all(
                        color: BotanicalColors.botanicalBorder,
                      ),
                    ),
                    child: const Icon(
                      Icons.eco_outlined,
                      size: 64,
                      color: BotanicalColors.primary,
                    ),
                  ),
                  const SizedBox(height: BotanicalTokens.spaceLg),
                  Text(
                    'Your garden is empty',
                    style: textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: BotanicalTokens.spaceSm),
                  RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      style: textTheme.bodyMedium,
                      children: const [
                        TextSpan(text: 'Connect your first '),
                        TextSpan(
                          text: 'SOILSENS-V5W',
                          style: TextStyle(
                            color: BotanicalColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextSpan(
                          text: ' sensor to bring your virtual garden to life.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BotanicalTokens.spaceLg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('empty_garden_add_plant_button'),
                      onPressed: () => context.push(AppRoutes.addPlant),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add Your First Plant'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.bolt_outlined,
                        size: 16,
                        color: BotanicalColors.secondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Takes less than 2 minutes to pair',
                        style: textTheme.bodySmall?.copyWith(
                          color: BotanicalColors.secondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: BotanicalTokens.spaceMd),
            BotanicalCard(
              backgroundColor: BotanicalColors.surfaceContainerLow,
              borderColor: BotanicalColors.surfaceContainerHigh,
              padding: const EdgeInsets.all(BotanicalTokens.spaceMd),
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
                      Icons.sensors_rounded,
                      color: BotanicalColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('No hardware yet?', style: textTheme.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          'Interactive 3D demo garden coming in Issue #12',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
