import 'package:material_ui/material_ui.dart';

import '../../../core/theme/botanical_colors.dart';
import '../../../core/theme/botanical_icons.dart';
import '../../../core/theme/botanical_motion.dart';
import '../../../core/theme/botanical_tokens.dart';
import '../../../core/theme/botanical_typography.dart';
import '../../../core/widgets/botanical_pressable.dart';
import '../../../core/widgets/telemetry_status_badge.dart';
import '../../../data/local/cached_plant_state_box.dart';
import '../../../data/local/plant_profile_box.dart';
import '../plant_status_presenter.dart';

/// Card representing a single plant in the My Plants list (`03_my_plants.png`).
class PlantListCard extends StatelessWidget {
  const PlantListCard({
    required this.plant,
    required this.status,
    required this.onTap,
    super.key,
    this.cachedState,
  });

  /// Shared Hero tag connecting a plant's avatar on [PlantListCard] with the
  /// header avatar on `PlantDetailsScreen`.
  static String avatarHeroTag(String plantEntityId) =>
      'plant_avatar_$plantEntityId';

  final PlantProfile plant;
  final CachedPlantState? cachedState;
  final PlantStatusPresentation status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final needsAction = status.needsAction;

    final cardDecoration = BoxDecoration(
      gradient: needsAction
          ? const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                BotanicalColors.surfaceContainerLowest,
                Color(0xFFFFFAF3),
              ],
            )
          : null,
      color: needsAction ? null : BotanicalColors.surfaceContainerLowest,
      borderRadius: BotanicalTokens.borderRadiusLg,
      border: Border.all(
        color: needsAction
            ? BotanicalColors.alertAmber.withValues(alpha: 0.35)
            : BotanicalColors.botanicalBorder,
      ),
      boxShadow: BotanicalTokens.baseCardShadow,
    );

    return BotanicalPressable(
      pressedScale: BotanicalMotion.subtlePressedScale,
      child: DecoratedBox(
        decoration: cardDecoration,
        child: Material(
          color: Colors.transparent,
          borderRadius: BotanicalTokens.borderRadiusLg,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('plant_card_${plant.plantEntityId}'),
            onTap: onTap,
            splashColor: BotanicalColors.mintHighlight,
            highlightColor: BotanicalColors.mintWash,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  _PlantThumbnail(
                    plantEntityId: plant.plantEntityId,
                    imageUrl: plant.imageUrl,
                    avatarStyleId: plant.avatarStyleId,
                    indicatorColor: status.indicatorColor,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (plant.placementZone.trim().isNotEmpty) ...[
                          _PlacementPill(zone: plant.placementZone),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          plant.customName,
                          style: textTheme.titleMedium?.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatSpeciesName(plant.speciesPid),
                          style: BotanicalTypography.speciesItalic,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            TelemetryStatusBadge(
                              label: status.badgeLabel,
                              tone: status.badgeTone,
                              icon: status.badgeIcon,
                            ),
                            if (status.isLowBattery && cachedState != null)
                              TelemetryStatusBadge(
                                label: '${cachedState!.battery.round()}% Bat',
                                tone: TelemetryBadgeTone.error,
                                icon: Icons.battery_alert_rounded,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const BotanicalIcon(
                    BotanicalGlyph.chevronRight,
                    color: BotanicalColors.mutedSlate,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlacementPill extends StatelessWidget {
  const _PlacementPill({required this.zone});

  final String zone;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: BotanicalColors.surfaceContainer,
        borderRadius: BotanicalTokens.borderRadiusPill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        child: Text(
          zone,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: BotanicalColors.neutralInk,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _PlantThumbnail extends StatelessWidget {
  const _PlantThumbnail({
    required this.plantEntityId,
    required this.imageUrl,
    required this.avatarStyleId,
    required this.indicatorColor,
  });

  final String plantEntityId;
  final String imageUrl;
  final int avatarStyleId;
  final Color indicatorColor;

  static const _fallbackGradients = <List<Color>>[
    [Color(0xFFD8F3DC), Color(0xFF95D5B2)],
    [Color(0xFFE9F5DB), Color(0xFFB5E48C)],
    [Color(0xFFD9ED92), Color(0xFF76C893)],
    [Color(0xFFE0F2FE), Color(0xFF99E2B4)],
  ];

  static const _fallbackIcons = <IconData>[
    Icons.eco_rounded,
    Icons.local_florist_rounded,
    Icons.park_rounded,
    Icons.spa_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final styleIndex = avatarStyleId.abs() % _fallbackGradients.length;
    final hasImage = imageUrl.trim().isNotEmpty;

    return SizedBox(
      width: 76,
      height: 76,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Hero(
            tag: PlantListCard.avatarHeroTag(plantEntityId),
            child: ClipRRect(
              borderRadius: BotanicalTokens.borderRadiusLg,
              child: hasImage
                  ? Image.network(
                      imageUrl,
                      width: 76,
                      height: 76,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          _FallbackPlantArt(
                            colors: _fallbackGradients[styleIndex],
                            icon: _fallbackIcons[styleIndex],
                          ),
                    )
                  : _FallbackPlantArt(
                      colors: _fallbackGradients[styleIndex],
                      icon: _fallbackIcons[styleIndex],
                    ),
            ),
          ),
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: BotanicalColors.surfaceContainerLowest,
                shape: BoxShape.circle,
                boxShadow: BotanicalTokens.baseCardShadow,
              ),
              padding: const EdgeInsets.all(3),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: indicatorColor,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: BotanicalColors.surfaceContainerLowest,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FallbackPlantArt extends StatelessWidget {
  const _FallbackPlantArt({required this.colors, required this.icon});

  final List<Color> colors;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Icon(icon, size: 36, color: BotanicalColors.deepForest),
    );
  }
}
