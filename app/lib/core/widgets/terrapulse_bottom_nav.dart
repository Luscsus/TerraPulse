import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/botanical_colors.dart';
import '../theme/botanical_icons.dart';
import '../theme/botanical_motion.dart';
import '../theme/botanical_tokens.dart';
import 'botanical_pressable.dart';

/// Floating two-piece "Botanical Dock" bottom navigation bar:
/// a balanced 3-tab pill (`Garden` · `Plants` · `Settings`) with a continuous
/// sliding active indicator, paired with a dedicated circular `+` Add Plant CTA.
///
/// Pass [pageProgress] (`0.0` .. `2.0`) when driven by an interactive swipe
/// `PageView` so the active pill and tab tinting follow the user's finger in
/// real time. When [pageProgress] is `null`, transitions animate smoothly using
/// [BotanicalMotion].
class TerraPulseBottomNav extends StatelessWidget {
  const TerraPulseBottomNav({
    required this.currentIndex,
    required this.onSelectTab,
    required this.onAddPlantTap,
    super.key,
    this.pageProgress,
  });

  /// Active branch index: `0` = Garden, `1` = Plants, `2` = Settings.
  final int currentIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onAddPlantTap;

  /// Optional continuous tab progress (`0.0` = Garden, `1.0` = Plants,
  /// `2.0` = Settings) for live gesture-driven indicator tracking.
  final double? pageProgress;

  static const _tabs = <_DockTabSpec>[
    _DockTabSpec(
      key: Key('nav_tab_garden'),
      label: 'Garden',
      icon: BotanicalIcons.garden,
      selectedIcon: BotanicalIcons.gardenActive,
    ),
    _DockTabSpec(
      key: Key('nav_tab_plants'),
      label: 'Plants',
      icon: BotanicalIcons.plants,
      selectedIcon: BotanicalIcons.plantsActive,
    ),
    _DockTabSpec(
      key: Key('nav_tab_settings'),
      label: 'Settings',
      icon: BotanicalIcons.settings,
      selectedIcon: BotanicalIcons.settingsActive,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final targetProgress = (pageProgress ?? currentIndex.toDouble()).clamp(
      0.0,
      (_tabs.length - 1).toDouble(),
    );

    return ColoredBox(
      color: BotanicalColors.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                Expanded(
                  child: pageProgress != null
                      ? _BotanicalPillTrack(
                          tabs: _tabs,
                          progress: targetProgress,
                          selectedIndex: currentIndex,
                          onSelectTab: onSelectTab,
                        )
                      : TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: targetProgress),
                          duration: BotanicalMotion.duration(
                            context,
                            BotanicalMotion.medium,
                          ),
                          curve: BotanicalMotion.emphasizedDecelerate,
                          builder: (context, animatedProgress, _) {
                            return _BotanicalPillTrack(
                              tabs: _tabs,
                              progress: animatedProgress,
                              selectedIndex: currentIndex,
                              onSelectTab: onSelectTab,
                            );
                          },
                        ),
                ),
                const SizedBox(width: 12),
                _AddPlantOrbButton(
                  key: const Key('nav_add_plant_button'),
                  onTap: onAddPlantTap,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DockTabSpec {
  const _DockTabSpec({
    required this.key,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final Key key;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _BotanicalPillTrack extends StatelessWidget {
  const _BotanicalPillTrack({
    required this.tabs,
    required this.progress,
    required this.selectedIndex,
    required this.onSelectTab,
  });

  final List<_DockTabSpec> tabs;
  final double progress;
  final int selectedIndex;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = BotanicalMotion.reduceMotion(context);
    final clamped = progress.clamp(0.0, (tabs.length - 1).toDouble());
    final fractional = clamped - clamped.floorToDouble();
    final elasticStretch = reduceMotion
        ? 0.0
        : math.sin(fractional * math.pi) * 6.0;

    return DecoratedBox(
      key: const Key('nav_botanical_dock'),
      decoration: BoxDecoration(
        color: BotanicalColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(31),
        border: Border.all(color: BotanicalColors.botanicalBorder),
        boxShadow: BotanicalTokens.floatingModalShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slotWidth = constraints.maxWidth / tabs.length;
            final indicatorWidth = (slotWidth + elasticStretch)
                .clamp(0.0, constraints.maxWidth)
                .toDouble();
            final rawLeft = clamped * slotWidth - (elasticStretch * 0.5);
            final indicatorLeft = rawLeft
                .clamp(
                  0.0,
                  math.max(0.0, constraints.maxWidth - indicatorWidth),
                )
                .toDouble();

            return Stack(
              children: [
                Positioned(
                  key: const Key('nav_sliding_indicator'),
                  left: indicatorLeft,
                  top: 0,
                  bottom: 0,
                  width: indicatorWidth,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: BotanicalColors.secondaryContainer.withValues(
                          alpha: 0.85,
                        ),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: BotanicalColors.primaryContainer.withValues(
                            alpha: 0.16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < tabs.length; i++)
                      Expanded(
                        child: _DockTabItem(
                          key: tabs[i].key,
                          spec: tabs[i],
                          selected: selectedIndex == i,
                          activeAmount: (1.0 - (i - clamped).abs()).clamp(
                            0.0,
                            1.0,
                          ),
                          reduceMotion: reduceMotion,
                          onTap: () {
                            BotanicalMotion.selectionHaptic();
                            onSelectTab(i);
                          },
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DockTabItem extends StatelessWidget {
  const _DockTabItem({
    required this.spec,
    required this.selected,
    required this.activeAmount,
    required this.reduceMotion,
    required this.onTap,
    super.key,
  });

  final _DockTabSpec spec;
  final bool selected;
  final double activeAmount;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isVisuallyActive = activeAmount >= 0.5;
    final foreground = Color.lerp(
      BotanicalColors.mutedSlate,
      BotanicalColors.onPrimaryFixed,
      activeAmount,
    )!;
    final iconColor = Color.lerp(
      BotanicalColors.mutedSlate,
      BotanicalColors.primary,
      activeAmount,
    )!;
    final iconScale = reduceMotion ? 1.0 : 1.0 + (0.08 * activeAmount);

    return Semantics(
      button: true,
      selected: selected,
      label: spec.label,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(26),
          splashColor: BotanicalColors.mintHighlight.withValues(alpha: 0.65),
          highlightColor: BotanicalColors.mintWash.withValues(alpha: 0.45),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.scale(
                  scale: iconScale,
                  child: Icon(
                    isVisuallyActive ? spec.selectedIcon : spec.icon,
                    size: 21,
                    color: iconColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  spec.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: foreground,
                    fontSize: 10.5,
                    letterSpacing: 0.15,
                    fontWeight: isVisuallyActive
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddPlantOrbButton extends StatefulWidget {
  const _AddPlantOrbButton({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  State<_AddPlantOrbButton> createState() => _AddPlantOrbButtonState();
}

class _AddPlantOrbButtonState extends State<_AddPlantOrbButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = BotanicalMotion.reduceMotion(context);

    return Semantics(
      button: true,
      label: 'Add Plant',
      child: Tooltip(
        message: 'Add Plant',
        child: BotanicalPressable(
          pressedScale: 0.92,
          haptic: BotanicalHaptic.light,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => setState(() => _pressed = true),
            onPointerUp: (_) => setState(() => _pressed = false),
            onPointerCancel: (_) => setState(() => _pressed = false),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    BotanicalColors.primaryContainer,
                    BotanicalColors.primary,
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.22),
                  width: 1,
                ),
                boxShadow: BotanicalTokens.primaryHaloShadow,
              ),
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.onTap,
                  splashColor: BotanicalColors.primaryFixed.withValues(
                    alpha: 0.35,
                  ),
                  child: SizedBox(
                    width: 60,
                    height: 60,
                    child: AnimatedRotation(
                      turns: (_pressed && !reduceMotion) ? 0.125 : 0.0,
                      duration: BotanicalMotion.duration(
                        context,
                        BotanicalMotion.micro,
                      ),
                      curve: BotanicalMotion.pressCurve,
                      child: const Icon(
                        BotanicalIcons.add,
                        color: BotanicalColors.onPrimary,
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
