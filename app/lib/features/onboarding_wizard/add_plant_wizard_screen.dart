import 'package:material_ui/material_ui.dart';

import '../../core/theme/botanical_colors.dart';
import '../../core/theme/botanical_tokens.dart';
import '../../core/widgets/botanical_card.dart';

/// 3-step guided sensor & plant onboarding wizard (`/add-plant`).
///
/// Full SOILSENS-V5W provisioning and OpenPlantbook species picker will be
/// implemented in Issue #15.
class AddPlantWizardScreen extends StatelessWidget {
  const AddPlantWizardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Add Sensor & Plant')),
      body: ListView(
        padding: const EdgeInsets.all(BotanicalTokens.screenPadding),
        children: [
          Text('Guided Sensor Setup', style: textTheme.headlineMedium),
          const SizedBox(height: 6),
          Text(
            'Pair your SOILSENS-V5W sensor in three steps and link a botanical species from OpenPlantbook.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: BotanicalTokens.spaceLg),
          const _WizardStepPreviewCard(
            stepNumber: 1,
            title: 'Sensor Hardware Sync',
            description: 'Hold CAL and press TRG on SOILSENS-V5W, then connect to the sensor Wi-Fi AP (192.168.4.1).',
            active: true,
          ),
          const SizedBox(height: 12),
          const _WizardStepPreviewCard(
            stepNumber: 2,
            title: 'Wi-Fi & Sync Network',
            description: 'Enter your 2.4 GHz Wi-Fi credentials. TerraPulse automatically configures MQTT telemetry in the background.',
          ),
          const SizedBox(height: 12),
          const _WizardStepPreviewCard(
            stepNumber: 3,
            title: 'Plant Profile & Placement',
            description: 'Search your plant species via OpenPlantbook, choose a custom name, and assign a room.',
          ),
        ],
      ),
    );
  }
}

class _WizardStepPreviewCard extends StatelessWidget {
  const _WizardStepPreviewCard({
    required this.stepNumber,
    required this.title,
    required this.description,
    this.active = false,
  });

  final int stepNumber;
  final String title;
  final String description;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BotanicalCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active
                  ? BotanicalColors.primaryContainer
                  : BotanicalColors.surfaceContainerLowest,
              shape: BoxShape.circle,
              border: Border.all(
                color: active
                    ? BotanicalColors.mintHighlight
                    : BotanicalColors.botanicalBorder,
                width: active ? 4 : 1.5,
              ),
            ),
            child: Text(
              '$stepNumber',
              style: textTheme.labelMedium?.copyWith(
                color: active
                    ? BotanicalColors.onPrimary
                    : BotanicalColors.mutedSlate,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(description, style: textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
