import 'package:material_ui/material_ui.dart';

import '../../../core/constants/mqtt_constants.dart';
import '../../../core/theme/botanical_colors.dart';
import '../../../core/theme/botanical_tokens.dart';
import '../../../data/models/plant_species.dart';

/// Visual diagram for Step 2 showing how the app automatically sends home
/// Wi-Fi credentials to the `SOILSENS-V5W` and routes its telemetry to the
/// TerraPulse MQTT broker.
class WifiMqttProvisioningIllustration extends StatelessWidget {
  const WifiMqttProvisioningIllustration({
    required this.plantEntityId,
    super.key,
  });

  final String plantEntityId;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final topic = MqttConstants.sensorTopic(plantEntityId);

    return DecoratedBox(
      key: const Key('wizard_mqtt_flow_illustration'),
      decoration: const BoxDecoration(
        color: BotanicalColors.surfaceContainerLow,
        borderRadius: BotanicalTokens.borderRadiusLg,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: _FlowNode(
                    icon: Icons.smartphone_rounded,
                    label: 'Phone',
                    caption: 'Wi-Fi setup',
                  ),
                ),
                const _FlowArrow(label: 'Wi-Fi'),
                const Expanded(
                  child: _FlowNode(
                    icon: Icons.sensors_rounded,
                    label: 'SOILSENS',
                    caption: 'Auto-config',
                    highlighted: true,
                  ),
                ),
                const _FlowArrow(label: 'MQTT'),
                Expanded(
                  child: _FlowNode(
                    icon: Icons.cloud_done_outlined,
                    label: 'Broker',
                    caption: 'Port ${MqttConstants.brokerTcpPort}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: const BoxDecoration(
                color: BotanicalColors.mintHighlight,
                borderRadius: BotanicalTokens.borderRadiusPill,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.route_rounded,
                    size: 14,
                    color: BotanicalColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '${MqttConstants.sensorBrokerHost} • $topic',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: BotanicalColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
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

class _FlowNode extends StatelessWidget {
  const _FlowNode({
    required this.icon,
    required this.label,
    required this.caption,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final String caption;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: highlighted
                ? BotanicalColors.primary
                : BotanicalColors.secondaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 20,
            color: highlighted
                ? BotanicalColors.onPrimary
                : BotanicalColors.primary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(
          caption,
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
      ],
    );
  }
}

class _FlowArrow extends StatelessWidget {
  const _FlowArrow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: BotanicalColors.primary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Icon(
            Icons.arrow_forward_rounded,
            size: 16,
            color: BotanicalColors.primary,
          ),
        ],
      ),
    );
  }
}

/// Compact preview of a species' OpenPlantbook optimal thresholds shown in
/// Step 3 before the user saves the plant.
class SpeciesThresholdsPreviewCard extends StatelessWidget {
  const SpeciesThresholdsPreviewCard({required this.detail, super.key});

  final PlantSpeciesDetail detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final items = <({IconData icon, String label, String range})>[
      if (detail.minSoilMoist != null && detail.maxSoilMoist != null)
        (
          icon: Icons.water_drop_outlined,
          label: 'Moisture',
          range:
              '${detail.minSoilMoist!.round()}–${detail.maxSoilMoist!.round()}%',
        ),
      if (detail.minTemp != null && detail.maxTemp != null)
        (
          icon: Icons.thermostat_outlined,
          label: 'Temp',
          range: '${detail.minTemp!.round()}–${detail.maxTemp!.round()} °C',
        ),
      if (detail.minEnvHumid != null && detail.maxEnvHumid != null)
        (
          icon: Icons.air_rounded,
          label: 'Humidity',
          range:
              '${detail.minEnvHumid!.round()}–${detail.maxEnvHumid!.round()}%',
        ),
      if (detail.minDli != null && detail.maxDli != null)
        (
          icon: Icons.wb_sunny_outlined,
          label: 'Light (DLI)',
          range:
              '${detail.minDli!.toStringAsFixed(1)}–${detail.maxDli!.toStringAsFixed(1)}',
        )
      else if (detail.minLightLux != null && detail.maxLightLux != null)
        (
          icon: Icons.wb_sunny_outlined,
          label: 'Light',
          range:
              '${detail.minLightLux!.round()}–${detail.maxLightLux!.round()} lx',
        ),
    ];

    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    return DecoratedBox(
      key: const Key('wizard_thresholds_preview'),
      decoration: const BoxDecoration(
        color: BotanicalColors.surfaceContainerLow,
        borderRadius: BotanicalTokens.borderRadiusMd,
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Optimal Growth Targets (OpenPlantbook)',
              style: textTheme.labelMedium?.copyWith(
                color: BotanicalColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in items)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: const BoxDecoration(
                      color: BotanicalColors.surfaceContainerLowest,
                      borderRadius: BotanicalTokens.borderRadiusDefault,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.icon,
                          size: 14,
                          color: BotanicalColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${item.label}: ${item.range}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: BotanicalColors.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
