import 'package:material_ui/material_ui.dart';

import '../theme/botanical_colors.dart';
import '../theme/botanical_tokens.dart';

/// Custom 4-slot bottom navigation bar matching the Stitch mockups:
/// `Garden` | `Plants` | circular `+` Add Plant CTA | `Settings`.
class TerraPulseBottomNav extends StatelessWidget {
  const TerraPulseBottomNav({
    required this.currentIndex,
    required this.onSelectTab,
    required this.onAddPlantTap,
    super.key,
  });

  /// Active branch index: `0` = Garden, `1` = Plants, `2` = Settings.
  final int currentIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onAddPlantTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: BotanicalColors.surfaceContainerLowest,
        border: Border(
          top: BorderSide(color: BotanicalColors.botanicalBorder, width: 1),
        ),
        boxShadow: BotanicalTokens.baseCardShadow,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 76,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavTabItem(
                  key: const Key('nav_tab_garden'),
                  label: 'Garden',
                  icon: Icons.yard_outlined,
                  selectedIcon: Icons.yard_rounded,
                  selected: currentIndex == 0,
                  onTap: () => onSelectTab(0),
                ),
                _NavTabItem(
                  key: const Key('nav_tab_plants'),
                  label: 'Plants',
                  icon: Icons.spa_outlined,
                  selectedIcon: Icons.spa_rounded,
                  selected: currentIndex == 1,
                  onTap: () => onSelectTab(1),
                ),
                _CenterAddButton(
                  key: const Key('nav_add_plant_button'),
                  onTap: onAddPlantTap,
                ),
                _NavTabItem(
                  key: const Key('nav_tab_settings'),
                  label: 'Settings',
                  icon: Icons.tune_rounded,
                  selectedIcon: Icons.tune_rounded,
                  selected: currentIndex == 2,
                  onTap: () => onSelectTab(2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected
        ? BotanicalColors.onPrimaryFixed
        : BotanicalColors.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BotanicalTokens.borderRadiusPill,
        splashColor: BotanicalColors.mintHighlight,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? BotanicalColors.secondaryContainer
                : Colors.transparent,
            borderRadius: BotanicalTokens.borderRadiusPill,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(selected ? selectedIcon : icon, size: 22, color: foreground),
              const SizedBox(height: 2),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: foreground,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CenterAddButton extends StatelessWidget {
  const _CenterAddButton({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add Plant',
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: BotanicalTokens.primaryHaloShadow,
        ),
        child: Material(
          color: BotanicalColors.primaryContainer,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashColor: BotanicalColors.primaryFixed.withValues(alpha: 0.35),
            child: const SizedBox(
              width: 52,
              height: 52,
              child: Icon(
                Icons.add_rounded,
                color: BotanicalColors.onPrimary,
                size: 28,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
