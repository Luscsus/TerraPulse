import 'package:material_ui/material_ui.dart';

import '../../core/theme/botanical_tokens.dart';
import '../../core/widgets/botanical_card.dart';
import '../../core/widgets/telemetry_status_badge.dart';

/// Detailed telemetry and historical charts screen (`/plants/:id`).
///
/// Full metric grid, OpenPlantbook optimal thresholds, and 24h / 7d / 30d
/// charts will be implemented in Issue #14.
class PlantDetailsScreen extends StatelessWidget {
  const PlantDetailsScreen({required this.plantEntityId, super.key});

  final String plantEntityId;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Plant Details')),
      body: ListView(
        padding: const EdgeInsets.all(BotanicalTokens.screenPadding),
        children: [
          BotanicalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TelemetryStatusBadge(
                  label: 'Sensor Linked',
                  tone: TelemetryBadgeTone.online,
                  showDot: true,
                ),
                const SizedBox(height: 12),
                Text(
                  plantEntityId.isEmpty ? 'Unknown Plant' : plantEntityId,
                  style: textTheme.headlineMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Live telemetry metrics and 24h / 7d / 30d historical charts will appear here (Issue #14).',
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
