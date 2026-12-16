import 'package:material_ui/material_ui.dart';

import '../theme/botanical_colors.dart';
import '../theme/botanical_icons.dart';
import 'botanical_pressable.dart';

/// Branded top header matching the Stitch mockups (`Garden`, `Plants`, `Settings`).
class TerraPulseAppBar extends StatelessWidget implements PreferredSizeWidget {
  const TerraPulseAppBar({
    required this.title,
    super.key,
    this.subtitle = 'TERRAPULSE LIVE',
    this.hasUnreadAlert = false,
    this.onNotificationsTap,
    this.onProfileTap,
  });

  final String title;
  final String subtitle;
  final bool hasUnreadAlert;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onProfileTap;

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      bottom: false,
      child: Container(
        height: preferredSize.height,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: const BoxDecoration(
          color: BotanicalColors.surface,
          border: Border(
            bottom: BorderSide(color: BotanicalColors.mintHighlight, width: 1),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    BotanicalColors.secondaryContainer,
                    BotanicalColors.mintHighlight,
                  ],
                ),
                shape: BoxShape.circle,
                border: Border.all(
                  color: BotanicalColors.primary.withValues(alpha: 0.14),
                ),
              ),
              child: const Center(
                child: BotanicalIcon(
                  BotanicalGlyph.brandLeaf,
                  color: BotanicalColors.primary,
                  size: 20,
                  fillProgress: 1.0,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.titleLarge?.copyWith(height: 1.1),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: textTheme.labelSmall?.copyWith(
                      color: BotanicalColors.primary,
                      letterSpacing: 0.9,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            IconButton(
              key: const Key('appbar_notifications_button'),
              onPressed: onNotificationsTap,
              tooltip: 'Notifications',
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  BotanicalIcon(
                    hasUnreadAlert
                        ? BotanicalGlyph.notificationsAlert
                        : BotanicalGlyph.notifications,
                    color: BotanicalColors.onSurface,
                    size: 22,
                  ),
                  if (hasUnreadAlert)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: BotanicalColors.alertAmber,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: BotanicalColors.surface,
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            BotanicalPressable(
              enabled: onProfileTap != null,
              child: Material(
                color: BotanicalColors.primary,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const Key('appbar_profile_button'),
                  onTap: onProfileTap,
                  child: const SizedBox(
                    width: 38,
                    height: 38,
                    child: Center(
                      child: BotanicalIcon(
                        BotanicalGlyph.profile,
                        color: BotanicalColors.onPrimary,
                        size: 19,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
