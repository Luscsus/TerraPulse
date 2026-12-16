import 'package:material_ui/material_ui.dart';

import '../../core/theme/botanical_colors.dart';
import '../../core/widgets/telemetry_status_badge.dart';
import '../../data/local/cached_plant_state_box.dart';
import '../../data/local/plant_profile_box.dart';

/// Quick care severity classification for a plant card.
enum PlantCareSeverity { healthy, needsWater, needsAttention, noData }

/// Computed display metadata for a plant's current health & sensor alert state.
@immutable
class PlantStatusPresentation {
  const PlantStatusPresentation({
    required this.severity,
    required this.badgeLabel,
    required this.badgeTone,
    required this.badgeIcon,
    required this.indicatorColor,
    required this.isLowBattery,
  });

  final PlantCareSeverity severity;
  final String badgeLabel;
  final TelemetryBadgeTone badgeTone;
  final IconData badgeIcon;
  final Color indicatorColor;
  final bool isLowBattery;

  bool get needsAction =>
      severity == PlantCareSeverity.needsWater ||
      severity == PlantCareSeverity.needsAttention;
}

/// Evaluates [plant] and its optional [state] into clear, actionable UI tokens.
PlantStatusPresentation evaluatePlantStatus(
  PlantProfile plant,
  CachedPlantState? state,
) {
  if (state == null) {
    return const PlantStatusPresentation(
      severity: PlantCareSeverity.noData,
      badgeLabel: 'Awaiting Sensor',
      badgeTone: TelemetryBadgeTone.offline,
      badgeIcon: Icons.sensors_off_rounded,
      indicatorColor: BotanicalColors.mutedSlate,
      isLowBattery: false,
    );
  }

  final isLowBattery = state.battery > 0 && state.battery < 20;
  final moistureRounded = state.soilMoisture.round();
  final healthScore = state.healthScorePercent.clamp(0, 100);
  final hasMoistureThreshold = plant.minSoilMoist > 0;
  final isMoistureLow =
      hasMoistureThreshold && state.soilMoisture < plant.minSoilMoist;
  final isMoistureHigh =
      plant.maxSoilMoist > 0 && state.soilMoisture > plant.maxSoilMoist;
  final hasProblemState =
      state.plantState.toLowerCase() != 'ok' &&
      state.plantState.toLowerCase() != 'unknown';

  if (isMoistureLow) {
    return PlantStatusPresentation(
      severity: PlantCareSeverity.needsWater,
      badgeLabel: 'Needs Water • $moistureRounded%',
      badgeTone: TelemetryBadgeTone.warning,
      badgeIcon: Icons.water_drop_outlined,
      indicatorColor: BotanicalColors.alertAmber,
      isLowBattery: isLowBattery,
    );
  }

  if (isMoistureHigh) {
    return PlantStatusPresentation(
      severity: PlantCareSeverity.needsAttention,
      badgeLabel: 'Overwatered • $moistureRounded%',
      badgeTone: TelemetryBadgeTone.warning,
      badgeIcon: Icons.water_drop_rounded,
      indicatorColor: BotanicalColors.alertAmber,
      isLowBattery: isLowBattery,
    );
  }

  final hasTempRange = plant.maxTemp > plant.minTemp && plant.maxTemp > 0;
  if (hasTempRange && state.temperature != 0) {
    if (state.temperature < plant.minTemp) {
      return PlantStatusPresentation(
        severity: PlantCareSeverity.needsAttention,
        badgeLabel: 'Too Cold • ${state.temperature.round()}°C',
        badgeTone: TelemetryBadgeTone.warning,
        badgeIcon: Icons.thermostat_outlined,
        indicatorColor: BotanicalColors.alertAmber,
        isLowBattery: isLowBattery,
      );
    }
    if (state.temperature > plant.maxTemp) {
      return PlantStatusPresentation(
        severity: PlantCareSeverity.needsAttention,
        badgeLabel: 'Too Warm • ${state.temperature.round()}°C',
        badgeTone: TelemetryBadgeTone.warning,
        badgeIcon: Icons.thermostat_outlined,
        indicatorColor: BotanicalColors.alertAmber,
        isLowBattery: isLowBattery,
      );
    }
  }

  final hasHumidityRange =
      plant.maxEnvHumid > plant.minEnvHumid && plant.maxEnvHumid > 0;
  if (hasHumidityRange && state.airHumidity > 0) {
    if (state.airHumidity < plant.minEnvHumid) {
      return PlantStatusPresentation(
        severity: PlantCareSeverity.needsAttention,
        badgeLabel: 'Dry Air • ${state.airHumidity.round()}%',
        badgeTone: TelemetryBadgeTone.warning,
        badgeIcon: Icons.air_rounded,
        indicatorColor: BotanicalColors.alertAmber,
        isLowBattery: isLowBattery,
      );
    }
    if (state.airHumidity > plant.maxEnvHumid) {
      return PlantStatusPresentation(
        severity: PlantCareSeverity.needsAttention,
        badgeLabel: 'High Humidity • ${state.airHumidity.round()}%',
        badgeTone: TelemetryBadgeTone.warning,
        badgeIcon: Icons.air_rounded,
        indicatorColor: BotanicalColors.alertAmber,
        isLowBattery: isLowBattery,
      );
    }
  }

  final hasDliRange = plant.maxDli > plant.minDli && plant.maxDli > 0;
  if (hasDliRange && state.dli > 0) {
    if (state.dli < plant.minDli) {
      return PlantStatusPresentation(
        severity: PlantCareSeverity.needsAttention,
        badgeLabel: 'Low Light • ${state.dli.toStringAsFixed(1)} DLI',
        badgeTone: TelemetryBadgeTone.warning,
        badgeIcon: Icons.wb_sunny_outlined,
        indicatorColor: BotanicalColors.alertAmber,
        isLowBattery: isLowBattery,
      );
    }
    if (state.dli > plant.maxDli) {
      return PlantStatusPresentation(
        severity: PlantCareSeverity.needsAttention,
        badgeLabel: 'Intense Light • ${state.dli.toStringAsFixed(1)} DLI',
        badgeTone: TelemetryBadgeTone.warning,
        badgeIcon: Icons.wb_sunny_rounded,
        indicatorColor: BotanicalColors.alertAmber,
        isLowBattery: isLowBattery,
      );
    }
  }

  if (hasProblemState || (healthScore > 0 && healthScore < 70)) {
    final scorePart = healthScore > 0 ? ' • $healthScore%' : '';
    return PlantStatusPresentation(
      severity: PlantCareSeverity.needsAttention,
      badgeLabel: 'Needs Care$scorePart',
      badgeTone: TelemetryBadgeTone.warning,
      badgeIcon: Icons.warning_amber_rounded,
      indicatorColor: BotanicalColors.alertAmber,
      isLowBattery: isLowBattery,
    );
  }

  final displayScore = healthScore > 0 ? healthScore : 100;
  return PlantStatusPresentation(
    severity: PlantCareSeverity.healthy,
    badgeLabel: '$displayScore% Healthy',
    badgeTone: TelemetryBadgeTone.healthy,
    badgeIcon: Icons.eco_outlined,
    indicatorColor: BotanicalColors.primaryContainer,
    isLowBattery: isLowBattery,
  );
}

/// Formats a species identifier (e.g. `monstera deliciosa`) with botanical
/// capitalization (`Monstera deliciosa`).
String formatSpeciesName(String speciesPid) {
  final cleaned = speciesPid.trim().replaceAll('_', ' ');
  if (cleaned.isEmpty) {
    return 'Unknown species';
  }
  return cleaned[0].toUpperCase() + cleaned.substring(1).toLowerCase();
}

/// Builds the Botanical Diagnostic summary line shown at the top of My Plants.
String buildDiagnosticSummary(
  List<PlantProfile> plants,
  Map<String, CachedPlantState> statesById,
) {
  if (plants.isEmpty) {
    return 'Add your first sensor to monitor soil moisture and plant vigor.';
  }

  var thriving = 0;
  var thirsty = 0;
  var attention = 0;
  var awaiting = 0;

  for (final plant in plants) {
    final status = evaluatePlantStatus(plant, statesById[plant.plantEntityId]);
    switch (status.severity) {
      case PlantCareSeverity.healthy:
        thriving++;
      case PlantCareSeverity.needsWater:
        thirsty++;
      case PlantCareSeverity.needsAttention:
        attention++;
      case PlantCareSeverity.noData:
        awaiting++;
    }
  }

  if (thriving == plants.length) {
    return plants.length == 1
        ? 'Your plant is thriving in optimum moisture.'
        : 'All ${plants.length} plants thriving in optimum conditions.';
  }

  final parts = <String>[];
  if (thriving > 0) {
    parts.add('$thriving thriving in optimum moisture');
  }
  if (thirsty > 0) {
    parts.add(thirsty == 1 ? '1 thirsty pal' : '$thirsty thirsty pals');
  }
  if (attention > 0) {
    parts.add(attention == 1 ? '1 needs attention' : '$attention need care');
  }
  if (awaiting > 0) {
    parts.add('$awaiting awaiting sensor data');
  }

  return '${parts.join(', ')}.';
}

/// Returns three demo [PlantProfile] entries matching `infra/simulate_sensors.py`
/// (`usr_9f8a_s01`, `usr_9f8a_s02`, `usr_9f8a_s03`) so the app can immediately
/// display live telemetry from the local FastAPI backend.
List<PlantProfile> demoPlantProfiles() => const [
  PlantProfile(
    plantEntityId: 'usr_9f8a_s01',
    customName: 'Living Room Monstera',
    placementZone: 'Living Room',
    speciesPid: 'monstera deliciosa',
    imageUrl: '',
    avatarStyleId: 0,
    minSoilMoist: 25,
    maxSoilMoist: 65,
    minTemp: 16,
    maxTemp: 30,
    minEnvHumid: 40,
    maxEnvHumid: 80,
    minLightLux: 300,
    maxLightLux: 20000,
    minDli: 2.0,
    maxDli: 15.0,
  ),
  PlantProfile(
    plantEntityId: 'usr_9f8a_s02',
    customName: 'Balcony Golden Pothos',
    placementZone: 'Balcony',
    speciesPid: 'epipremnum aureum',
    imageUrl: '',
    avatarStyleId: 1,
    minSoilMoist: 20,
    maxSoilMoist: 60,
    minTemp: 15,
    maxTemp: 30,
    minEnvHumid: 35,
    maxEnvHumid: 80,
    minLightLux: 200,
    maxLightLux: 18000,
    minDli: 1.5,
    maxDli: 14.0,
  ),
  PlantProfile(
    plantEntityId: 'usr_9f8a_s03',
    customName: 'Study Ficus',
    placementZone: 'Study',
    speciesPid: 'ficus lyrata',
    imageUrl: '',
    avatarStyleId: 2,
    minSoilMoist: 25,
    maxSoilMoist: 65,
    minTemp: 16,
    maxTemp: 29,
    minEnvHumid: 40,
    maxEnvHumid: 75,
    minLightLux: 500,
    maxLightLux: 25000,
    minDli: 3.5,
    maxDli: 18.0,
  ),
];
