import 'package:material_ui/material_ui.dart';

import '../theme/botanical_colors.dart';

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
              decoration: const BoxDecoration(
                color: BotanicalColors.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.local_florist_outlined,
                color: BotanicalColors.primary,
                size: 22,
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
                  const Icon(
                    Icons.notifications_none_rounded,
                    color: BotanicalColors.onSurface,
                    size: 24,
                  ),
                  if (hasUnreadAlert)
                    Positioned(
                      right: 1,
                      top: 1,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: BotanicalColors.alertAmber,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Material(
              color: BotanicalColors.primary,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('appbar_profile_button'),
                onTap: onProfileTap,
                child: const SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: BotanicalColors.onPrimary,
                    size: 20,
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
