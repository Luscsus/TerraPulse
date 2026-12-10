import 'package:material_ui/material_ui.dart';

import '../../data/local/cached_plant_state_box.dart';
import '../../data/local/plant_profile_box.dart';
import '../../data/models/streak_summary.dart';
import '../plants/plant_status_presenter.dart';

/// Ambient lighting mood derived from live sensor illuminance (lux).
enum GardenLightingMood {
  brightSun('Sunbeam Sanctuary'),
  softDaylight('Soft Daylight'),
  eveningCalm('Twilight Calm');

  const GardenLightingMood(this.label);

  final String label;
}

/// Aggregated ambient state powering the 3D Virtual Garden stage and header.
@immutable
class GardenAtmosphere {
  const GardenAtmosphere({
    required this.lightingMood,
    required this.averageTemperatureC,
    required this.averageIlluminanceLux,
    required this.thirstyPlantIds,
    required this.attentionPlantIds,
    required this.onlineSensorCount,
    required this.totalPlantCount,
  });

  final GardenLightingMood lightingMood;
  final double? averageTemperatureC;
  final double? averageIlluminanceLux;
  final List<String> thirstyPlantIds;
  final List<String> attentionPlantIds;
  final int onlineSensorCount;
  final int totalPlantCount;

  int get needsWaterCount => thirstyPlantIds.length;
  int get needsAnyCareCount =>
      thirstyPlantIds.length + attentionPlantIds.length;
  String? get firstAlertPlantId => thirstyPlantIds.isNotEmpty
      ? thirstyPlantIds.first
      : (attentionPlantIds.isNotEmpty ? attentionPlantIds.first : null);
}

/// Evaluates ambient lighting, average temperature, and alert counts across
/// [plants] using their latest cached/live telemetry in [statesById].
GardenAtmosphere computeGardenAtmosphere(
  List<PlantProfile> plants,
  Map<String, CachedPlantState> statesById,
) {
  final thirstyIds = <String>[];
  final attentionIds = <String>[];

  var tempSum = 0.0;
  var tempCount = 0;
  var luxSum = 0.0;
  var luxCount = 0;
  var onlineCount = 0;

  for (final plant in plants) {
    final state = statesById[plant.plantEntityId];
    if (state != null) {
      onlineCount++;
      if (state.temperature > 0) {
        tempSum += state.temperature;
        tempCount++;
      }
      luxSum += state.illuminance;
      luxCount++;
    }

    final status = evaluatePlantStatus(plant, state);
    if (status.severity == PlantCareSeverity.needsWater) {
      thirstyIds.add(plant.plantEntityId);
    } else if (status.severity == PlantCareSeverity.needsAttention) {
      attentionIds.add(plant.plantEntityId);
    }
  }

  final avgTemp = tempCount > 0 ? tempSum / tempCount : null;
  final avgLux = luxCount > 0 ? luxSum / luxCount : null;

  final mood = switch (avgLux) {
    null => GardenLightingMood.softDaylight,
    >= 2000 => GardenLightingMood.brightSun,
    >= 300 => GardenLightingMood.softDaylight,
    _ => GardenLightingMood.eveningCalm,
  };

  return GardenAtmosphere(
    lightingMood: mood,
    averageTemperatureC: avgTemp,
    averageIlluminanceLux: avgLux,
    thirstyPlantIds: thirstyIds,
    attentionPlantIds: attentionIds,
    onlineSensorCount: onlineCount,
    totalPlantCount: plants.length,
  );
}

/// Computes the garden-wide daily streak from individual plant [summaries].
///
/// Uses the minimum active streak across evaluated plants (so the whole garden
/// stays healthy together), falling back to [fallbackStreak] when unavailable.
int computeGardenStreak(
  List<StreakSummary> summaries, {
  int fallbackStreak = 0,
}) {
  final evaluated = summaries.where((s) => s.totalDaysEvaluated > 0).toList();
  if (evaluated.isEmpty) {
    return fallbackStreak;
  }
  return evaluated.map((s) => s.currentStreak).reduce((a, b) => a < b ? a : b);
}

/// Time-of-day greeting for the Virtual Garden header.
String greetingForHour(int hour) {
  if (hour < 12) {
    return 'Good morning';
  }
  if (hour < 18) {
    return 'Good afternoon';
  }
  return 'Good evening';
}

/// Time-of-day botanical eyebrow for the Empty Garden header.
String serenadeEyebrowForHour(int hour) {
  if (hour < 12) {
    return 'MORNING SERENADE';
  }
  if (hour < 18) {
    return 'SUNLIT SANCTUARY';
  }
  return 'EVENING SANCTUARY';
}
