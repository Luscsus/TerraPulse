import 'package:material_ui/material_ui.dart';

import '../../core/di/app_dependencies.dart';
import '../../core/theme/botanical_colors.dart';
import '../../core/theme/botanical_tokens.dart';
import '../../core/widgets/botanical_card.dart';
import '../../core/widgets/telemetry_status_badge.dart';
import '../../core/widgets/terrapulse_app_bar.dart';

/// Profile, notifications, and Firebase Auth settings screen (`Settings` tab).
///
/// Full push notification toggles and optional Firebase Auth sync/delete flows
/// will be implemented in Issue #16.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final profile = AppScope.maybeOf(context)?.authRepository.currentProfile;

    return Scaffold(
      appBar: const TerraPulseAppBar(title: 'Settings'),
      body: ListView(
        padding: const EdgeInsets.all(BotanicalTokens.screenPadding),
        children: [
          Text('Profile & Sync', style: textTheme.headlineLarge),
          const SizedBox(height: BotanicalTokens.spaceMd),
          BotanicalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: BotanicalColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person_outline_rounded,
                        color: BotanicalColors.onPrimary,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile?.displayName ?? 'Gardener',
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            profile != null
                                ? 'ID: ${profile.localUserId}'
                                : 'Offline-first local profile',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const TelemetryStatusBadge(
                  label: 'Local Profile Active',
                  tone: TelemetryBadgeTone.online,
                  showDot: true,
                ),
                const SizedBox(height: 10),
                Text(
                  'Telemetry and plant profiles are cached locally on this device via Hive. Cloud sync and notification controls will be enabled in Issue #16.',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
